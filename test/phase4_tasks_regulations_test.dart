import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_academic_platform/core/catalog/catalog_model.dart';
import 'package:flutter_academic_platform/core/model/academic_enums.dart';
import 'package:flutter_academic_platform/core/model/academic_post.dart';
import 'package:flutter_academic_platform/core/model/batch_commit_models.dart';
import 'package:flutter_academic_platform/core/model/user_profile.dart';
import 'package:flutter_academic_platform/core/mvc/ui_state.dart';
import 'package:flutter_academic_platform/core/storage/cloud_storage_model.dart';
import 'package:flutter_academic_platform/core/ui/theme/app_theme.dart';
import 'package:flutter_academic_platform/features/regulations/model/regulation_document.dart';
import 'package:flutter_academic_platform/features/regulations/view/regulations_screen.dart';
import 'package:flutter_academic_platform/features/tasks/model/academic_task.dart';
import 'package:flutter_academic_platform/features/tasks/view/tasks_screen.dart';
import 'package:flutter_test/flutter_test.dart';

class _NoopStorage implements CloudStorageModel {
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

Widget _wrapRtl(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );

void main() {
  group('TaskAttachmentPolicy & AcademicTask', () {
    test('enforces max count, size, and MIME allowlist', () {
      const ok = PostAttachment(
        fileName: 'lab1.pdf',
        mimeType: 'application/pdf',
        sizeBytes: 1024,
        urlOrReference: 'https://example.com/lab1.pdf',
      );
      expect(
        () => TaskAttachmentPolicy.validateAttachments([ok]),
        returnsNormally,
      );
      expect(
        () => TaskAttachmentPolicy.validateAttachments(List.filled(6, ok)),
        throwsArgumentError,
      );
      expect(
        () => TaskAttachmentPolicy.validateAttachments([
          const PostAttachment(
            fileName: 'big.pdf',
            mimeType: 'application/pdf',
            sizeBytes: TaskAttachmentPolicy.maxAttachmentSizeBytes + 1,
            urlOrReference: 'x',
          ),
        ]),
        throwsArgumentError,
      );
      expect(
        () => TaskAttachmentPolicy.validateAttachments([
          const PostAttachment(
            fileName: 'script.exe',
            mimeType: 'application/x-msdownload',
            sizeBytes: 100,
            urlOrReference: 'x',
          ),
        ]),
        throwsArgumentError,
      );
    });

    test('computes overdue and urgent status accurately', () {
      const now = 100000000;
      const overdueTask = AcademicTask(
        id: 't1',
        title: 't',
        description: 'desc',
        courseCode: 'CS101',
        courseName: 'CS',
        taskType: AcademicTaskType.assignment,
        priority: TaskPriority.high,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        audienceKey: 'dept:dept_cs',
        dueAtMillis: now - 5000,
        points: 10,
        instructorName: 'Dr',
        submissionMethod: 'Portal',
        createdByUid: 'u1',
        createdByName: 'Dr',
      );
      expect(overdueTask.isOverdue(now), isTrue);
      expect(overdueTask.isUrgent(now), isFalse);
    });
  });

  group('TasksScreen', () {
    testWidgets('filters completed tasks and triggers completion callback', (
      tester,
    ) async {
      AcademicTask? toggled;
      const student = UserProfile(
        uid: 's1',
        displayName: 'طالب',
        studentNumber: '2024001',
        role: UserRole.student,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.year1,
      );
      final now = DateTime.now().millisecondsSinceEpoch;
      final tasks = [
        AcademicTask(
          id: 't1',
          title: 'واجب هياكل البيانات',
          description: 'تنفيذ قائمة مترابطة',
          courseCode: 'CS201',
          courseName: 'هياكل البيانات',
          taskType: AcademicTaskType.assignment,
          priority: TaskPriority.high,
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.all,
          audienceKey: 'dept:dept_cs',
          dueAtMillis: now + 72 * 3600 * 1000,
          points: 15,
          instructorName: 'د. سالم',
          submissionMethod: 'منصة القسم',
          createdByUid: 'h1',
          createdByName: 'د. سالم',
        ),
        AcademicTask(
          id: 't2',
          title: 'تقرير معمل الشبكات',
          description: 'ملخص التجربة الأولى',
          courseCode: 'NE101',
          courseName: 'شبكات',
          taskType: AcademicTaskType.lab,
          priority: TaskPriority.low,
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          majorId: '',
          academicYear: AcademicYear.all,
          audienceKey: 'dept:dept_cs',
          dueAtMillis: now + 96 * 3600 * 1000,
          points: 5,
          instructorName: 'د. سالم',
          submissionMethod: 'منصة القسم',
          createdByUid: 'h1',
          createdByName: 'د. سالم',
          completed: true,
        ),
      ];

      await tester.pumpWidget(
        _wrapRtl(
          TasksScreen(
            profile: student,
            tasksState: UiSuccess(tasks),
            departments: DefaultAcademicCatalog.departments,
            majors: DefaultAcademicCatalog.majors,
            studyGroups: DefaultAcademicCatalog.studyGroups,
            remindersEnabled: true,
            isBusy: false,
            onToggleCompleted: (task, _) => toggled = task,
            onToggleReminders: (_) {},
            onSaveTask: ({
              existingId,
              required title,
              required description,
              required courseCode,
              required courseName,
              required taskType,
              required priority,
              required collegeId,
              required departmentId,
              required majorId,
              groupId = '',
              required academicYear,
              required dueAtMillis,
              required points,
              required instructorName,
              required submissionMethod,
              attachments = const [],
              notifyAudience = true,
              required onSaved,
            }) async {},
            onDeleteTask: (_) {},
            onFeedback: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('واجب هياكل البيانات'), findsOneWidget);
      expect(find.text('تقرير معمل الشبكات'), findsOneWidget);

      await tester.tap(find.byKey(const Key('task_check_t1')));
      expect(toggled?.id, 't1');

      await tester.tap(find.text('المكتملة'));
      await tester.pumpAndSettle();
      expect(find.text('واجب هياكل البيانات'), findsNothing);
      expect(find.text('تقرير معمل الشبكات'), findsOneWidget);
    });
  });

  group('RegulationsScreen', () {
    testWidgets('filters regulations by scope', (tester) async {
      const student = UserProfile(
        uid: 's1',
        displayName: 'طالب',
        studentNumber: '2024001',
        role: UserRole.student,
        verificationStatus: VerificationStatus.approved,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.year1,
      );
      const regs = [
        RegulationDocument(
          id: 'r1',
          title: 'اللائحة العامة للاختبارات',
          description: 'ضوابط الحضور والاختبارات.',
          documentCode: 'REG-U-01',
          scope: RegulationScope.university,
          collegeId: '',
          departmentId: '',
          academicLevel: AcademicYear.all,
          versionLabel: 'v2.0',
          fileName: 'uni_exams.pdf',
          fileSizeBytes: 204800,
          pdfUrl: '',
          articleHighlights: 'المادة 1: الحضور قبل الموعد.',
          createdByUid: 'admin',
        ),
        RegulationDocument(
          id: 'r2',
          title: 'دليل مشاريع التخرج للقسم',
          description: 'شروط إعداد ومناقشة المشروع.',
          documentCode: 'REG-CS-02',
          scope: RegulationScope.department,
          collegeId: 'col_eng',
          departmentId: 'dept_cs',
          academicLevel: AcademicYear.year4,
          versionLabel: 'v1.0',
          fileName: 'cs_projects.pdf',
          fileSizeBytes: 102400,
          pdfUrl: '',
          articleHighlights: 'المادة 1: فريق من طالبين.',
          createdByUid: 'head',
        ),
      ];

      await tester.pumpWidget(
        _wrapRtl(
          RegulationsScreen(
            profile: student,
            regulationsState: const UiSuccess(regs),
            departments: DefaultAcademicCatalog.departments,
            cloudStorageModel: _NoopStorage(),
            onDeleteRegulation: (_) {},
            onRecordOpened: (_, _) {},
            onFeedback: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('اللائحة العامة للاختبارات'), findsOneWidget);
      expect(find.text('دليل مشاريع التخرج للقسم'), findsOneWidget);

      await tester.tap(find.widgetWithText(FilterChip, 'لائحة قسم'));
      await tester.pumpAndSettle();
      expect(find.text('اللائحة العامة للاختبارات'), findsNothing);
      expect(find.text('دليل مشاريع التخرج للقسم'), findsOneWidget);
    });
  });
}
