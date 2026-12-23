import 'package:flutter/material.dart';
import 'package:flutter_academic_platform/core/catalog/catalog_model.dart';
import 'package:flutter_academic_platform/core/model/academic_catalog_models.dart';
import 'package:flutter_academic_platform/core/model/academic_enums.dart';
import 'package:flutter_academic_platform/core/model/batch_commit_models.dart';
import 'package:flutter_academic_platform/core/model/notification_and_audit_models.dart';
import 'package:flutter_academic_platform/core/model/roster_and_import_models.dart';
import 'package:flutter_academic_platform/core/model/user_profile.dart';
import 'package:flutter_academic_platform/core/mvc/ui_state.dart';
import 'package:flutter_academic_platform/core/spreadsheet/import_security_hasher.dart';
import 'package:flutter_academic_platform/core/spreadsheet/spreadsheet_parser.dart';
import 'package:flutter_academic_platform/core/ui/theme/app_theme.dart';
import 'package:flutter_academic_platform/features/governance/controller/governance_controller.dart';
import 'package:flutter_academic_platform/features/governance/model/governance_model.dart';
import 'package:flutter_academic_platform/features/governance/model/student_roster_import_analyzer.dart';
import 'package:flutter_academic_platform/features/governance/view/admin_management_screen.dart';
import 'package:flutter_academic_platform/features/governance/view/dean_dashboard_screen.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeGovernanceModel implements GovernanceModel {
  _FakeGovernanceModel({this.users = const []});

  final List<UserProfile> users;
  final List<StudentRosterEntry> roster = const [];
  final List<AffiliationChangeRequest> requests = const [];
  final List<ImportBatchRecord> batches = const [];
  final List<AuditLogEntry> audits = const [];

  @override
  Stream<List<UserProfile>> observeAllUsers() => Stream.value(users);
  @override
  Stream<List<UserProfile>> observeDepartmentUsers(String departmentId) =>
      Stream.value(users.where((u) => u.departmentId == departmentId).toList());
  @override
  Stream<List<StudentRosterEntry>> observeAllRoster() => Stream.value(roster);
  @override
  Stream<List<StudentRosterEntry>> observeDepartmentRoster(
    String departmentId,
  ) =>
      Stream.value(
        roster.where((r) => r.departmentId == departmentId).toList(),
      );
  @override
  Stream<List<AffiliationChangeRequest>> observeAffiliationChangeRequests(
    String? departmentId,
  ) =>
      Stream.value(requests);
  @override
  Stream<List<ImportBatchRecord>> observeImportBatches(String? departmentId) =>
      Stream.value(batches);
  @override
  Stream<List<AuditLogEntry>> observeAuditLogs(String? departmentId) =>
      Stream.value(audits);

  @override
  Future<void> reviewStudentWithPolicy({
    required UserProfile actor,
    required UserProfile student,
    required VerificationStatus newStatus,
    String reason = '',
  }) async {}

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
  @override
  Future<void> reviewAffiliationChangeRequest({
    required UserProfile actor,
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewNote,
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
          createdCount: 1,
          updatedCount: 0,
          skippedCount: 0,
          failedCount: 0,
        ),
        issuedActivationCodes: {'2024001': 'ABC123'},
      );
}

Widget _wrapRtl(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );

void main() {
  const admin = UserProfile(
    uid: 'a1',
    displayName: 'مشرف النظام',
    studentNumber: '',
    role: UserRole.systemAdmin,
    verificationStatus: VerificationStatus.approved,
    collegeId: 'col_eng',
    departmentId: 'dept_cs',
    majorId: '',
    academicYear: AcademicYear.all,
  );

  const dean = UserProfile(
    uid: 'd1',
    displayName: 'العميد',
    studentNumber: '',
    role: UserRole.dean,
    verificationStatus: VerificationStatus.approved,
    collegeId: 'col_eng',
    departmentId: 'dept_cs',
    majorId: '',
    academicYear: AcademicYear.all,
    assignedDepartmentIds: ['dept_cs', 'dept_is'],
    canManageDepartmentHeads: true,
    canApproveStudents: true,
    canManageContentAndSchedules: true,
  );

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

  const pendingStudent = UserProfile(
    uid: 's1',
    displayName: 'أحمد صالح',
    studentNumber: '2024001',
    role: UserRole.student,
    verificationStatus: VerificationStatus.pending,
    collegeId: 'col_eng',
    departmentId: 'dept_cs',
    majorId: 'major_se',
    groupId: 'grp_cs_a',
    academicYear: AcademicYear.year2,
  );

  const approvedStudent = UserProfile(
    uid: 's2',
    displayName: 'سارة علي',
    studentNumber: '2024002',
    role: UserRole.student,
    verificationStatus: VerificationStatus.approved,
    collegeId: 'col_eng',
    departmentId: 'dept_cs',
    majorId: 'major_ai',
    groupId: 'grp_cs_b',
    academicYear: AcademicYear.year1,
  );

  final headers = [
    'الرقم الجامعي',
    'اسم الطالب',
    'القسم',
    'التخصص',
    'المجموعة',
    'السنة الدراسية',
    'البريد الجامعي',
    'رمز التفعيل',
  ];

  group('StudentRosterImportAnalyzer', () {
    test('reports missing required columns', () {
      const sheet = ParsedSpreadsheet(
        fileName: 'bad.csv',
        formatLabel: 'CSV',
        sheetName: 'CSV',
        headers: ['الرقم الجامعي', 'اسم الطالب'],
        rows: [],
      );
      final analysis = StudentRosterImportAnalyzer.analyze(
        spreadsheet: sheet,
        actor: head,
        authorizedDepartmentId: 'dept_cs',
        departments: DefaultAcademicCatalog.departments,
        majors: DefaultAcademicCatalog.majors,
        groups: DefaultAcademicCatalog.studyGroups,
        existingRoster: const [],
      );
      expect(analysis.missingRequiredColumns, contains('المجموعة'));
      expect(analysis.missingRequiredColumns, contains('السنة الدراسية'));
    });

    test('classifies NEW, DUPLICATE, CONFLICT_BOUND, UPDATE_PROPOSED, and ERROR', () {
      final existing = [
        const StudentRosterEntry(
          studentNumber: '2024002',
          fullName: 'سارة علي',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_ai',
          groupId: 'grp_cs_a',
          academicYear: AcademicYear.year1,
          boundUid: 'uid_bound',
          activationCodeSha256: 'hash_existing',
        ),
        const StudentRosterEntry(
          studentNumber: '2024003',
          fullName: 'خالد حسن',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: 'major_se',
          groupId: 'grp_cs_a',
          academicYear: AcademicYear.year2,
          activationCodeSha256: 'hash_3',
        ),
      ];

      final sheet = ParsedSpreadsheet(
        fileName: 'roster.xlsx',
        formatLabel: 'XLSX',
        sheetName: 'Sheet1',
        headers: headers,
        rows: const [
          // Row 2: NEW with Arabic-Indic digits + explicit code
          SpreadsheetRow(
            rowNumber: 2,
            cells: [
              '٢٠٢٤٠١٠', 'عمر محمد', 'قسم علوم الحاسوب', 'هندسة البرمجيات',
              'A', 'الأولى', 'omar@univ.edu', 'CODE99',
            ],
          ),
          // Row 3: DUPLICATE_IN_FILE of Row 2
          SpreadsheetRow(
            rowNumber: 3,
            cells: [
              '2024010', 'عمر محمد', 'قسم علوم الحاسوب', 'هندسة البرمجيات',
              'A', 'الأولى', 'omar@univ.edu', 'CODE99',
            ],
          ),
          // Row 4: CONFLICT_BOUND (group changed on already-bound student)
          SpreadsheetRow(
            rowNumber: 4,
            cells: [
              '2024002', 'سارة علي', 'قسم علوم الحاسوب', 'الذكاء الاصطناعي وعلوم البيانات',
              'B', 'الأولى', '', '',
            ],
          ),
          // Row 5: UPDATE_PROPOSED (unbound student moved to year 3)
          SpreadsheetRow(
            rowNumber: 5,
            cells: [
              '2024003', 'خالد حسن', 'قسم علوم الحاسوب', 'هندسة البرمجيات',
              'A', 'الثالثة', '', '',
            ],
          ),
          // Row 6: ERROR (unauthorized dept + ALL year)
          SpreadsheetRow(
            rowNumber: 6,
            cells: [
              '2024099', 'نورة', 'قسم نظم المعلومات', 'نظم المعلومات الإدارية',
              'A', 'الكل', 'bad-email', '',
            ],
          ),
        ],
      );

      final analysis = StudentRosterImportAnalyzer.analyze(
        spreadsheet: sheet,
        actor: head,
        authorizedDepartmentId: 'dept_cs',
        departments: DefaultAcademicCatalog.departments,
        majors: DefaultAcademicCatalog.majors,
        groups: DefaultAcademicCatalog.studyGroups,
        existingRoster: existing,
      );

      expect(analysis.newCount, 1);
      final newEntry = analysis.rows[0].resolvedEntry!;
      expect(newEntry.studentNumber, '2024010');
      expect(
        newEntry.activationCodeSha256,
        ImportSecurityHasher.buildActivationTicketKey('2024010', 'CODE99'),
      );
      expect(analysis.duplicateInFileCount, 1);
      expect(analysis.conflictBoundCount, 1);
      expect(analysis.updateProposedCount, 1);
      expect(analysis.errorCount, 1);
      expect(analysis.validApplicableCount, 2);
    });
  });

  group('GovernancePolicy', () {
    test('validates student review reasons and department scope', () {
      expect(
        () => GovernancePolicy.validateStudentReview(
          actor: head,
          student: pendingStudent,
          newStatus: VerificationStatus.rejected,
          reason: 'قص',
        ),
        throwsArgumentError,
      );

      expect(
        GovernancePolicy.validateStudentReview(
          actor: head,
          student: pendingStudent,
          newStatus: VerificationStatus.approved,
          reason: 'should be cleared',
        ),
        isEmpty,
      );

      final otherDeptStudent =
          pendingStudent.copyWith(departmentId: 'dept_is');
      expect(
        () => GovernancePolicy.validateStudentReview(
          actor: head,
          student: otherDeptStudent,
          newStatus: VerificationStatus.approved,
          reason: '',
        ),
        throwsStateError,
      );
    });

    test('enforces role assignment privilege boundaries', () {
      expect(
        () => GovernancePolicy.validateRoleAssignment(
          actor: admin,
          targetUser: approvedStudent,
          newRole: UserRole.systemAdmin,
          newStatus: VerificationStatus.approved,
          assignedDepartmentIds: const ['dept_cs'],
        ),
        throwsStateError,
      );

      expect(
        () => GovernancePolicy.validateRoleAssignment(
          actor: head,
          targetUser: approvedStudent,
          newRole: UserRole.departmentHead,
          newStatus: VerificationStatus.approved,
          assignedDepartmentIds: const ['dept_cs'],
        ),
        throwsStateError,
      );

      expect(
        () => GovernancePolicy.validateRoleAssignment(
          actor: head,
          targetUser: approvedStudent,
          newRole: UserRole.facultyMember,
          newStatus: VerificationStatus.approved,
          assignedDepartmentIds: const ['dept_cs'],
        ),
        throwsArgumentError,
      );

      final facultyPlan = GovernancePolicy.validateRoleAssignment(
        actor: head,
        targetUser: approvedStudent,
        newRole: UserRole.facultyMember,
        newStatus: VerificationStatus.approved,
        assignedDepartmentIds: const ['dept_cs'],
        assignedCourseCodes: const ['cs101', 'cs201'],
      );
      expect(facultyPlan.effectiveCourses, ['CS101', 'CS201']);
      expect(facultyPlan.isRevocation, isFalse);

      final deanPlan = GovernancePolicy.validateRoleAssignment(
        actor: admin,
        targetUser: head,
        newRole: UserRole.dean,
        newStatus: VerificationStatus.approved,
        assignedDepartmentIds: const ['dept_cs'],
        canManageDepartmentHeads: true,
        delegationExpiresAtMillis:
            DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch,
      );
      expect(deanPlan.effectiveCanManageHeads, isTrue);
      expect(deanPlan.effectiveExpiryMillis, greaterThan(0));
    });

    test('blocks cross-department affiliation approval for non-admin', () {
      const req = AffiliationChangeRequest(
        id: 'r1',
        uid: 's1',
        studentName: 'أحمد',
        currentStudentNumber: '2024001',
        currentDepartmentId: 'dept_cs',
        requestedStudentNumber: '2024001',
        requestedCollegeId: 'col_eng',
        requestedDepartmentId: 'dept_is',
        requestedMajorId: 'major_bis',
        requestedGroupId: 'grp_is_a',
        requestedAcademicYear: AcademicYear.year2,
        reason: 'تحويل قسم',
      );
      expect(
        () => GovernancePolicy.validateAffiliationReview(
          actor: head,
          request: req,
          decision: AffiliationRequestStatus.approved,
        ),
        throwsStateError,
      );
    });
  });

  group('Governance screens', () {
    testWidgets('AdminManagementScreen shows pending actions and role-gates Dean dashboard', (
      tester,
    ) async {
      final controller = GovernanceController(
        initialProfile: head,
        initialDeptId: 'dept_cs',
        governanceModel: _FakeGovernanceModel(
          users: const [pendingStudent, approvedStudent],
        ),
        onFeedback: (_) {},
      );

      await tester.pumpWidget(
        _wrapRtl(
          ListenableBuilder(
            listenable: controller,
            builder: (_, _) => AdminManagementScreen(
              profile: head,
              controller: controller,
              colleges: DefaultAcademicCatalog.colleges,
              departments: DefaultAcademicCatalog.departments,
              majors: DefaultAcademicCatalog.majors,
              studyGroups: DefaultAcademicCatalog.studyGroups,
              onSelectDepartment: (_) {},
              onOpenDeanDashboard: () {},
              onFeedback: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('أحمد صالح'), findsOneWidget);
      expect(find.text('اعتماد'), findsOneWidget);
      expect(find.text('لوحة العميد'), findsNothing);
      controller.dispose();
    });

    testWidgets('DeanDashboardScreen renders KPI counts and staff list', (
      tester,
    ) async {
      await tester.pumpWidget(
        _wrapRtl(
          DeanDashboardScreen(
            profile: dean,
            departments: DefaultAcademicCatalog.departments,
            selectedDeptId: 'dept_cs',
            usersState: const UiSuccess([pendingStudent, approvedStudent, head]),
            rosterState: const UiSuccess([
              StudentRosterEntry(
                studentNumber: '2024001',
                fullName: 'أحمد صالح',
                collegeId: 'col_eng',
                departmentId: 'dept_cs',
                majorId: 'major_se',
                groupId: 'grp_cs_a',
                academicYear: AcademicYear.year2,
              ),
            ]),
            schedulesState: const UiSuccess([]),
            postsState: const UiSuccess([]),
            importBatchesState: const UiSuccess([]),
            affiliationRequestsState: const UiSuccess([]),
            onSelectDepartment: (_) {},
            onManageRole: (_) {},
            onExportCsv: () {},
            onBack: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('لوحة العميد والإشراف'), findsOneWidget);
      expect(find.text('طلاب معتمدون'), findsOneWidget);
      expect(find.text('قيد المراجعة'), findsOneWidget);
      expect(find.text('د. سالم'), findsOneWidget);
    });
  });
}
