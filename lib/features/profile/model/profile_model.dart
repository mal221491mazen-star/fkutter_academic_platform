import '../../../core/audit/audit_model.dart';
import '../../../core/identity/user_profile_model.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/notifications/fcm_token_model.dart';
import '../../../core/roster/roster_model.dart';
import '../../auth/model/auth_model.dart';

abstract interface class ProfileModel {
  Stream<List<AffiliationChangeRequest>> observeMyAffiliationChangeRequests(
    String uid,
  );
  Future<void> updateNotificationsEnabled(String uid, bool enabled);
  Future<String> submitAffiliationChangeRequest({
    required UserProfile actor,
    required String requestedStudentNumber,
    required String requestedCollegeId,
    required String requestedDepartmentId,
    required String requestedMajorId,
    required String requestedGroupId,
    required AcademicYear requestedAcademicYear,
    required String reason,
  });
  Future<void> signOut({String uid = ''});
}

class FirestoreProfileModel implements ProfileModel {
  FirestoreProfileModel({
    required this.authModel,
    required this.userProfileModel,
    required this.rosterModel,
    required this.auditModel,
    this.fcmTokenModel,
  });

  final AuthModel authModel;
  final UserProfileModel userProfileModel;
  final RosterModel rosterModel;
  final AuditModel auditModel;
  final FcmTokenModel? fcmTokenModel;

  @override
  Stream<List<AffiliationChangeRequest>> observeMyAffiliationChangeRequests(
    String uid,
  ) =>
      rosterModel.observeMyAffiliationChangeRequests(uid);

  @override
  Future<void> updateNotificationsEnabled(String uid, bool enabled) async {
    await userProfileModel.updateNotificationsEnabled(uid, enabled);
    await fcmTokenModel?.syncCurrentDeviceToken(
      uid: uid,
      notificationsEnabled: enabled,
    );
  }

  @override
  Future<String> submitAffiliationChangeRequest({
    required UserProfile actor,
    required String requestedStudentNumber,
    required String requestedCollegeId,
    required String requestedDepartmentId,
    required String requestedMajorId,
    required String requestedGroupId,
    required AcademicYear requestedAcademicYear,
    required String reason,
  }) async {
    final cleanNo = requestedStudentNumber.trim();
    final cleanReason = reason.trim();
    if (cleanNo.length < 3 || cleanNo.length > 30) {
      throw ArgumentError('يرجى إدخال رقم جامعي صحيح.');
    }
    if (requestedDepartmentId.trim().isEmpty ||
        requestedMajorId.trim().isEmpty) {
      throw ArgumentError('يرجى اختيار القسم والتخصص المطلوبين.');
    }
    if (cleanReason.length < 5) {
      throw ArgumentError('يرجى كتابة سبب الطلب (5 أحرف على الأقل).');
    }
    final req = AffiliationChangeRequest(
      id: '',
      uid: actor.uid,
      studentName: actor.displayName,
      currentStudentNumber: actor.studentNumber,
      currentDepartmentId: actor.departmentId,
      requestedStudentNumber: cleanNo,
      requestedCollegeId: requestedCollegeId.trim().isEmpty
          ? actor.collegeId
          : requestedCollegeId,
      requestedDepartmentId: requestedDepartmentId,
      requestedMajorId: requestedMajorId,
      requestedGroupId: requestedGroupId.trim(),
      requestedAcademicYear: requestedAcademicYear,
      reason: cleanReason,
      status: AffiliationRequestStatus.pending,
    );
    final reqId = await rosterModel.submitAffiliationChangeRequest(req);
    await auditModel.recordLog(
      action: 'AFFILIATION_CHANGE_REQUESTED',
      actorUid: actor.uid,
      actorName: actor.displayName,
      departmentId: actor.departmentId,
      targetType: 'AFFILIATION_REQUEST',
      targetId: reqId,
      summary:
          'طلب تعديل انتساب من ${actor.studentNumber} إلى $requestedDepartmentId / $requestedGroupId',
    );
    return reqId;
  }

  @override
  Future<void> signOut({String uid = ''}) async {
    if (uid.trim().isNotEmpty) {
      try {
        await fcmTokenModel?.unregisterCurrentDeviceToken(uid);
      } catch (_) {}
    }
    await authModel.signOut();
  }
}
