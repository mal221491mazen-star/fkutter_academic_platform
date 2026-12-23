import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_academic_platform/core/catalog/catalog_model.dart';
import 'package:flutter_academic_platform/core/model/academic_enums.dart';
import 'package:flutter_academic_platform/core/model/batch_commit_models.dart';
import 'package:flutter_academic_platform/core/model/roster_and_import_models.dart';
import 'package:flutter_academic_platform/core/model/user_profile.dart';
import 'package:flutter_academic_platform/core/spreadsheet/spreadsheet_parser.dart';
import 'package:flutter_academic_platform/core/ui/theme/app_theme.dart';
import 'package:flutter_academic_platform/features/schedule/controller/schedule_controller.dart';
import 'package:flutter_academic_platform/features/schedule/model/course_schedule_entry.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_calendar_exporter.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_exception.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_import_analyzer.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_model.dart';
import 'package:flutter_academic_platform/features/schedule/model/schedule_pdf_exporter.dart';
import 'package:flutter_academic_platform/features/schedule/view/schedule_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/widgets.dart' as pw;

class _FakeScheduleModel implements ScheduleModel {
  _FakeScheduleModel({
    this.entries = const [],
    this.exceptions = const [],
  });

  final List<CourseScheduleEntry> entries;
  final List<ScheduleException> exceptions;

  @override
  Stream<List<CourseScheduleEntry>> observeAllSchedules() =>
      Stream.value(entries);

  @override
  Stream<List<CourseScheduleEntry>> observeDepartmentSchedule(
    String departmentId, {
    bool includeInactive = false,
  }) =>
      Stream.value(
        entries.where((e) => e.departmentId == departmentId).toList(),
      );

  @override
  Stream<List<CourseScheduleEntry>> observeStudentSchedule(
    UserProfile profile,
  ) =>
      Stream.value(entries);

  @override
  Stream<List<ScheduleException>> observeAllScheduleExceptions() =>
      Stream.value(exceptions);

  @override
  Stream<List<ScheduleException>> observeDepartmentScheduleExceptions(
    String departmentId, {
    bool includeClosed = true,
  }) =>
      Stream.value(
        exceptions.where((e) => e.departmentId == departmentId).toList(),
      );

  @override
  Stream<List<ScheduleException>> observeStudentScheduleExceptions(
    UserProfile profile,
  ) =>
      Stream.value(exceptions);

  @override
  Future<String> saveScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
    required bool isNew,
  }) async =>
      's_new';

  @override
  Future<void> deleteScheduleEntryWithPolicy({
    required UserProfile actor,
    required CourseScheduleEntry entry,
  }) async {}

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
      'ex_new';

  @override
  Future<void> updateScheduleExceptionStatusWithPolicy({
    required UserProfile actor,
    required ScheduleException exception,
    required ScheduleChangeStatus newStatus,
    bool notifyAudience = false,
  }) async {}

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
      SchedulePublishCommitResult(
        batchOutcome: BatchCommitOutcome(
          batchId: 'b_test',
          createdCount: preview.newCount,
          updatedCount: preview.updateCount,
          skippedCount: preview.unchangedCount,
          failedCount: 0,
        ),
        dispatchAttempted: sendNotification,
        dispatchSucceeded: sendNotification,
      );

  @override
  Future<void> updateDepartmentReasonPolicy({
    required UserProfile actor,
    required String departmentId,
    required bool requireReason,
  }) async {}

  @override
  Future<void> seedInitialScheduleIfEmpty({
    required String creatorUid,
    String? departmentId,
  }) async {}
}

Widget _wrapRtl(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );

void main() {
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

  const student = UserProfile(
    uid: 's1',
    displayName: 'أحمد صالح',
    studentNumber: '2024001',
    role: UserRole.student,
    verificationStatus: VerificationStatus.approved,
    collegeId: 'col_eng',
    departmentId: 'dept_cs',
    majorId: 'major_se',
    groupId: 'grp_cs_a',
    academicYear: AcademicYear.year2,
  );

  const faculty = UserProfile(
    uid: 'f1',
    displayName: 'د. خالد',
    studentNumber: '',
    role: UserRole.facultyMember,
    verificationStatus: VerificationStatus.approved,
    collegeId: 'col_eng',
    departmentId: 'dept_cs',
    majorId: '',
    academicYear: AcademicYear.all,
    assignedDepartmentIds: ['dept_cs'],
    assignedCourseCodes: ['CS101'],
  );

  final sampleHeaders = [
    'رمز المقرر',
    'اسم المقرر',
    'القسم',
    'التخصص',
    'المجموعة',
    'السنة الدراسية',
    'اليوم',
    'وقت البداية',
    'وقت النهاية',
    'المدرس',
    'القاعة',
    'نوع الجلسة',
  ];

  group('ScheduleImportAnalyzer', () {
    test('reports missing required columns', () {
      const sheet = ParsedSpreadsheet(
        fileName: 'bad.csv',
        formatLabel: 'CSV',
        sheetName: 'CSV',
        headers: ['رمز المقرر', 'اسم المقرر'],
        rows: [],
      );
      final analysis = ScheduleImportAnalyzer.analyze(
        spreadsheet: sheet,
        actor: head,
        authorizedDepartmentId: 'dept_cs',
        departments: DefaultAcademicCatalog.departments,
        majors: DefaultAcademicCatalog.majors,
        groups: DefaultAcademicCatalog.studyGroups,
        existingSchedules: const [],
      );
      expect(analysis.missingRequiredColumns, isNotEmpty);
      expect(analysis.missingRequiredColumns, contains('اليوم'));
    });

    test('parses Arabic rows, detects room/instructor/group conflicts & invalid time', () {
      final existing = [
        const CourseScheduleEntry(
          id: 'ex1',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          groupId: 'grp_cs_a',
          academicYear: AcademicYear.year1,
          dayOfWeek: WeekdayArabic.saturday,
          startTime: '08:30',
          endTime: '10:00',
          courseCode: 'CS101',
          courseName: 'برمجة 1',
          instructorName: 'د. خالد',
          room: 'قاعة 101',
          sessionType: SessionType.lecture,
        ),
      ];

      final sheet = ParsedSpreadsheet(
        fileName: 'sched.xlsx',
        formatLabel: 'XLSX',
        sheetName: 'Sheet1',
        headers: sampleHeaders,
        rows: const [
          // Row 2: room + instructor + group conflict with existing CS101
          SpreadsheetRow(
            rowNumber: 2,
            cells: [
              'CS105', 'تفكير حاسوبي', 'قسم علوم الحاسوب', 'مشترك', 'A', 'الأولى',
              'السبت', '٠٩:٠٠', '١٠:٣٠', 'د. خالد', 'قاعة 101', 'محاضرة',
            ],
          ),
          // Row 3: valid new entry
          SpreadsheetRow(
            rowNumber: 3,
            cells: [
              'CS202', 'قواعد البيانات', 'قسم علوم الحاسوب', 'هندسة البرمجيات', 'A', 'الثانية',
              'الاثنين', '1:00 PM', '2:30 PM', 'د. منى', 'معمل 3', 'معمل',
            ],
          ),
          // Row 4: invalid end <= start
          SpreadsheetRow(
            rowNumber: 4,
            cells: [
              'CS301', 'شبكات', 'قسم علوم الحاسوب', 'مشترك', 'B', 'الثالثة',
              'الثلاثاء', '10:00', '09:00', 'د. عمر', 'قاعة 202', 'نظري',
            ],
          ),
          // Row 5: unauthorized department for CS dept head
          SpreadsheetRow(
            rowNumber: 5,
            cells: [
              'IS101', 'نظم', 'قسم نظم المعلومات', 'مشترك', 'A', 'الأولى',
              'الأربعاء', '08:00', '09:30', 'د. نورة', 'قاعة 110', 'محاضرة',
            ],
          ),
        ],
      );

      final analysis = ScheduleImportAnalyzer.analyze(
        spreadsheet: sheet,
        actor: head,
        authorizedDepartmentId: 'dept_cs',
        departments: DefaultAcademicCatalog.departments,
        majors: DefaultAcademicCatalog.majors,
        groups: DefaultAcademicCatalog.studyGroups,
        existingSchedules: existing,
      );

      expect(analysis.conflictCount, 1);
      final conflictRow = analysis.rows[0];
      expect(conflictRow.status, ScheduleImportRowStatus.conflict);
      expect(
        conflictRow.conflicts.map((c) => c.typeLabel).toSet(),
        containsAll(['تعارض قاعة', 'تعارض مدرس', 'تعارض مجموعة']),
      );

      expect(analysis.newCount, 1);
      expect(analysis.rows[1].resolvedEntry?.startTime, '13:00');
      expect(analysis.rows[1].resolvedEntry?.endTime, '14:30');
      expect(analysis.rows[1].resolvedEntry?.sessionType, SessionType.lab);

      expect(analysis.errorCount, 2);
      expect(analysis.rows[2].errors.first, contains('بعد وقت البداية'));
      expect(analysis.rows[3].errors.first, contains('غير مصرح'));
    });

    test('classifies existing match as UPDATE_PROPOSED when room changes', () {
      final existing = [
        const CourseScheduleEntry(
          id: 'ex1',
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          groupId: 'grp_cs_a',
          academicYear: AcademicYear.year1,
          dayOfWeek: WeekdayArabic.saturday,
          startTime: '08:30',
          endTime: '10:00',
          courseCode: 'CS101',
          courseName: 'برمجة 1',
          instructorName: 'د. خالد',
          room: 'قاعة 101',
          sessionType: SessionType.lecture,
        ),
      ];

      final sheet = ParsedSpreadsheet(
        fileName: 'update.csv',
        formatLabel: 'CSV',
        sheetName: 'CSV',
        headers: sampleHeaders,
        rows: const [
          SpreadsheetRow(
            rowNumber: 2,
            cells: [
              'CS101', 'برمجة 1', 'قسم علوم الحاسوب', 'مشترك', 'A', 'الأولى',
              'السبت', '08:30', '10:00', 'د. خالد', 'قاعة 305', 'محاضرة',
            ],
          ),
        ],
      );

      final analysis = ScheduleImportAnalyzer.analyze(
        spreadsheet: sheet,
        actor: head,
        authorizedDepartmentId: 'dept_cs',
        departments: DefaultAcademicCatalog.departments,
        majors: DefaultAcademicCatalog.majors,
        groups: DefaultAcademicCatalog.studyGroups,
        existingSchedules: existing,
      );

      expect(analysis.updateCount, 1);
      expect(analysis.rows.first.matchedExistingId, 'ex1');
      expect(analysis.rows.first.diffSummary, contains('قاعة 305'));
    });
  });

  group('ScheduleExceptionPolicy', () {
    test('enforces course ownership for faculty and reason policy', () {
      expect(
        () => ScheduleExceptionPolicy.validateAndBuildEntry(
          actor: faculty,
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.year1,
          courseCode: 'CS999',
          courseName: 'مقرر آخر',
          instructorName: 'د. خالد',
          changeType: ScheduleChangeType.makeupLecture,
          eventDateMillis: 1735689600000,
          eventDateLabel: '2025-01-01',
          dayOfWeek: WeekdayArabic.wednesday,
          newStartTime: '10:00',
          newEndTime: '11:30',
          newRoom: 'قاعة 101',
        ),
        throwsStateError,
      );

      expect(
        () => ScheduleExceptionPolicy.validateAndBuildEntry(
          actor: faculty,
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.year1,
          courseCode: 'CS101',
          courseName: 'برمجة 1',
          instructorName: 'د. خالد',
          changeType: ScheduleChangeType.makeupLecture,
          eventDateMillis: 1735689600000,
          eventDateLabel: '2025-01-01',
          dayOfWeek: WeekdayArabic.wednesday,
          newStartTime: '10:00',
          newEndTime: '11:30',
          newRoom: 'قاعة 101',
          reason: 'قص',
          requireReasonByPolicy: true,
        ),
        throwsArgumentError,
      );

      final validOnline = ScheduleExceptionPolicy.validateAndBuildEntry(
        actor: faculty,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.year1,
        courseCode: 'CS101',
        courseName: 'برمجة 1',
        instructorName: 'د. خالد',
        changeType: ScheduleChangeType.makeupLecture,
        deliveryMode: ScheduleDeliveryMode.online,
        onlineMeetingUrl: 'https://meet.google.com/abc-defg-hij',
        eventDateMillis: 1735689600000,
        eventDateLabel: '2025-01-01',
        dayOfWeek: WeekdayArabic.wednesday,
        newStartTime: '10:00',
        newEndTime: '11:30',
        reason: 'تعويض عن محاضرة سابقة',
        requireReasonByPolicy: true,
      );
      expect(validOnline.newRoom, 'عن بُعد');
      expect(validOnline.audienceKey, 'dept:dept_cs|year:YEAR_1');
    });
  });

  group('ScheduleCalendarExporter', () {
    test('builds valid RFC 5545 ICS with weekly RRULE and online/cancelled exceptions', () {
      final ics = ScheduleCalendarExporter.buildCalendarIcs(
        calendarName: 'جدول علوم الحاسوب',
        referenceMillis: DateTime(2026, 1, 3, 8, 0).millisecondsSinceEpoch,
        entries: const [
          CourseScheduleEntry(
            id: 's1',
            collegeId: 'col_eng',
            departmentId: 'dept_cs',
            majorId: '',
            academicYear: AcademicYear.year1,
            dayOfWeek: WeekdayArabic.saturday,
            startTime: '08:30',
            endTime: '10:00',
            courseCode: 'CS101',
            courseName: 'برمجة 1, أساسية',
            instructorName: 'د. خالد',
            room: 'قاعة 101',
            sessionType: SessionType.lecture,
          ),
        ],
        exceptions: [
          ScheduleException(
            id: 'e1',
            collegeId: 'col_eng',
            departmentId: 'dept_cs',
            audienceKey: 'dept:dept_cs',
            courseCode: 'CS101',
            courseName: 'برمجة 1',
            changeType: ScheduleChangeType.makeupLecture,
            status: ScheduleChangeStatus.published,
            deliveryMode: ScheduleDeliveryMode.online,
            onlineMeetingUrl: 'https://meet.example.com/room',
            eventDateMillis: DateTime(2026, 1, 7).millisecondsSinceEpoch,
            eventDateLabel: '2026-01-07',
            dayOfWeek: WeekdayArabic.wednesday,
            newStartTime: '12:00',
            newEndTime: '13:30',
          ),
          ScheduleException(
            id: 'e2',
            collegeId: 'col_eng',
            departmentId: 'dept_cs',
            audienceKey: 'dept:dept_cs',
            courseCode: 'CS101',
            courseName: 'برمجة 1',
            changeType: ScheduleChangeType.cancellation,
            status: ScheduleChangeStatus.cancelled,
            eventDateMillis: DateTime(2026, 1, 10).millisecondsSinceEpoch,
            eventDateLabel: '2026-01-10',
            dayOfWeek: WeekdayArabic.saturday,
            originalTimeRange: '08:30 - 10:00',
          ),
        ],
      );

      expect(ics, contains('BEGIN:VCALENDAR'));
      expect(ics, contains('END:VCALENDAR'));
      expect(ics, contains('RRULE:FREQ=WEEKLY;COUNT=16;BYDAY=SA'));
      expect(ics, contains(r'برمجة 1\, أساسية'));
      expect(ics, contains('URL:https://meet.example.com/room'));
      expect(ics, contains('STATUS:CANCELLED'));
    });
  });

  group('SchedulePdfExporter', () {
    test('generates valid RTL PDF bytes using bundled cairo.ttf', () async {
      final fontFile = File('assets/fonts/cairo.ttf');
      final fontData = fontFile.readAsBytesSync().buffer.asByteData();
      final bytes = await SchedulePdfExporter.buildSchedulePdfBytes(
        title: 'الجدول الدراسي الأسبوعي',
        overrideFont: pw.Font.ttf(fontData),
        entries: const [
          CourseScheduleEntry(
            id: 's1',
            collegeId: 'col_eng',
            departmentId: 'dept_cs',
            majorId: '',
            academicYear: AcademicYear.year1,
            dayOfWeek: WeekdayArabic.saturday,
            startTime: '08:30',
            endTime: '10:00',
            courseCode: 'CS101',
            courseName: 'مقدمة في البرمجة',
            instructorName: 'د. خالد',
            room: 'قاعة 101',
            sessionType: SessionType.lecture,
          ),
        ],
        exceptions: const [],
      );
      expect(bytes.length, greaterThan(1000));
      expect(String.fromCharCodes(bytes.take(4)), '%PDF');
    });
  });

  group('ScheduleScreen widget', () {
    final entries = const [
      CourseScheduleEntry(
        id: 's1',
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.year2,
        dayOfWeek: WeekdayArabic.saturday,
        startTime: '08:30',
        endTime: '10:00',
        courseCode: 'CS201',
        courseName: 'هياكل البيانات',
        instructorName: 'د. طارق',
        room: 'قاعة 204',
        sessionType: SessionType.lecture,
      ),
      CourseScheduleEntry(
        id: 's2',
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.year2,
        dayOfWeek: WeekdayArabic.sunday,
        startTime: '10:15',
        endTime: '12:00',
        courseCode: 'CS201L',
        courseName: 'معمل هياكل البيانات',
        instructorName: 'م. ريم',
        room: 'معمل 2',
        sessionType: SessionType.lab,
      ),
    ];
    final exceptions = [
      ScheduleException(
        id: 'ex1',
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        audienceKey: 'dept:dept_cs',
        courseCode: 'CS201',
        courseName: 'هياكل البيانات',
        changeType: ScheduleChangeType.makeupLecture,
        status: ScheduleChangeStatus.published,
        eventDateMillis: DateTime(2026, 1, 14).millisecondsSinceEpoch,
        eventDateLabel: '2026-01-14',
        dayOfWeek: WeekdayArabic.wednesday,
        newStartTime: '12:00',
        newEndTime: '13:30',
        newRoom: 'قاعة 301',
      ),
    ];

    testWidgets('student sees day filtering & exception card without staff buttons', (
      tester,
    ) async {
      final controller = ScheduleController(
        initialProfile: student,
        initialDeptId: 'dept_cs',
        scheduleModel: _FakeScheduleModel(entries: entries, exceptions: exceptions),
        onFeedback: (_) {},
      )..selectDay(WeekdayArabic.saturday);

      await tester.pumpWidget(
        _wrapRtl(
          ListenableBuilder(
            listenable: controller,
            builder: (_, _) => ScheduleScreen(
              profile: student,
              controller: controller,
              departments: DefaultAcademicCatalog.departments,
              majors: DefaultAcademicCatalog.majors,
              studyGroups: DefaultAcademicCatalog.studyGroups,
              onFeedback: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('تصدير ICS'), findsOneWidget);
      expect(find.text('تصدير PDF'), findsOneWidget);
      expect(find.text('استيراد Excel/CSV'), findsNothing);
      expect(find.text('إضافة حصة'), findsNothing);
      expect(find.text('هياكل البيانات'), findsOneWidget);
      expect(find.text('معمل هياكل البيانات'), findsNothing);
      expect(find.text('محاضرة تعويضية'), findsOneWidget);

      await tester.tap(find.byKey(const Key('day_chip_SUNDAY')));
      await tester.pumpAndSettle();

      expect(find.text('معمل هياكل البيانات'), findsOneWidget);
      expect(find.text('معمل عملي'), findsOneWidget);
      controller.dispose();
    });

    testWidgets('department head sees import, add entry, and makeup buttons', (
      tester,
    ) async {
      final controller = ScheduleController(
        initialProfile: head,
        initialDeptId: 'dept_cs',
        scheduleModel: _FakeScheduleModel(entries: entries),
        onFeedback: (_) {},
      );

      await tester.pumpWidget(
        _wrapRtl(
          ListenableBuilder(
            listenable: controller,
            builder: (_, _) => ScheduleScreen(
              profile: head,
              controller: controller,
              departments: DefaultAcademicCatalog.departments,
              majors: DefaultAcademicCatalog.majors,
              studyGroups: DefaultAcademicCatalog.studyGroups,
              onFeedback: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('استيراد Excel/CSV'), findsOneWidget);
      expect(find.text('إضافة حصة'), findsOneWidget);
      expect(find.text('محاضرة تعويضية'), findsOneWidget);
      controller.dispose();
    });
  });
}
