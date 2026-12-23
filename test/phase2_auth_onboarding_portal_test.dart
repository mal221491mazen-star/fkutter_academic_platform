import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_academic_platform/app_container.dart';
import 'package:flutter_academic_platform/core/catalog/catalog_model.dart';
import 'package:flutter_academic_platform/core/config/firebase_bootstrap.dart';
import 'package:flutter_academic_platform/core/config/firebase_constants.dart';
import 'package:flutter_academic_platform/core/identity/user_profile_model.dart';
import 'package:flutter_academic_platform/core/model/academic_catalog_models.dart';
import 'package:flutter_academic_platform/core/model/academic_enums.dart';
import 'package:flutter_academic_platform/core/model/academic_post.dart';
import 'package:flutter_academic_platform/core/model/batch_commit_models.dart';
import 'package:flutter_academic_platform/core/model/notification_and_audit_models.dart';
import 'package:flutter_academic_platform/core/model/roster_and_import_models.dart';
import 'package:flutter_academic_platform/core/model/user_profile.dart';
import 'package:flutter_academic_platform/core/roster/roster_model.dart';
import 'package:flutter_academic_platform/core/storage/cloud_storage_model.dart';
import 'package:flutter_academic_platform/core/ui/theme/app_theme.dart';
import 'package:flutter_academic_platform/features/announcements/model/announcements_model.dart';
import 'package:flutter_academic_platform/features/auth/controller/auth_controller.dart';
import 'package:flutter_academic_platform/features/auth/model/auth_model.dart';
import 'package:flutter_academic_platform/features/auth/view/auth_screen.dart';
import 'package:flutter_academic_platform/features/governance/model/governance_model.dart';
import 'package:flutter_academic_platform/features/governance/model/student_roster_import_analyzer.dart';
import 'package:flutter_academic_platform/features/notifications/model/notifications_model.dart';
import 'package:flutter_academic_platform/features/onboarding/model/onboarding_model.dart';
import 'package:flutter_academic_platform/features/onboarding/view/enrollment_onboarding_screen.dart';
import 'package:flutter_academic_platform/features/onboarding/view/verification_pending_screen.dart';
import 'package:flutter_academic_platform/features/portal/model/governance_report_exporter.dart';
import 'package:flutter_academic_platform/features/portal/view/main_portal_scaffold.dart';
import 'package:flutter_academic_platform/features/profile/model/profile_model.dart';
import 'package:flutter_academic_platform/features/regulations/model/regulation_document.dart';
import 'package:flutter_academic_platform/features/regulations/model/regulations_model.dart';
import 'package:flutter_academic_platform/features/schedule/model/course_schedule_entry.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_exception.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_import_analyzer.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_model.dart';
import 'package:flutter_academic_platform/features/tasks/model/academic_task.dart';
import 'package:flutter_academic_platform/features/tasks/model/tasks_model.dart';
import 'package:flutter_academic_platform/main.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAuthModel implements AuthModel {
  _FakeAuthModel({this.session, this.throwOnInteractiveSignIn});

  AuthUserSession? session;
  final Object? throwOnInteractiveSignIn;
  final _ctrl = StreamController<AuthUserSession?>.broadcast();

  @override
  AuthUserSession? currentSession() => session;

  @override
  Stream<AuthUserSession?> observeAuthSession() => _ctrl.stream;

  @override
  Future<AuthUserSession?> attemptLightweightGoogleSignIn() async => null;

  @override
  Future<AuthUserSession?> interactiveGoogleSignIn() async {
    if (throwOnInteractiveSignIn != null) throw throwOnInteractiveSignIn!;
    return session;
  }

  @override
  Future<AuthUserSession> signInWithGoogleIdToken(String idToken) async {
    throw UnimplementedError();
  }

  @override
  Future<void> signOut() async {
    session = null;
    _ctrl.add(null);
  }
}

class _FakeCatalogModel implements CatalogModel {
  @override
  Stream<List<College>> observeColleges({bool includeInactive = false}) =>
      Stream.value(DefaultAcademicCatalog.colleges);

  @override
  Stream<List<Department>> observeDepartments({bool includeInactive = false}) =>
      Stream.value(DefaultAcademicCatalog.departments);

  @override
  Stream<List<Major>> observeMajors({bool includeInactive = false}) =>
      Stream.value(DefaultAcademicCatalog.majors);

  @override
  Stream<List<StudyGroup>> observeStudyGroups({bool includeInactive = false}) =>
      Stream.value(DefaultAcademicCatalog.studyGroups);

  @override
  Future<void> saveCollege(College college) async {}
  @override
  Future<void> saveDepartment(Department department) async {}
  @override
  Future<void> saveMajor(Major major) async {}
  @override
  Future<void> saveStudyGroup(StudyGroup studyGroup) async {}
  @override
  Future<void> seedInitialCatalogIfEmpty() async {}
  @override
  Future<void> updateDepartmentScheduleChangePolicy(
    String departmentId,
    bool requireReason,
  ) async {}
}

class _FakeUserProfileModel implements UserProfileModel {
  _FakeUserProfileModel(this.profile);

  UserProfile? profile;

  @override
  Stream<UserProfile?> observeUserProfile(String uid) => Stream.value(profile);

  @override
  Stream<List<UserProfile>> observeAllUsers() => Stream.value(const []);

  @override
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId) =>
      Stream.value(const []);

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
  }) async {}

  @override
  Future<void> ensureBootstrappedAdminProfile(AuthUserSession session) async {}

  @override
  Future<void> updateAffiliationByStaff({
    required String targetUid,
    required String studentNumber,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required bool rosterBound,
  }) async {}

  @override
  Future<void> updateNotificationsEnabled(String uid, bool enabled) async {}

  @override
  Future<void> updateVerificationStatus({
    required String targetUid,
    required VerificationStatus newStatus,
    String reason = '',
  }) async {}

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
  }) async {}
}

class _FakeRosterModel implements RosterModel {
  @override
  Future<RosterClaimOutcome> attemptRosterSelfBind({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    String? activationCode,
  }) async =>
      const RosterPendingManualReview(reasonAr: 'للمراجعة اليدوية');

  @override
  Future<BatchCommitOutcome> commitStudentRosterBatch({
    required List<StudentRosterEntry> entriesToUpsert,
    required Map<String, String> plainActivationCodesByStudentNumber,
    required String departmentId,
    required String fileName,
    required int totalRows,
    required int skippedCount,
    required int preFailedCount,
    required String actorUid,
    required String actorName,
    required String batchId,
  }) async =>
      const BatchCommitOutcome(
        batchId: 'b1',
        createdCount: 0,
        updatedCount: 0,
        skippedCount: 0,
        failedCount: 0,
      );

  @override
  Stream<List<AffiliationChangeRequest>> observeAffiliationChangeRequests(
    String? departmentId,
  ) =>
      Stream.value(const []);

  @override
  Stream<List<StudentRosterEntry>> observeAllRoster() =>
      Stream.value(const []);

  @override
  Stream<List<StudentRosterEntry>> observeDepartmentRoster(
    String departmentId,
  ) =>
      Stream.value(const []);

  @override
  Stream<List<ImportBatchRecord>> observeImportBatches(String? departmentId) =>
      Stream.value(const []);

  @override
  Stream<List<AffiliationChangeRequest>> observeMyAffiliationChangeRequests(
    String uid,
  ) =>
      Stream.value(const []);

  @override
  Future<void> recordScheduleImportBatch(ImportBatchRecord record) async {}

  @override
  Future<void> reviewAffiliationChangeRequest({
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewerUid,
    required String reviewNote,
  }) async {}

  @override
  Future<String> submitAffiliationChangeRequest(
    AffiliationChangeRequest request,
  ) async =>
      'req1';
}

Widget _wrapRtl(Widget home) => MaterialApp(
      theme: AppTheme.light,
      home: Directionality(textDirection: TextDirection.rtl, child: home),
    );

class _FakeNotificationsModel implements NotificationsModel {
  @override
  Future<String> createTargetedNotification({
    required String postId,
    required String title,
    required String body,
    required PostCategory category,
    required String departmentId,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required String createdByUid,
    AcademicPostScope scope = AcademicPostScope.department,
  }) async =>
      'n1';
  @override
  Future<void> markNotificationRead(String uid, String notificationId) async {}
  @override
  Stream<List<TargetedNotification>> observeAllNotifications() =>
      Stream.value(const []);
  @override
  Stream<List<TargetedNotification>> observeDepartmentNotifications(
    String departmentId,
  ) =>
      Stream.value(const []);
  @override
  Stream<List<NotificationDispatchLog>> observeNotificationDispatches(
    String? departmentId,
  ) =>
      Stream.value(const []);
  @override
  Stream<List<TargetedNotification>> observeNotificationsForStudent(
    UserProfile profile,
  ) =>
      Stream.value(const []);
  @override
  Stream<Set<String>> observeReadNotificationIds(String uid) =>
      Stream.value(const {});
  @override
  Future<void> recordNotificationDispatchLog(
    NotificationDispatchLog log,
  ) async {}
}

class _FakeAnnouncementsModel implements AnnouncementsModel {
  @override
  Future<void> changePostStatus({
    required UserProfile actor,
    required AcademicPost post,
    required PostStatus newStatus,
    required bool sendNotificationOnPublish,
  }) async {}
  @override
  Future<AcademicPost?> getPostById(String postId) async => null;
  @override
  Stream<List<AcademicPost>> observeAllPosts() => Stream.value(const []);
  @override
  Stream<List<AcademicPost>> observeDepartmentPosts(String departmentId) =>
      Stream.value(const []);
  @override
  Stream<List<AcademicPost>> observePublishedPostsForStudent(
    UserProfile profile,
  ) =>
      Stream.value(const []);
  @override
  Stream<List<AcademicPost>> observeRecentAnnouncements(
    UserProfile profile, {
    String? managementDeptId,
  }) =>
      Stream.value(const []);
  @override
  Future<String> savePostWithPolicy({
    required UserProfile actor,
    AcademicPost? existingPost,
    required String title,
    required String content,
    required PostCategory category,
    required PostStatus status,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    int? dueAtMillis,
    String? courseName,
    String? taskInstructions,
    required List<PostAttachment> attachments,
    required bool notifyAudience,
    bool pinned = false,
    AnnouncementType announcementType = AnnouncementType.generalNews,
    AcademicPostScope scope = AcademicPostScope.department,
    String courseCode = '',
    bool isSharedCourse = false,
    void Function(UploadProgressState)? onUploadProgress,
  }) async =>
      'p1';
  @override
  Future<void> toggleAnnouncementPin({
    required UserProfile actor,
    required AcademicPost post,
    required bool pinned,
  }) async {}
}

class _FakeProfileModel implements ProfileModel {
  @override
  Stream<List<AffiliationChangeRequest>> observeMyAffiliationChangeRequests(
    String uid,
  ) =>
      Stream.value(const []);
  @override
  Future<void> signOut({String uid = ''}) async {}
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
  }) async =>
      'req1';
  @override
  Future<void> updateNotificationsEnabled(String uid, bool enabled) async {}
}

class _FakeTasksModel implements TasksModel {
  @override
  Future<void> deleteTask({
    required UserProfile actor,
    required AcademicTask task,
  }) async {}
  @override
  Stream<List<AcademicTask>> observeAllTasks() => Stream.value(const []);
  @override
  Stream<List<AcademicTask>> observeDepartmentTasks(String departmentId) =>
      Stream.value(const []);
  @override
  Stream<List<AcademicTask>> observeTasksForStudent(UserProfile profile) =>
      Stream.value(const []);
  @override
  Future<String> saveTaskWithPolicy({
    required UserProfile actor,
    String? existingId,
    required String title,
    required String description,
    required String courseCode,
    required String courseName,
    required AcademicTaskType taskType,
    required TaskPriority priority,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    required int dueAtMillis,
    required int points,
    required String instructorName,
    required String submissionMethod,
    List<PostAttachment> attachments = const [],
    bool notifyAudience = true,
    void Function(UploadProgressState)? onUploadProgress,
  }) async =>
      't1';
  @override
  Future<void> toggleTaskCompleted({
    required String uid,
    required String taskId,
    required bool completed,
  }) async {}
}

class _FakeRegulationsModel implements RegulationsModel {
  @override
  Future<void> deleteRegulation({
    required UserProfile actor,
    required RegulationDocument regulation,
  }) async {}
  @override
  Stream<List<RegulationDocument>> observeAllRegulations() =>
      Stream.value(const []);
  @override
  Stream<List<RegulationDocument>> observeRegulationsForDepartmentHead(
    List<String> assignedDepartmentIds,
  ) =>
      Stream.value(const []);
  @override
  Stream<List<RegulationDocument>> observeRegulationsForStudent(
    String departmentId,
  ) =>
      Stream.value(const []);
  @override
  Future<void> recordRegulationOpened({
    required UserProfile actor,
    required RegulationDocument regulation,
    String actionType = 'OPEN_PDF',
  }) async {}
  @override
  Future<String> saveRegulationWithPolicy({
    required UserProfile actor,
    String? existingId,
    required String title,
    required String description,
    required String documentCode,
    required RegulationScope scope,
    required String collegeId,
    required String departmentId,
    required AcademicYear academicLevel,
    required String versionLabel,
    required String fileName,
    required int fileSizeBytes,
    required String pdfUrl,
    required String articleHighlights,
    void Function(UploadProgressState)? onUploadProgress,
  }) async =>
      'r1';
}

class _FakeCloudStorageModel implements CloudStorageModel {
  @override
  Future<File> downloadStorageFile({
    required String urlOrReference,
    required File destinationFile,
    void Function(double progress)? onProgress,
  }) async =>
      destinationFile;
  @override
  bool isFirebaseStorageUrl(String urlOrRef) => false;
  @override
  Future<UploadedFileResult> uploadPostAttachment({
    required File localFile,
    required AcademicPostScope scope,
    required String departmentId,
    required String postId,
    required String originalFileName,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) =>
      throw UnimplementedError();
  @override
  Future<UploadedFileResult> uploadRegulationPdf({
    required File localFile,
    required RegulationScope scope,
    required String departmentId,
    required String regulationId,
    required String originalFileName,
    void Function(double progress)? onProgress,
  }) =>
      throw UnimplementedError();
  @override
  Future<UploadedFileResult> uploadTaskAttachment({
    required File localFile,
    required String departmentId,
    required String taskId,
    required String originalFileName,
    required String mimeType,
    void Function(double progress)? onProgress,
  }) =>
      throw UnimplementedError();
}

class _FakeScheduleModel implements ScheduleModel {
  @override
  Future<SchedulePublishCommitResult> commitScheduleImportWithNotification({
    required UserProfile actor,
    required String authorizedDepartmentId,
    required String collegeId,
    required ScheduleImportAnalysis preview,
    required bool sendNotification,
    required String customNotificationTitle,
    required String customNotificationBody,
    required List<UserProfile> approvedDepartmentUsers,
    required List<StudentRosterEntry> departmentRoster,
  }) async =>
      const SchedulePublishCommitResult(
        batchOutcome: BatchCommitOutcome(
          batchId: 'b1',
          createdCount: 0,
          updatedCount: 0,
          skippedCount: 0,
          failedCount: 0,
        ),
        dispatchAttempted: false,
        dispatchSucceeded: false,
      );

  @override
  Future<void> deleteScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
  }) async {}

  @override
  Stream<List<ScheduleException>> observeAllScheduleExceptions() =>
      Stream.value(const []);

  @override
  Stream<List<CourseScheduleEntry>> observeAllSchedules() =>
      Stream.value(const []);

  @override
  Stream<List<CourseScheduleEntry>> observeDepartmentSchedule(
    String departmentId, {
    bool includeInactive = false,
  }) =>
      Stream.value(const []);

  @override
  Stream<List<ScheduleException>> observeDepartmentScheduleExceptions(
    String departmentId, {
    bool includeClosed = true,
  }) =>
      Stream.value(const []);

  @override
  Stream<List<CourseScheduleEntry>> observeStudentSchedule(
    UserProfile profile,
  ) =>
      Stream.value(const []);

  @override
  Stream<List<ScheduleException>> observeStudentScheduleExceptions(
    UserProfile profile,
  ) =>
      Stream.value(const []);

  @override
  Future<String> saveScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
    required bool isNew,
  }) async =>
      's1';

  @override
  Future<String> saveScheduleExceptionWithPolicy({
    required UserProfile actor,
    String? existingId,
    required String collegeId,
    required String departmentId,
    required String majorId,
    String groupId = '',
    required AcademicYear academicYear,
    String linkedScheduleId = '',
    required String courseCode,
    required String courseName,
    required String instructorName,
    required ScheduleChangeType changeType,
    ScheduleChangeStatus status = ScheduleChangeStatus.published,
    ScheduleDeliveryMode deliveryMode = ScheduleDeliveryMode.inPerson,
    String onlineMeetingUrl = '',
    MakeupRelationType makeupRelation = MakeupRelationType.additional,
    required int eventDateMillis,
    required String eventDateLabel,
    required WeekdayArabic dayOfWeek,
    String originalTimeRange = '',
    String originalRoom = '',
    String newStartTime = '',
    String newEndTime = '',
    String newRoom = '',
    SessionType sessionType = SessionType.lecture,
    String reason = '',
    bool requireReasonByPolicy = false,
    bool notifyAudience = true,
  }) async =>
      'ex1';

  @override
  Future<void> seedInitialScheduleIfEmpty({
    required String creatorUid,
    String? departmentId,
  }) async {}

  @override
  Future<void> updateDepartmentReasonPolicy({
    required UserProfile actor,
    required String departmentId,
    required bool requireReason,
  }) async {}

  @override
  Future<void> updateScheduleExceptionStatusWithPolicy({
    required UserProfile actor,
    required ScheduleException exception,
    required ScheduleChangeStatus newStatus,
    bool notifyAudience = false,
  }) async {}
}

class _FakeGovernanceModel implements GovernanceModel {
  @override
  Future<void> assignRoleWithPolicy({
    required UserProfile actor,
    required UserProfile targetUser,
    required UserRole newRole,
    required VerificationStatus newStatus,
    required List<String> assignedDepartmentIds,
    bool canManageDepartmentHeads = false,
    List<String> assignedCourseCodes = const [],
    bool canApproveStudents = false,
    bool canManageContentAndSchedules = false,
    int delegationExpiresAtMillis = 0,
  }) async {}

  @override
  Future<StudentRosterCommitResult> commitStudentRosterImport({
    required UserProfile actor,
    required String authorizedDepartmentId,
    required StudentRosterImportAnalysis preview,
  }) async =>
      const StudentRosterCommitResult(
        batchOutcome: BatchCommitOutcome(
          batchId: 'b1',
          createdCount: 0,
          updatedCount: 0,
          skippedCount: 0,
          failedCount: 0,
        ),
      );

  @override
  Stream<List<AffiliationChangeRequest>> observeAffiliationChangeRequests(
    String? departmentId,
  ) =>
      Stream.value(const []);

  @override
  Stream<List<StudentRosterEntry>> observeAllRoster() =>
      Stream.value(const []);

  @override
  Stream<List<UserProfile>> observeAllUsers() => Stream.value(const []);

  @override
  Stream<List<AuditLogEntry>> observeAuditLogs(String? departmentId) =>
      Stream.value(const []);

  @override
  Stream<List<StudentRosterEntry>> observeDepartmentRoster(
    String departmentId,
  ) =>
      Stream.value(const []);

  @override
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId) =>
      Stream.value(const []);

  @override
  Stream<List<ImportBatchRecord>> observeImportBatches(String? departmentId) =>
      Stream.value(const []);

  @override
  Future<void> reviewAffiliationChangeRequest({
    required UserProfile actor,
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewNote,
  }) async {}

  @override
  Future<void> reviewStudentWithPolicy({
    required UserProfile actor,
    required UserProfile student,
    required VerificationStatus newStatus,
    String reason = '',
  }) async {}

  @override
  Future<void> saveDepartment({
    required UserProfile actor,
    required Department department,
  }) async {}

  @override
  Future<void> saveMajor({
    required UserProfile actor,
    required Major major,
  }) async {}

  @override
  Future<void> saveStudyGroup({
    required UserProfile actor,
    required StudyGroup studyGroup,
  }) async {}
}

AppContainer _fakeContainer(UserProfile? profile, _FakeAuthModel auth) =>
    AppContainer(
      bootstrap: const FirebaseBootstrapResult(
        isInitialized: false,
        databaseId: FirebaseConstants.firestoreDatabaseId,
      ),
      authModelOverride: auth,
      userProfileModelOverride: _FakeUserProfileModel(profile),
      catalogModelOverride: _FakeCatalogModel(),
      rosterModelOverride: _FakeRosterModel(),
      notificationsModelOverride: _FakeNotificationsModel(),
      announcementsModelOverride: _FakeAnnouncementsModel(),
      profileModelOverride: _FakeProfileModel(),
      tasksModelOverride: _FakeTasksModel(),
      regulationsModelOverride: _FakeRegulationsModel(),
      scheduleModelOverride: _FakeScheduleModel(),
      governanceModelOverride: _FakeGovernanceModel(),
      cloudStorageModelOverride: _FakeCloudStorageModel(),
    );

void main() {
  const session = AuthUserSession(
    uid: 'u1',
    displayName: 'أحمد صالح',
    email: 'ahmed@univ.edu',
  );

  group('AuthScreen', () {
    testWidgets('shows error banner when interactive Google sign-in fails', (
      tester,
    ) async {
      final auth = _FakeAuthModel(
        throwOnInteractiveSignIn: StateError('فشل الاتصال بخدمة Google'),
      );
      final ctrl = AuthController(authModel: auth);
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(_wrapRtl(AuthScreen(controller: ctrl)));
      await tester.pump(const Duration(milliseconds: 400));

      final btn = find.byKey(const Key('google_sign_in_button'));
      await tester.ensureVisible(btn);
      await tester.tap(btn);
      await tester.pumpAndSettle();

      expect(find.text('فشل الاتصال بخدمة Google'), findsOneWidget);
    });
  });

  group('OnboardingModel validation', () {
    test('rejects invalid name, year ALL, and short student number', () async {
      final model = OnboardingModel(
        userProfileModel: _FakeUserProfileModel(null),
        catalogModel: _FakeCatalogModel(),
        rosterModel: _FakeRosterModel(),
      );

      await expectLater(
        () => model.submitEnrollment(
          session: session,
          displayName: 'أ',
          studentNumber: '2024001',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_ai',
          academicYear: AcademicYear.year1,
        ),
        throwsArgumentError,
      );

      await expectLater(
        () => model.submitEnrollment(
          session: session,
          displayName: 'أحمد صالح',
          studentNumber: '2024001',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_ai',
          academicYear: AcademicYear.all,
        ),
        throwsArgumentError,
      );

      await expectLater(
        () => model.claimStudentRoster(
          session: session,
          displayName: 'أحمد صالح',
          studentNumber: '١٢',
        ),
        throwsArgumentError,
      );
    });
  });

  group('AuthenticatedPortalGate routing', () {
    testWidgets('routes null profile to EnrollmentOnboardingScreen', (
      tester,
    ) async {
      final container = _fakeContainer(null, _FakeAuthModel(session: session));
      await tester.pumpWidget(
        _wrapRtl(
          AuthenticatedPortalGate(session: session, appContainer: container),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(EnrollmentOnboardingScreen), findsOneWidget);
    });

    testWidgets('routes rejected profile to VerificationPendingScreen with reason', (
      tester,
    ) async {
      const rejected = UserProfile(
        uid: 'u1',
        displayName: 'أحمد صالح',
        studentNumber: '2024001',
        role: UserRole.student,
        verificationStatus: VerificationStatus.rejected,
        statusReason: 'الرقم الجامعي غير مطابق',
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: 'major_ai',
        academicYear: AcademicYear.year2,
      );
      final container =
          _fakeContainer(rejected, _FakeAuthModel(session: session));
      await tester.pumpWidget(
        _wrapRtl(
          AuthenticatedPortalGate(session: session, appContainer: container),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(VerificationPendingScreen), findsOneWidget);
      expect(find.byKey(const Key('status_reason_card')), findsOneWidget);
      expect(find.text('الرقم الجامعي غير مطابق'), findsOneWidget);
    });

    testWidgets('routes approved student to portal with student bottom tabs', (
      tester,
    ) async {
      const student = UserProfile(
        uid: 'u1',
        displayName: 'أحمد صالح',
        studentNumber: '2024001',
        role: UserRole.student,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: 'major_ai',
        academicYear: AcademicYear.year2,
      );
      final container =
          _fakeContainer(student, _FakeAuthModel(session: session));
      await tester.pumpWidget(
        _wrapRtl(
          AuthenticatedPortalGate(session: session, appContainer: container),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MainPortalHost), findsOneWidget);
      expect(find.text('حسابي'), findsOneWidget);
      expect(find.text('الإدارة'), findsNothing);
    });

    testWidgets('staff sees Admin tab and offline banner appears when offline', (
      tester,
    ) async {
      const head = UserProfile(
        uid: 'h1',
        displayName: 'د. سالم',
        studentNumber: '',
        role: UserRole.departmentHead,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        assignedDepartmentIds: ['dept_cs'],
      );
      final container = _fakeContainer(head, _FakeAuthModel(session: session));
      await tester.pumpWidget(
        _wrapRtl(
          MainPortalHost(
            session: session,
            initialProfile: head,
            appContainer: container,
            isOnlineStream: Stream.value(false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الإدارة'), findsOneWidget);
      expect(find.byKey(const Key('offline_banner')), findsOneWidget);
    });
  });

  group('GovernanceReportExporter', () {
    test('neutralizes formula injection and emits UTF-8 BOM without PII', () {
      expect(GovernanceReportExporter.csvCell('=SUM(A1)'), '"\'=SUM(A1)"');
      expect(GovernanceReportExporter.csvCell('+cmd'), '"\'+cmd"');
      expect(GovernanceReportExporter.csvCell('a"b'), '"a""b"');

      const admin = UserProfile(
        uid: 'a1',
        displayName: 'مشرف',
        studentNumber: 'SECRET_NO',
        role: UserRole.systemAdmin,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
      );
      const student = UserProfile(
        uid: 's1',
        displayName: 'طالب',
        studentNumber: '2024999',
        role: UserRole.student,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: 'major_ai',
        academicYear: AcademicYear.year1,
      );
      final csv = GovernanceReportExporter.buildRoleScopedCsv(
        actor: admin,
        departments: DefaultAcademicCatalog.departments,
        users: const [student],
        posts: const <AcademicPost>[],
        tasks: const [
          TaskReportItem(
            id: 't1',
            departmentId: 'dept_cs',
            courseCode: 'CS101',
            courseName: 'برمجة',
            title: '=EVIL_TITLE',
            taskTypeLabel: 'واجب',
            priorityLabel: 'مرتفعة',
            points: 10,
            active: true,
          ),
        ],
        schedules: const [],
        regulations: const [],
        completedTaskIds: const {},
      );
      expect(csv.startsWith('\uFEFF'), isTrue);
      expect(csv, contains('DEPARTMENT_SUMMARY'));
      expect(csv, contains('"\'=EVIL_TITLE"'));
      expect(csv, isNot(contains('2024999')));
      expect(csv, isNot(contains('SECRET_NO')));
    });
  });
}
