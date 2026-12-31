import 'package:flutter/material.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/ui/arabic_date_time_formatter.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../../schedule/model/course_schedule_entry.dart';

/// College & department oversight dashboard for Deans and System Admins.
/// Ported from Kotlin `features/governance/view/DeanDashboardScreen.kt`.
class DeanDashboardScreen extends StatelessWidget {
  const DeanDashboardScreen({
    super.key,
    required this.profile,
    required this.departments,
    required this.selectedDeptId,
    required this.usersState,
    required this.rosterState,
    required this.schedulesState,
    required this.postsState,
    required this.importBatchesState,
    required this.affiliationRequestsState,
    required this.onSelectDepartment,
    required this.onManageRole,
    required this.onExportCsv,
    required this.onBack,
  });

  final UserProfile profile;
  final List<Department> departments;
  final String selectedDeptId;
  final UiState<List<UserProfile>> usersState;
  final UiState<List<StudentRosterEntry>> rosterState;
  final UiState<List<CourseScheduleEntry>> schedulesState;
  final UiState<List<AcademicPost>> postsState;
  final UiState<List<ImportBatchRecord>> importBatchesState;
  final UiState<List<AffiliationChangeRequest>> affiliationRequestsState;
  final ValueChanged<String> onSelectDepartment;
  final ValueChanged<UserProfile> onManageRole;
  final VoidCallback onExportCsv;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final visibleDepts = profile.isSystemAdmin
        ? departments
        : departments
            .where((d) => profile.assignedDepartmentIds.contains(d.id))
            .toList();

    Department? activeDept;
    for (final d in visibleDepts) {
      if (d.id == selectedDeptId) {
        activeDept = d;
        break;
      }
    }
    activeDept ??= visibleDepts.isNotEmpty ? visibleDepts.first : null;
    final activeDeptId = activeDept?.id ?? '';

    final allUsers = usersState is UiSuccess<List<UserProfile>>
        ? (usersState as UiSuccess<List<UserProfile>>).data
        : const <UserProfile>[];
    final deptUsers = activeDeptId.isEmpty
        ? allUsers
        : allUsers.where((u) => u.departmentId == activeDeptId).toList();
    final staff = allUsers
        .where(
          (u) =>
              (u.role == UserRole.departmentHead ||
                  u.role == UserRole.facultyMember ||
                  u.role == UserRole.dean) &&
              (activeDeptId.isEmpty ||
                  u.assignedDepartmentIds.contains(activeDeptId)),
        )
        .toList();
    final approvedStudents = deptUsers
        .where(
          (u) =>
              u.role == UserRole.student &&
              u.verificationStatus == VerificationStatus.approved,
        )
        .length;
    final pendingStudents = deptUsers
        .where(
          (u) =>
              u.role == UserRole.student &&
              u.verificationStatus == VerificationStatus.pending,
        )
        .length;

    final roster = rosterState is UiSuccess<List<StudentRosterEntry>>
        ? (rosterState as UiSuccess<List<StudentRosterEntry>>)
            .data
            .where((r) => activeDeptId.isEmpty || r.departmentId == activeDeptId)
            .toList()
        : const <StudentRosterEntry>[];

    final schedules = schedulesState is UiSuccess<List<CourseScheduleEntry>>
        ? (schedulesState as UiSuccess<List<CourseScheduleEntry>>)
            .data
            .where(
              (s) =>
                  s.active &&
                  (activeDeptId.isEmpty || s.departmentId == activeDeptId),
            )
            .length
        : 0;

    final publishedPosts = postsState is UiSuccess<List<AcademicPost>>
        ? (postsState as UiSuccess<List<AcademicPost>>)
            .data
            .where(
              (p) =>
                  p.status == PostStatus.published &&
                  (activeDeptId.isEmpty || p.departmentId == activeDeptId),
            )
            .length
        : 0;

    final batches = importBatchesState is UiSuccess<List<ImportBatchRecord>>
        ? (importBatchesState as UiSuccess<List<ImportBatchRecord>>)
            .data
            .where((b) => activeDeptId.isEmpty || b.departmentId == activeDeptId)
            .toList()
        : const <ImportBatchRecord>[];

    final pendingRequests =
        affiliationRequestsState is UiSuccess<List<AffiliationChangeRequest>>
            ? (affiliationRequestsState as UiSuccess<List<AffiliationChangeRequest>>)
                .data
                .where((r) => r.status == AffiliationRequestStatus.pending)
                .length
            : 0;

    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: onBack,
        ),
        title: const Text('لوحة العميد والإشراف'),
        actions: [
          IconButton(
            tooltip: 'تصدير تقرير CSV',
            onPressed: onExportCsv,
            icon: const Icon(Icons.download_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          if (visibleDepts.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: visibleDepts
                    .map(
                      (dept) => Padding(
                        padding: const EdgeInsetsDirectional.only(end: 8),
                        child: ChoiceChip(
                          selected: dept.id == activeDeptId,
                          label: Text(dept.nameAr),
                          onSelected: (_) => onSelectDepartment(dept.id),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 14),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                colors: [
                  theme.colorScheme.primary,
                  theme.colorScheme.primary.withValues(alpha: 0.84),
                ],
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        activeDept?.nameAr ?? 'إشراف الكلية والأقسام',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'ملخص الأداء الأكاديمي والكادر • ${staff.length} كادر • $pendingStudents طلب اعتماد',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$pendingRequests طلب',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _KpiTile(
                icon: Icons.school_rounded,
                label: 'طلاب معتمدون',
                value: '$approvedStudents',
                bg: AppColors.statusApprovedBg,
                fg: AppColors.statusApprovedFg,
              ),
              _KpiTile(
                icon: Icons.hourglass_top_rounded,
                label: 'قيد المراجعة',
                value: '$pendingStudents',
                bg: AppColors.statusPendingBg,
                fg: AppColors.statusPendingFg,
              ),
              _KpiTile(
                icon: Icons.badge_rounded,
                label: 'كشف القسم',
                value: '${roster.length}',
                bg: AppColors.lectureBg,
                fg: AppColors.lectureFg,
              ),
              _KpiTile(
                icon: Icons.calendar_month_rounded,
                label: 'حصص الجدول',
                value: '$schedules',
                bg: AppColors.labBg,
                fg: AppColors.labFg,
              ),
              _KpiTile(
                icon: Icons.campaign_rounded,
                label: 'إعلانات منشورة',
                value: '$publishedPosts',
                bg: AppColors.tutorialBg,
                fg: AppColors.tutorialFg,
              ),
              _KpiTile(
                icon: Icons.swap_horiz_rounded,
                label: 'طلبات انتساب',
                value: '$pendingRequests',
                bg: AppColors.statusNeutralBg,
                fg: AppColors.statusNeutralFg,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'الكادر الإداري والتدريسي (${staff.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (staff.isEmpty)
            const EmptyAcademicState(
              icon: Icons.shield_outlined,
              title: 'لا يوجد كادر مسند حاليًا',
              subtitle: 'يمكن لمشرف النظام أو العميد المفوض إسناد الأدوار من شاشة الإدارة.',
            )
          else
            ...staff.map(
              (member) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: theme.colorScheme.primaryContainer,
                    child: Icon(
                      Icons.admin_panel_settings_rounded,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  title: Text(member.displayName),
                  subtitle: Text(
                    member.role.arabicLabel +
                        (member.assignedCourseCodes.isNotEmpty
                            ? ' • ${member.assignedCourseCodes.join("، ")}'
                            : ''),
                  ),
                  trailing: IconButton(
                    tooltip: 'إدارة الصلاحية',
                    icon: const Icon(Icons.manage_accounts_rounded),
                    onPressed: () => onManageRole(member),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 20),
          Text(
            'آخر دفعات الاستيراد (${batches.length})',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          if (batches.isEmpty)
            const EmptyAcademicState(
              icon: Icons.upload_file_outlined,
              title: 'لا توجد دفعات استيراد مسجلة',
              subtitle: 'ستظهر هنا عمليات استيراد كشوف الطلاب وجداول المحاضرات.',
            )
          else
            ...batches.take(10).map(
                  (batch) => Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      leading: Icon(
                        batch.importType == 'STUDENT_ROSTER'
                            ? Icons.groups_rounded
                            : Icons.calendar_view_week_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      title: Text(
                        batch.fileName,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        '${batch.importType == "STUDENT_ROSTER" ? "كشف طلاب" : "جدول محاضرات"} • مضاف: ${batch.createdCount} • محدّث: ${batch.updatedCount} • أخطاء: ${batch.failedCount}\n${ArabicDateTimeFormatter.formatDateTime(batch.createdAtMillis)}',
                      ),
                      isThreeLine: true,
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.bg,
    required this.fg,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 156,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w800,
                      ),
                ),
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: fg.withValues(alpha: 0.9),
                      ),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
