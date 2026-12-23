import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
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
import 'package:flutter_academic_platform/core/spreadsheet/spreadsheet_parser.dart';
import 'package:flutter_academic_platform/core/storage/cloud_storage_model.dart';
import 'package:flutter_academic_platform/core/ui/offline_available_badge.dart';
import 'package:flutter_academic_platform/core/ui/theme/app_theme.dart';
import 'package:flutter_academic_platform/features/announcements/model/announcements_model.dart';
import 'package:flutter_academic_platform/features/auth/model/auth_model.dart';
import 'package:flutter_academic_platform/features/governance/model/governance_model.dart';
import 'package:flutter_academic_platform/features/governance/model/student_roster_import_analyzer.dart';
import 'package:flutter_academic_platform/features/notifications/model/notifications_model.dart';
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
import 'package:flutter_test/flutter_test.dart';

class _QaAuthModel implements AuthModel {
  _QaAuthModel(this.session);
  AuthUserSession? session;
  @override
  AuthUserSession? currentSession() => session;
  @override
  Stream<AuthUserSession?> observeAuthSession() => Stream.value(session);
  @override
  Future<AuthUserSession?> attemptLightweightGoogleSignIn() async => null;
  @override
  Future<AuthUserSession?> interactiveGoogleSignIn() async => session;
  @override
  Future<AuthUserSession> signInWithGoogleIdToken(String idToken) async =>
      throw UnimplementedError();
  @override
  Future<void> signOut() async => session = null;
}

class _QaCatalogModel implements CatalogModel {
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

class _QaUserProfileModel implements UserProfileModel {
  _QaUserProfileModel(this.profile);
  final UserProfile profile;
  @override
  Stream<UserProfile?> observeUserProfile(String uid) => Stream.value(profile);
  @override
  Stream<List<UserProfile>> observeAllUsers() => Stream.value([profile]);
  @override
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId) =>
      Stream.value([profile]);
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

class _QaRosterModel implements RosterModel {
  @override
  Future<RosterClaimOutcome> attemptRosterSelfBind({
    required AuthUserSession session,
    required String displayName,
    required String studentNumber,
    String? activationCode,
  }) =>
      throw UnimplementedError();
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
  }) =>
      throw UnimplementedError();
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
      'r1';
}

class _QaNotificationsModel implements NotificationsModel {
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

class _QaAnnouncementsModel implements AnnouncementsModel {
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

class _QaProfileModel implements ProfileModel {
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

class _QaTasksModel implements TasksModel {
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

class _QaRegulationsModel implements RegulationsModel {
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

class _QaScheduleModel implements ScheduleModel {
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

class _QaGovernanceModel implements GovernanceModel {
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

class _QaCloudStorageModel implements CloudStorageModel {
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

Uint8List _buildMinimalXlsxWithFractionalTime() {
  final archive = Archive();
  void addXml(String name, String xml) {
    final bytes = utf8.encode(xml);
    archive.addFile(ArchiveFile(name, bytes.length, bytes));
  }

  addXml(
    'xl/sharedStrings.xml',
    '<?xml version="1.0" encoding="UTF-8"?>'
        '<sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<si><t>رمز المقرر</t></si><si><t>وقت البداية</t></si><si><t>وقت النهاية</t></si>'
        '<si><t>CS101</t></si>'
        '</sst>',
  );
  addXml(
    'xl/worksheets/sheet1.xml',
    '<?xml version="1.0" encoding="UTF-8"?>'
        '<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
        '<sheetData>'
        '<row r="1">'
        '<c r="A1" t="s"><v>0</v></c>'
        '<c r="B1" t="s"><v>1</v></c>'
        '<c r="C1" t="s"><v>2</v></c>'
        '</row>'
        '<row r="2">'
        '<c r="A2" t="s"><v>3</v></c>'
        '<c r="B2"><v>0.3541666667</v></c>'
        '<c r="C2"><v>0.4166666667</v></c>'
        '</row>'
        '</sheetData></worksheet>',
  );
  return Uint8List.fromList(ZipEncoder().encode(archive));
}

void main() {
  group('Firestore rules contract parity', () {
    test('RosterAndImportDtos.rosterToMap matches exact 14 firestore.rules keys', () {
      const entry = StudentRosterEntry(
        studentNumber: '20260001',
        fullName: 'طالب',
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: 'major_ai',
        groupId: 'grp_cs_a',
        academicYear: AcademicYear.year2,
      );
      final map = RosterAndImportDtos.rosterToMap(entry, 'batch_1');
      expect(
        map.keys.toSet(),
        equals({
          'studentNumber',
          'fullName',
          'collegeId',
          'departmentId',
          'majorId',
          'groupId',
          'academicYear',
          'universityEmail',
          'activationCodeSha256',
          'boundUid',
          'verificationMethod',
          'importBatchId',
          'active',
          'updatedAt',
        }),
      );
    });

    test('SpreadsheetParser converts Excel fractional day values to HH:mm', () {
      final parsed = SpreadsheetParser.parse(
        'times.xlsx',
        _buildMinimalXlsxWithFractionalTime(),
      );
      expect(parsed.formatLabel, 'XLSX');
      expect(parsed.rows.single.cells, ['CS101', '08:30', '10:00']);
    });

    test('Read-only and expired-delegation deans cannot assign roles', () {
      const readOnlyDean = UserProfile(
        uid: 'dean_ro',
        displayName: 'عميد قراءة',
        studentNumber: '',
        role: UserRole.dean,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        assignedDepartmentIds: ['dept_cs'],
      );
      final expiredDean = readOnlyDean.copyWith(
        uid: 'dean_exp',
        canManageDepartmentHeads: true,
        delegationExpiresAtMillis:
            DateTime.now().subtract(const Duration(hours: 1)).millisecondsSinceEpoch,
      );
      const target = UserProfile(
        uid: 'u1',
        displayName: 'طالب',
        studentNumber: '20260001',
        role: UserRole.student,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: 'major_ai',
        academicYear: AcademicYear.year1,
      );
      expect(
        () => GovernancePolicy.validateRoleAssignment(
          actor: readOnlyDean,
          targetUser: target,
          newRole: UserRole.departmentHead,
          newStatus: VerificationStatus.approved,
          assignedDepartmentIds: const ['dept_cs'],
        ),
        throwsStateError,
      );
      expect(
        () => GovernancePolicy.validateRoleAssignment(
          actor: expiredDean,
          targetUser: target,
          newRole: UserRole.departmentHead,
          newStatus: VerificationStatus.approved,
          assignedDepartmentIds: const ['dept_cs'],
        ),
        throwsStateError,
      );
    });
  });

  group('Portal parity widget checks', () {
    testWidgets('OfflineAvailableBadge displays localized Arabic label & semantics', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: OfflineAvailableBadge()),
          ),
        ),
      );
      expect(find.text('متاح دون إنترنت'), findsOneWidget);
      final semantics = tester.getSemantics(find.byType(OfflineAvailableBadge));
      expect(
        semantics.label,
        contains(OfflineAvailableBadge.semanticDescription),
      );
    });

    testWidgets('Tablet width uses NavigationRail and visits all 7 staff tabs cleanly', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      const session = AuthUserSession(
        uid: 'admin_1',
        displayName: 'مشرف النظام',
        email: 'admin@univ.edu',
      );
      const admin = UserProfile(
        uid: 'admin_1',
        displayName: 'مشرف النظام',
        studentNumber: '',
        role: UserRole.systemAdmin,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        assignedDepartmentIds: ['dept_cs'],
      );
      final container = AppContainer(
        bootstrap: const FirebaseBootstrapResult(
          isInitialized: false,
          databaseId: FirebaseConstants.firestoreDatabaseId,
        ),
        authModelOverride: _QaAuthModel(session),
        userProfileModelOverride: _QaUserProfileModel(admin),
        catalogModelOverride: _QaCatalogModel(),
        rosterModelOverride: _QaRosterModel(),
        notificationsModelOverride: _QaNotificationsModel(),
        announcementsModelOverride: _QaAnnouncementsModel(),
        profileModelOverride: _QaProfileModel(),
        tasksModelOverride: _QaTasksModel(),
        regulationsModelOverride: _QaRegulationsModel(),
        scheduleModelOverride: _QaScheduleModel(),
        governanceModelOverride: _QaGovernanceModel(),
        cloudStorageModelOverride: _QaCloudStorageModel(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: MainPortalHost(
              session: session,
              initialProfile: admin,
              appContainer: container,
              isOnlineStream: Stream.value(true),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);

      final railLabels = [
        'الجدول',
        'المهام',
        'اللوائح',
        'التنبيهات',
        'الإدارة',
        'حسابي',
        'الإعلانات',
      ];
      for (final label in railLabels) {
        await tester.tap(find.descendant(
          of: find.byType(NavigationRail),
          matching: find.text(label),
        ));
        await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  });
}
