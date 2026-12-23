import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';

import '../model/academic_enums.dart';
import 'firebase_constants.dart';

/// Pure-Dart policy deciding when a callable Cloud Function error means the
/// function has not been deployed yet (safe to fall back to Firestore rules-enforced
/// writes) versus a real authorization/validation error returned by the server.
/// Ported verbatim from Kotlin `core/config/AcademicFunctionsClient.kt`.
abstract final class FunctionsFallbackPolicy {
  static bool isFunctionUnavailable(String? codeName, String? message) {
    final code = (codeName ?? '').trim().toUpperCase();
    final msg = (message ?? '').trim().toUpperCase();
    switch (code) {
      case 'UNIMPLEMENTED':
        return true;
      case 'NOT_FOUND':
        final isRosterDomainNotFound =
            msg.contains('ROSTER') || msg.contains('STUDENT');
        return !isRosterDomainNotFound;
      default:
        return false;
    }
  }
}

@immutable
class ClaimRosterServerResult {
  const ClaimRosterServerResult({
    required this.collegeId,
    required this.departmentId,
    required this.majorId,
    required this.groupId,
    required this.academicYear,
    required this.verificationMethod,
  });

  final String collegeId;
  final String departmentId;
  final String majorId;
  final String groupId;
  final AcademicYear academicYear;
  final StudentVerificationMethod verificationMethod;
}

@immutable
sealed class FunctionsCallResult<T> {
  const FunctionsCallResult();
}

@immutable
final class FunctionsCallSuccess<T> extends FunctionsCallResult<T> {
  const FunctionsCallSuccess(this.value);

  final T value;
}

@immutable
final class FunctionsCallUnavailable<T> extends FunctionsCallResult<T> {
  const FunctionsCallUnavailable();
}

@immutable
final class FunctionsCallFailure<T> extends FunctionsCallResult<T> {
  const FunctionsCallFailure(this.error, {this.codeName});

  final Object error;
  final String? codeName;
}

abstract interface class AcademicFunctionsClient {
  Future<FunctionsCallResult<void>> bootstrapSystemAdmin();

  Future<FunctionsCallResult<void>> assignAcademicRole({
    required String targetUid,
    required UserRole role,
    required VerificationStatus verificationStatus,
    required List<String> assignedDepartmentIds,
    required List<String> assignedCourseCodes,
    required bool canManageDepartmentHeads,
    required bool canApproveStudents,
    required bool canManageContentAndSchedules,
    required int delegationExpiresAtMillis,
  });

  Future<FunctionsCallResult<ClaimRosterServerResult>>
      claimStudentRosterEnrollment({
    required String studentNumber,
    required String activationCode,
    required String displayName,
  });
}

class FirebaseAcademicFunctionsClient implements AcademicFunctionsClient {
  FirebaseAcademicFunctionsClient({FirebaseFunctions? functions})
      : _functionsProvider = functions != null
            ? (() => functions)
            : (() => FirebaseFunctions.instanceFor(
                  region: FirebaseConstants.functionsRegion,
                ));

  final FirebaseFunctions Function() _functionsProvider;

  @override
  Future<FunctionsCallResult<void>> bootstrapSystemAdmin() {
    return _invokeCallable<void>(
      'bootstrapSystemAdmin',
      const <String, dynamic>{},
      (_) {},
    );
  }

  @override
  Future<FunctionsCallResult<void>> assignAcademicRole({
    required String targetUid,
    required UserRole role,
    required VerificationStatus verificationStatus,
    required List<String> assignedDepartmentIds,
    required List<String> assignedCourseCodes,
    required bool canManageDepartmentHeads,
    required bool canApproveStudents,
    required bool canManageContentAndSchedules,
    required int delegationExpiresAtMillis,
  }) {
    final payload = <String, dynamic>{
      'targetUid': targetUid,
      'role': role.wireName,
      'verificationStatus': verificationStatus.wireName,
      'assignedDepartmentIds': assignedDepartmentIds,
      'assignedCourseCodes': assignedCourseCodes,
      'canManageDepartmentHeads': canManageDepartmentHeads,
      'canApproveStudents': canApproveStudents,
      'canManageContentAndSchedules': canManageContentAndSchedules,
      'delegationExpiresAtMillis': delegationExpiresAtMillis,
    };
    return _invokeCallable<void>('assignAcademicRole', payload, (_) {});
  }

  @override
  Future<FunctionsCallResult<ClaimRosterServerResult>>
      claimStudentRosterEnrollment({
    required String studentNumber,
    required String activationCode,
    required String displayName,
  }) {
    final payload = <String, dynamic>{
      'studentNumber': studentNumber,
      'activationCode': activationCode,
      'displayName': displayName,
    };
    return _invokeCallable<ClaimRosterServerResult>(
      'claimStudentRosterEnrollment',
      payload,
      (raw) {
        if (raw is! Map) {
          throw StateError(
            'Unexpected response from claimStudentRosterEnrollment',
          );
        }
        if (raw['bound'] != true) {
          throw StateError('Student roster enrollment was not bound.');
        }
        final methodRaw = raw['verificationMethod'] as String?;
        final method = (methodRaw == null || methodRaw.trim().isEmpty)
            ? StudentVerificationMethod.activationCode
            : StudentVerificationMethod.fromRaw(methodRaw);
        return ClaimRosterServerResult(
          collegeId: (raw['collegeId'] as String?) ?? '',
          departmentId: (raw['departmentId'] as String?) ?? '',
          majorId: (raw['majorId'] as String?) ?? '',
          groupId: (raw['groupId'] as String?) ?? '',
          academicYear: AcademicYear.fromRaw(raw['academicYear'] as String?),
          verificationMethod: method,
        );
      },
    );
  }

  Future<FunctionsCallResult<T>> _invokeCallable<T>(
    String name,
    Map<String, dynamic> payload,
    T Function(Object? data) mapper,
  ) async {
    try {
      final result =
          await _functionsProvider().httpsCallable(name).call<Object?>(payload);
      return FunctionsCallSuccess<T>(mapper(result.data));
    } on FirebaseFunctionsException catch (e) {
      if (FunctionsFallbackPolicy.isFunctionUnavailable(e.code, e.message)) {
        return FunctionsCallUnavailable<T>();
      }
      return FunctionsCallFailure<T>(e, codeName: e.code);
    } catch (e) {
      return FunctionsCallFailure<T>(e);
    }
  }
}
