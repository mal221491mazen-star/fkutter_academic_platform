import 'package:flutter/material.dart';
import 'package:flutter_academic_platform/core/catalog/catalog_model.dart';
import 'package:flutter_academic_platform/core/model/academic_enums.dart';
import 'package:flutter_academic_platform/core/model/academic_post.dart';
import 'package:flutter_academic_platform/core/model/notification_and_audit_models.dart';
import 'package:flutter_academic_platform/core/model/user_profile.dart';
import 'package:flutter_academic_platform/core/mvc/ui_state.dart';
import 'package:flutter_academic_platform/core/ui/theme/app_theme.dart';
import 'package:flutter_academic_platform/features/announcements/view/announcement_feed_screen.dart';
import 'package:flutter_academic_platform/features/notifications/view/notifications_screen.dart';
import 'package:flutter_academic_platform/features/profile/view/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Widget _wrapRtl(Widget child) => MaterialApp(
      theme: AppTheme.light,
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    );

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ar');
  });

  const student = UserProfile(
    uid: 's1',
    displayName: 'أحمد صالح',
    studentNumber: '2024001',
    role: UserRole.student,
    verificationStatus: VerificationStatus.approved,
    collegeId: 'col_eng',
    departmentId: 'dept_cs',
    majorId: 'major_ai',
    groupId: 'grp_cs_a',
    academicYear: AcademicYear.year2,
    rosterBound: true,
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

  testWidgets('AnnouncementFeedScreen filters by type and shows compose FAB for staff', (
    tester,
  ) async {
    final posts = [
      const AcademicPost(
        id: 'p1',
        title: 'موعد الاختبار النصفي',
        content: 'يُعقد الاختبار يوم الأحد القادم.',
        category: PostCategory.announcement,
        status: PostStatus.published,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        audienceKey: 'dept:dept_cs',
        pinned: true,
        announcementType: AnnouncementType.examNotice,
        createdByUid: 'h1',
        createdByName: 'د. سالم',
        updatedByUid: 'h1',
      ),
      const AcademicPost(
        id: 'p2',
        title: 'خبر عام للقسم',
        content: 'ورشة تعريفية للطلاب الجدد.',
        category: PostCategory.announcement,
        status: PostStatus.published,
        collegeId: 'col_eng',
        departmentId: 'dept_cs',
        majorId: '',
        academicYear: AcademicYear.all,
        audienceKey: 'dept:dept_cs',
        announcementType: AnnouncementType.generalNews,
        createdByUid: 'h1',
        createdByName: 'د. سالم',
        updatedByUid: 'h1',
      ),
    ];

    await tester.pumpWidget(
      _wrapRtl(
        AnnouncementFeedScreen(
          profile: head,
          announcementsState: UiSuccess(posts),
          departments: DefaultAcademicCatalog.departments,
          majors: DefaultAcademicCatalog.majors,
          searchQuery: '',
          selectedType: AnnouncementType.examNotice,
          onSearchChanged: (_) {},
          onTypeFilterChanged: (_) {},
          onPostTap: (_) {},
          onTogglePin: (_, _) {},
          canCompose: true,
          onComposeTap: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('موعد الاختبار النصفي'), findsOneWidget);
    expect(find.text('مثبت'), findsOneWidget);
    expect(find.text('خبر عام للقسم'), findsNothing);
    expect(find.byKey(const Key('compose_announcement_fab')), findsOneWidget);
  });

  testWidgets('NotificationsScreen toggles unread filter and marks all read', (
    tester,
  ) async {
    var markedAll = false;
    final items = [
      const TargetedNotification(
        id: 'n1',
        postId: 'p1',
        title: 'تنبيه جديد',
        body: 'تم نشر جدول جديد',
        category: PostCategory.schedule,
        departmentId: 'dept_cs',
        audienceKey: 'dept:dept_cs',
        createdByUid: 'h1',
        createdAtMillis: 0,
        isRead: false,
      ),
      const TargetedNotification(
        id: 'n2',
        postId: 'p2',
        title: 'تنبيه مقروء',
        body: 'محتوى قديم',
        category: PostCategory.announcement,
        departmentId: 'dept_cs',
        audienceKey: 'dept:dept_cs',
        createdByUid: 'h1',
        createdAtMillis: 0,
        isRead: true,
      ),
    ];

    await tester.pumpWidget(
      _wrapRtl(
        NotificationsScreen(
          notificationsState: UiSuccess(items),
          onNotificationTap: (_) {},
          onMarkAllRead: (_) => markedAll = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('تنبيه جديد'), findsOneWidget);
    expect(find.text('تنبيه مقروء'), findsOneWidget);

    await tester.tap(find.text('غير المقروءة (1)'));
    await tester.pumpAndSettle();
    expect(find.text('تنبيه جديد'), findsOneWidget);
    expect(find.text('تنبيه مقروء'), findsNothing);

    await tester.tap(find.byKey(const Key('mark_all_notifications_read')));
    await tester.pumpAndSettle();
    expect(markedAll, isTrue);
  });

  testWidgets('ProfileScreen shows locked student notice and affiliation button', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrapRtl(
        ProfileScreen(
          profile: student,
          email: 'ahmed@univ.edu',
          colleges: DefaultAcademicCatalog.colleges,
          departments: DefaultAcademicCatalog.departments,
          majors: DefaultAcademicCatalog.majors,
          studyGroups: DefaultAcademicCatalog.studyGroups,
          onToggleNotifications: (_) {},
          onSubmitAffiliationChangeRequest: ({
            required requestedStudentNumber,
            required requestedCollegeId,
            required requestedDepartmentId,
            required requestedMajorId,
            required requestedGroupId,
            required requestedAcademicYear,
            required reason,
            required onSubmitted,
          }) async {},
          onExportCsv: () {},
          onSignOut: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أحمد صالح'), findsOneWidget);
    expect(
      find.text(
        'سجل مربوط ومعتمد (للقراءة فقط) — التعديل يتم عبر طلب إداري معتمد.',
      ),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('open_affiliation_request_button')),
      findsOneWidget,
    );
  });
}
