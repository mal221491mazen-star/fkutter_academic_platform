import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../config/academic_functions_client.dart';
import '../config/bootstrap_constants.dart';
import '../config/firestore_error_handler.dart';
import '../model/academic_enums.dart';
import '../model/batch_commit_models.dart';
import '../model/user_profile.dart';

abstract final class UserProfileDto {
  static UserProfile fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? const <String, dynamic>{};
    final createdAt = data['createdAt'];
    final updatedAt = data['updatedAt'];
    final expiresAt = data['delegationExpiresAt'];
    final uid = (data['uid'] as String?) ?? '';

    return UserProfile(
      uid: uid.trim().isEmpty ? doc.id : uid,
      displayName: (data['displayName'] as String?) ?? '',
      studentNumber: (data['studentNumber'] as String?) ?? '',
      role: UserRole.fromRaw(data['role'] as String?),
      verificationStatus:
          VerificationStatus.fromRaw(data['verificationStatus'] as String?),
      collegeId: (data['collegeId'] as String?) ?? '',
      departmentId: (data['departmentId'] as String?) ?? '',
      majorId: (data['majorId'] as String?) ?? '',
      groupId: (data['groupId'] as String?) ?? '',
      academicYear: AcademicYear.fromRaw(data['academicYear'] as String?),
      assignedDepartmentIds: _stringList(data['assignedDepartmentIds']),
      assignedCourseCodes: _stringList(data['assignedCourseCodes']),
      canManageDepartmentHeads:
          (data['canManageDepartmentHeads'] as bool?) ?? false,
      canApproveStudents: (data['canApproveStudents'] as bool?) ?? false,
      canManageContentAndSchedules:
          (data['canManageContentAndSchedules'] as bool?) ?? false,
      delegationExpiresAtMillis:
          expiresAt is Timestamp ? expiresAt.millisecondsSinceEpoch : 0,
      statusReason: (data['statusReason'] as String?) ?? '',
      rosterBound: (data['rosterBound'] as bool?) ?? false,
      notificationsEnabled: (data['notificationsEnabled'] as bool?) ?? true,
      createdAtMillis:
          createdAt is Timestamp ? createdAt.millisecondsSinceEpoch : 0,
      updatedAtMillis:
          updatedAt is Timestamp ? updatedAt.millisecondsSinceEpoch : 0,
    );
  }

  static List<String> _stringList(Object? raw) {
    if (raw is! List) return const [];
    return raw.whereType<String>().where((e) => e.trim().isNotEmpty).toList();
  }
}

abstract interface class UserProfileModel {
  Stream<UserProfile?> observeUserProfile(String uid);
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId);
  Stream<List<UserProfile>> observeAllUsers();

  Future<void> upsertOwnEnrollment({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
  });

  Future<void> ensureBootstrappedAdminProfile(AuthUserSession session);

  Future<void> updateVerificationStatus({
    required String targetUid,
    required VerificationStatus newStatus,
    String reason = '',
  });

  Future<void> updateAffiliationByStaff({
    required String targetUid,
    required String studentNumber,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required bool rosterBound,
  });

  Future<void> assignRoleAndDepartments({
    required String targetUid,
    required UserRole role,
    required VerificationStatus verificationStatus,
    required List<String> assignedDepartmentIds,
    bool canManageDepartmentHeads = false,
    List<String> assignedCourseCodes = const [],
    bool canApproveStudents = false,
    bool canManageContentAndSchedules = false,
    int delegationExpiresAtMillis = 0,
  });

  Future<void> updateNotificationsEnabled(String uid, bool enabled);
}

@immutable
class _TrustedStaffRoleSnapshot {
  const _TrustedStaffRoleSnapshot({
    this.role,
    this.active = false,
    this.assignedDepartmentIds = const [],
    this.assignedCourseCodes = const [],
    this.canManageDepartmentHeads = false,
    this.canApproveStudents = false,
    this.canManageContentAndSchedules = false,
    this.delegationExpiresAtMillis = 0,
  });

  final UserRole? role;
  final bool active;
  final List<String> assignedDepartmentIds;
  final List<String> assignedCourseCodes;
  final bool canManageDepartmentHeads;
  final bool canApproveStudents;
  final bool canManageContentAndSchedules;
  final int delegationExpiresAtMillis;
}

class FirestoreUserProfileModel implements UserProfileModel {
  FirestoreUserProfileModel({
    required this.db,
    FirebaseAuth? auth,
    this.functionsClient,
  }) : auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore db;
  final FirebaseAuth auth;
  final AcademicFunctionsClient? functionsClient;

  String _requireUserId() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      throw StateError(
        'User must be signed in with Google before accessing Firestore.',
      );
    }
    return uid;
  }

  Future<Map<String, dynamic>> _fetchTrustedClaims(String uid) async {
    final currentUser = auth.currentUser;
    if (currentUser == null || currentUser.uid != uid) return const {};
    try {
      final tokenResult = await currentUser.getIdTokenResult(false);
      return tokenResult.claims ?? const {};
    } catch (_) {
      return const {};
    }
  }

  Stream<_TrustedStaffRoleSnapshot?> _observeTrustedStaffRole(String uid) {
    if (auth.currentUser?.uid != uid) {
      return Stream.value(null);
    }
    return db.collection('staff_roles').doc(uid).snapshots().map((snap) {
      if (!snap.exists) return null;
      final data = snap.data() ?? const <String, dynamic>{};
      final active = data['active'] == true;
      final roleRaw = data['role'] as String?;
      final depts = ((data['assignedDepartmentIds'] as List?) ?? const [])
          .whereType<String>()
          .where((e) => e.trim().isNotEmpty)
          .toList();
      final courses = ((data['assignedCourseCodes'] as List?) ?? const [])
          .whereType<String>()
          .map((e) => e.trim().toUpperCase())
          .where((e) => e.isNotEmpty)
          .toList();
      final expiresAt = data['delegationExpiresAt'];
      return _TrustedStaffRoleSnapshot(
        role: UserRole.fromRaw(roleRaw),
        active: active,
        assignedDepartmentIds: depts,
        assignedCourseCodes: courses,
        canManageDepartmentHeads: data['canManageDepartmentHeads'] == true,
        canApproveStudents: data['canApproveStudents'] == true,
        canManageContentAndSchedules:
            data['canManageContentAndSchedules'] == true,
        delegationExpiresAtMillis:
            expiresAt is Timestamp ? expiresAt.millisecondsSinceEpoch : 0,
      );
    }).handleError((Object _) {
      // Non-staff users cannot read staff_roles; gracefully yield null.
    });
  }

  /// Combines user profile doc, trusted `staff_roles` doc, and ID token claims
  /// following the Zero-Trust invariant: `/users/{uid}.role` is NEVER trusted.
  @override
  Stream<UserProfile?> observeUserProfile(String uid) {
    if (uid.trim().isEmpty) return Stream.value(null);
    final controller = StreamController<UserProfile?>();

    UserProfile? latestBase;
    _TrustedStaffRoleSnapshot? latestStaffRole;
    Map<String, dynamic> latestClaims = const {};
    var hasBase = false;
    var hasStaff = false;
    var hasClaims = false;

    void emitCombined() {
      if (controller.isClosed || !hasBase || !hasClaims) return;
      if (latestBase == null) {
        controller.add(null);
        return;
      }
      if (!hasStaff) {
        // Don't block indefinitely if staff_roles listener emits an error/wait.
        controller.add(
          _resolveTrustedProfile(latestBase!, null, latestClaims, uid),
        );
        return;
      }
      controller.add(
        _resolveTrustedProfile(
          latestBase!,
          latestStaffRole,
          latestClaims,
          uid,
        ),
      );
    }

    final userSub = db.collection('users').doc(uid).snapshots().listen(
      (snap) {
        latestBase = snap.exists ? UserProfileDto.fromDoc(snap) : null;
        hasBase = true;
        emitCombined();
      },
      onError: (Object error) {
        if (auth.currentUser?.uid == uid) {
          handleFirestoreError(error, OperationType.get, 'users/$uid',
              auth: auth);
        }
        if (!controller.isClosed) controller.addError(error);
      },
    );

    final staffSub = _observeTrustedStaffRole(uid).listen(
      (staff) {
        latestStaffRole = staff;
        hasStaff = true;
        emitCombined();
      },
      onError: (Object _) {
        latestStaffRole = null;
        hasStaff = true;
        emitCombined();
      },
    );

    unawaited(
      _fetchTrustedClaims(uid).then((claims) {
        latestClaims = claims;
        hasClaims = true;
        emitCombined();
      }),
    );

    controller.onCancel = () async {
      await userSub.cancel();
      await staffSub.cancel();
    };

    return controller.stream;
  }

  UserProfile _resolveTrustedProfile(
    UserProfile baseProfile,
    _TrustedStaffRoleSnapshot? staffRole,
    Map<String, dynamic> claims,
    String uid,
  ) {
    final currentUser = auth.currentUser;
    final isCurrentSession = currentUser?.uid == uid;
    final hasAdminClaim = isCurrentSession &&
        (claims['admin'] == true ||
            claims['role'] == UserRole.systemAdmin.wireName);
    final isVerifiedBootstrapIdentity = isCurrentSession &&
        currentUser != null &&
        currentUser.emailVerified &&
        (currentUser.email ?? '').toLowerCase() ==
            BootstrapConstants.bootstrappedAdminEmail.toLowerCase();

    final claimAssignedDepts =
        ((claims['assignedDepartmentIds'] as List?) ?? const [])
            .whereType<String>()
            .where((e) => e.trim().isNotEmpty)
            .toList();
    final claimAssignedCourses =
        ((claims['assignedCourseCodes'] as List?) ?? const [])
            .whereType<String>()
            .map((e) => e.trim().toUpperCase())
            .where((e) => e.isNotEmpty)
            .toList();
    final claimRole = UserRole.fromRaw(claims['role'] as String?);
    final claimCanManageHeads = claims['canManageDepartmentHeads'] == true;
    final claimCanApproveStudents = claims['canApproveStudents'] == true;
    final claimCanManageContent =
        claims['canManageContentAndSchedules'] == true;
    final claimExpiresAt =
        (claims['delegationExpiresAtMillis'] as num?)?.toInt() ?? 0;

    final hasDeanClaim = isCurrentSession &&
        claimRole == UserRole.dean &&
        claimAssignedDepts.isNotEmpty;
    final hasDeptHeadClaim = isCurrentSession &&
        claimRole == UserRole.departmentHead &&
        claimAssignedDepts.isNotEmpty;
    final hasFacultyClaim = isCurrentSession &&
        claimRole == UserRole.facultyMember &&
        claimAssignedDepts.isNotEmpty &&
        claimAssignedCourses.isNotEmpty;

    if (hasAdminClaim || isVerifiedBootstrapIdentity) {
      return baseProfile.copyWith(
        role: UserRole.systemAdmin,
        verificationStatus: VerificationStatus.approved,
        canManageDepartmentHeads: true,
        canApproveStudents: true,
        canManageContentAndSchedules: true,
        delegationExpiresAtMillis: 0,
      );
    }
    if (hasDeanClaim) {
      return baseProfile.copyWith(
        role: UserRole.dean,
        verificationStatus: VerificationStatus.approved,
        assignedDepartmentIds: claimAssignedDepts,
        assignedCourseCodes: const [],
        canManageDepartmentHeads: claimCanManageHeads,
        canApproveStudents: claimCanApproveStudents,
        canManageContentAndSchedules: claimCanManageContent,
        delegationExpiresAtMillis: claimExpiresAt,
      );
    }
    if (hasDeptHeadClaim) {
      return baseProfile.copyWith(
        role: UserRole.departmentHead,
        verificationStatus: VerificationStatus.approved,
        assignedDepartmentIds: claimAssignedDepts,
        assignedCourseCodes: const [],
        canManageDepartmentHeads: false,
        canApproveStudents: false,
        canManageContentAndSchedules: false,
        delegationExpiresAtMillis: 0,
      );
    }
    if (hasFacultyClaim) {
      return baseProfile.copyWith(
        role: UserRole.facultyMember,
        verificationStatus: VerificationStatus.approved,
        assignedDepartmentIds: claimAssignedDepts,
        assignedCourseCodes: claimAssignedCourses,
        canManageDepartmentHeads: false,
        canApproveStudents: false,
        canManageContentAndSchedules: false,
        delegationExpiresAtMillis: 0,
      );
    }
    if (staffRole != null &&
        staffRole.active &&
        staffRole.role == UserRole.dean &&
        staffRole.assignedDepartmentIds.isNotEmpty) {
      return baseProfile.copyWith(
        role: UserRole.dean,
        verificationStatus: VerificationStatus.approved,
        assignedDepartmentIds: staffRole.assignedDepartmentIds,
        assignedCourseCodes: const [],
        canManageDepartmentHeads: staffRole.canManageDepartmentHeads,
        canApproveStudents: staffRole.canApproveStudents,
        canManageContentAndSchedules: staffRole.canManageContentAndSchedules,
        delegationExpiresAtMillis: staffRole.delegationExpiresAtMillis,
      );
    }
    if (staffRole != null &&
        staffRole.active &&
        staffRole.role == UserRole.departmentHead &&
        staffRole.assignedDepartmentIds.isNotEmpty) {
      return baseProfile.copyWith(
        role: UserRole.departmentHead,
        verificationStatus: VerificationStatus.approved,
        assignedDepartmentIds: staffRole.assignedDepartmentIds,
        assignedCourseCodes: const [],
        canManageDepartmentHeads: false,
        canApproveStudents: false,
        canManageContentAndSchedules: false,
        delegationExpiresAtMillis: 0,
      );
    }
    if (staffRole != null &&
        staffRole.active &&
        staffRole.role == UserRole.facultyMember &&
        staffRole.assignedDepartmentIds.isNotEmpty &&
        staffRole.assignedCourseCodes.isNotEmpty) {
      return baseProfile.copyWith(
        role: UserRole.facultyMember,
        verificationStatus: VerificationStatus.approved,
        assignedDepartmentIds: staffRole.assignedDepartmentIds,
        assignedCourseCodes: staffRole.assignedCourseCodes,
        canManageDepartmentHeads: false,
        canApproveStudents: false,
        canManageContentAndSchedules: false,
        delegationExpiresAtMillis: 0,
      );
    }
    return baseProfile.copyWith(
      role: UserRole.student,
      assignedDepartmentIds: const [],
      assignedCourseCodes: const [],
      canManageDepartmentHeads: false,
      canApproveStudents: false,
      canManageContentAndSchedules: false,
      delegationExpiresAtMillis: 0,
    );
  }

  @override
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId) {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty || departmentId.trim().isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('users')
        .where('departmentId', isEqualTo: departmentId)
        .snapshots()
        .map((snap) => snap.docs.map(UserProfileDto.fromDoc).toList())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'users', auth: auth);
      }
      throw error;
    });
  }

  @override
  Stream<List<UserProfile>> observeAllUsers() {
    final uid = auth.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      return Stream.value(const []);
    }
    return db
        .collection('users')
        .snapshots()
        .map((snap) => snap.docs.map(UserProfileDto.fromDoc).toList())
        .handleError((Object error) {
      if (auth.currentUser?.uid == uid) {
        handleFirestoreError(error, OperationType.list, 'users', auth: auth);
      }
      throw error;
    });
  }

  @override
  Future<void> upsertOwnEnrollment({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
  }) async {
    final docPath = 'users/${session.uid}';
    try {
      final uid = _requireUserId();
      if (uid != session.uid) {
        throw StateError('Signed-in user changed; refusing cross-user write.');
      }
      final userRef = db.collection('users').doc(uid);
      final existingSnap = await userRef.get();

      if (!existingSnap.exists) {
        await userRef.set({
          'uid': uid,
          'displayName': displayName,
          'studentNumber': studentNumber,
          'role': UserRole.student.wireName,
          'verificationStatus': VerificationStatus.pending.wireName,
          'statusReason': '',
          'collegeId': collegeId,
          'departmentId': departmentId,
          'majorId': majorId,
          'groupId': groupId,
          'academicYear': academicYear.wireName,
          'assignedDepartmentIds': const <String>[],
          'assignedCourseCodes': const <String>[],
          'canManageDepartmentHeads': false,
          'canApproveStudents': false,
          'canManageContentAndSchedules': false,
          'delegationExpiresAt': null,
          'rosterBound': false,
          'notificationsEnabled': true,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        final current = UserProfileDto.fromDoc(existingSnap);
        if (current.isIdentityLockedForStudentEdit()) {
          throw StateError(
            'بيانات الانتساب المعتمدة أو المرتبطة بكشف الكلية محمية؛ قدّم طلب تعديل إداري لتغييرها.',
          );
        }
        await userRef.update({
          'displayName': displayName,
          'studentNumber': studentNumber,
          'collegeId': collegeId,
          'departmentId': departmentId,
          'majorId': majorId,
          'groupId': groupId,
          'academicYear': academicYear.wireName,
          'verificationStatus': VerificationStatus.pending.wireName,
          'statusReason': '',
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }

      if (session.email.trim().isNotEmpty) {
        await userRef.collection('private').doc('contact').set({
          'email': session.email,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (e) {
      handleFirestoreError(e, OperationType.write, docPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> ensureBootstrappedAdminProfile(AuthUserSession session) async {
    if (session.email.toLowerCase() !=
        BootstrapConstants.bootstrappedAdminEmail.toLowerCase()) {
      return;
    }
    final docPath = 'users/${session.uid}';
    try {
      final uid = _requireUserId();
      if (uid != session.uid) {
        throw StateError('Signed-in user mismatch.');
      }
      final res = await functionsClient?.bootstrapSystemAdmin();
      if (res is FunctionsCallSuccess<void>) {
        try {
          await auth.currentUser?.getIdToken(true);
        } catch (_) {}
      }
      final userRef = db.collection('users').doc(uid);
      final snap = await userRef.get();
      if (!snap.exists) {
        await userRef.set({
          'uid': uid,
          'displayName': session.displayName.trim().isEmpty
              ? 'مشرف النظام'
              : session.displayName,
          'studentNumber': '',
          'role': UserRole.student.wireName,
          'verificationStatus': VerificationStatus.pending.wireName,
          'statusReason': '',
          'collegeId': 'col_eng',
          'departmentId': 'dept_cs',
          'majorId': 'major_ai',
          'groupId': '',
          'academicYear': AcademicYear.all.wireName,
          'assignedDepartmentIds': const <String>[],
          'assignedCourseCodes': const <String>[],
          'canManageDepartmentHeads': false,
          'canApproveStudents': false,
          'canManageContentAndSchedules': false,
          'delegationExpiresAt': null,
          'rosterBound': false,
          'notificationsEnabled': true,
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        if (session.email.trim().isNotEmpty) {
          await userRef.collection('private').doc('contact').set({
            'email': session.email,
            'updatedAt': FieldValue.serverTimestamp(),
          });
        }
      }
    } catch (e) {
      handleFirestoreError(e, OperationType.create, docPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> updateVerificationStatus({
    required String targetUid,
    required VerificationStatus newStatus,
    String reason = '',
  }) async {
    final docPath = 'users/$targetUid';
    try {
      _requireUserId();
      if (targetUid.trim().isEmpty) {
        throw ArgumentError('targetUid must not be empty');
      }
      final effectiveReason =
          newStatus == VerificationStatus.approved ? '' : reason.trim();
      await db.collection('users').doc(targetUid).update({
        'verificationStatus': newStatus.wireName,
        'statusReason': effectiveReason,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      handleFirestoreError(e, OperationType.update, docPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> updateAffiliationByStaff({
    required String targetUid,
    required String studentNumber,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required bool rosterBound,
  }) async {
    final docPath = 'users/$targetUid';
    try {
      _requireUserId();
      if (targetUid.trim().isEmpty) {
        throw ArgumentError('targetUid must not be empty');
      }
      await db.collection('users').doc(targetUid).update({
        'verificationStatus': VerificationStatus.approved.wireName,
        'statusReason': '',
        'studentNumber': studentNumber,
        'majorId': majorId,
        'groupId': groupId,
        'academicYear': academicYear.wireName,
        'rosterBound': rosterBound,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      handleFirestoreError(e, OperationType.update, docPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> assignRoleAndDepartments({
    required String targetUid,
    required UserRole role,
    required VerificationStatus verificationStatus,
    required List<String> assignedDepartmentIds,
    bool canManageDepartmentHeads = false,
    List<String> assignedCourseCodes = const [],
    bool canApproveStudents = false,
    bool canManageContentAndSchedules = false,
    int delegationExpiresAtMillis = 0,
  }) async {
    final docPath = 'users/$targetUid';
    try {
      final currentUid = _requireUserId();
      if (targetUid.trim().isEmpty) {
        throw ArgumentError('targetUid must not be empty');
      }
      if (role == UserRole.systemAdmin) {
        throw ArgumentError(
          'SYSTEM_ADMIN promotion requires trusted server provisioning.',
        );
      }
      final cleanDeptIds = role == UserRole.student
          ? const <String>[]
          : assignedDepartmentIds.toSet().toList();
      final cleanCourseCodes = role == UserRole.facultyMember
          ? assignedCourseCodes
              .map((e) => e.trim().toUpperCase())
              .where((e) => e.isNotEmpty)
              .toSet()
              .toList()
          : const <String>[];
      final effectiveCanManageHeads =
          role == UserRole.dean && canManageDepartmentHeads;
      final effectiveCanApproveStudents =
          role == UserRole.dean && canApproveStudents;
      final effectiveCanManageContent =
          role == UserRole.dean && canManageContentAndSchedules;
      final effectiveExpiry = (role == UserRole.dean &&
              (effectiveCanManageHeads ||
                  effectiveCanApproveStudents ||
                  effectiveCanManageContent) &&
              delegationExpiresAtMillis > 0)
          ? Timestamp.fromMillisecondsSinceEpoch(delegationExpiresAtMillis)
          : null;

      final serverRes = await functionsClient?.assignAcademicRole(
        targetUid: targetUid,
        role: role,
        verificationStatus: verificationStatus,
        assignedDepartmentIds: cleanDeptIds,
        assignedCourseCodes: cleanCourseCodes,
        canManageDepartmentHeads: effectiveCanManageHeads,
        canApproveStudents: effectiveCanApproveStudents,
        canManageContentAndSchedules: effectiveCanManageContent,
        delegationExpiresAtMillis: delegationExpiresAtMillis,
      );
      if (serverRes is FunctionsCallSuccess<void>) return;
      if (serverRes is FunctionsCallFailure<void>) {
        throw serverRes.error;
      }

      final batch = db.batch();
      final staffRoleRef = db.collection('staff_roles').doc(targetUid);
      if (role == UserRole.departmentHead ||
          role == UserRole.dean ||
          role == UserRole.facultyMember) {
        batch.set(staffRoleRef, {
          'uid': targetUid,
          'role': role.wireName,
          'assignedDepartmentIds': cleanDeptIds,
          'assignedCourseCodes': cleanCourseCodes,
          'canManageDepartmentHeads': effectiveCanManageHeads,
          'canApproveStudents': effectiveCanApproveStudents,
          'canManageContentAndSchedules': effectiveCanManageContent,
          'delegationExpiresAt': effectiveExpiry,
          'active': true,
          'assignedByUid': currentUid,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else {
        batch.delete(staffRoleRef);
      }
      batch.update(db.collection('users').doc(targetUid), {
        'role': role.wireName,
        'verificationStatus': verificationStatus.wireName,
        'assignedDepartmentIds': cleanDeptIds,
        'assignedCourseCodes': cleanCourseCodes,
        'canManageDepartmentHeads': effectiveCanManageHeads,
        'canApproveStudents': effectiveCanApproveStudents,
        'canManageContentAndSchedules': effectiveCanManageContent,
        'delegationExpiresAt': effectiveExpiry,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      await batch.commit();
    } catch (e) {
      handleFirestoreError(e, OperationType.update, docPath, auth: auth);
      rethrow;
    }
  }

  @override
  Future<void> updateNotificationsEnabled(String uid, bool enabled) async {
    final docPath = 'users/$uid';
    try {
      final currentUid = _requireUserId();
      if (currentUid != uid) {
        throw StateError('Refusing cross-user notifications preference write.');
      }
      await db.collection('users').doc(uid).update({
        'notificationsEnabled': enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      handleFirestoreError(e, OperationType.update, docPath, auth: auth);
      rethrow;
    }
  }
}
