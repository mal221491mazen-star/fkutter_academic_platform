import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/notification_and_audit_models.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/ui/arabic_date_time_formatter.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../controller/governance_controller.dart';
import '../model/student_roster_import_analyzer.dart';

/// Tabbed governance hub mirroring Kotlin `AdminManagementScreen.kt` +
/// `StudentImportScreen.kt` + `AdminGovernanceDialogs.kt`.
class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({
    super.key,
    required this.profile,
    required this.controller,
    required this.colleges,
    required this.departments,
    required this.majors,
    required this.studyGroups,
    required this.onSelectDepartment,
    required this.onOpenDeanDashboard,
    required this.onFeedback,
  });

  final UserProfile profile;
  final GovernanceController controller;
  final List<College> colleges;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final ValueChanged<String> onSelectDepartment;
  final VoidCallback onOpenDeanDashboard;
  final void Function(String message) onFeedback;

  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _searchCtrl = TextEditingController();
  VerificationStatus? _statusFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  String _activeDeptId() =>
      widget.controller.resolveStaffDeptId(widget.departments);

  @override
  Widget build(BuildContext context) {
    final profile = widget.profile;
    final canOpenDean = profile.isSystemAdmin || profile.isDean;
    final visibleDepts = profile.isSystemAdmin
        ? widget.departments
        : widget.departments
            .where((d) => profile.assignedDepartmentIds.contains(d.id))
            .toList();
    final activeDeptId = _activeDeptId();
    final usersState = widget.controller.usersState;
    final allUsers = usersState is UiSuccess<List<UserProfile>>
        ? usersState.data
        : const <UserProfile>[];
    final pendingCount = allUsers
        .where((u) => u.verificationStatus == VerificationStatus.pending)
        .length;
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: LinearGradient(
                colors: [
                  scheme.primary,
                  scheme.primary.withValues(alpha: 0.84),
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
                        'لوحة الحوكمة وإدارة القسم',
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        'إجمالي الحسابات: ${allUsers.length} • قيد المراجعة: $pendingCount',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                      ),
                    ],
                  ),
                ),
                if (canOpenDean)
                  Material(
                    color: scheme.secondary,
                    borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: widget.onOpenDeanDashboard,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.dashboard_rounded,
                              size: 16,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'لوحة العميد',
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        if (visibleDepts.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Row(
              children: visibleDepts
                  .map(
                    (d) => Padding(
                      padding: const EdgeInsetsDirectional.only(end: 6),
                      child: ChoiceChip(
                        selected: d.id == activeDeptId,
                        label: Text(d.nameAr),
                        onSelected: (_) => widget.onSelectDepartment(d.id),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        TabBar(
          controller: _tabController,
          isScrollable: true,
          tabAlignment: TabAlignment.start,
          tabs: const [
            Tab(text: 'المستخدمون'),
            Tab(text: 'طلبات الانتساب'),
            Tab(text: 'استيراد الكشف'),
            Tab(text: 'الهيكل'),
            Tab(text: 'سجل التدقيق'),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildUsersTab(context),
              _buildRequestsTab(context),
              _buildStudentImportTab(context, activeDeptId),
              _buildCatalogTab(context, activeDeptId),
              _buildAuditTab(context),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildUsersTab(BuildContext context) {
    final state = widget.controller.usersState;
    if (state is UiLoading<List<UserProfile>>) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state is UiError<List<UserProfile>>) {
      return Center(
        child: EmptyAcademicState(
          icon: Icons.error_outline_rounded,
          title: 'تعذر تحميل المستخدمين',
          subtitle: state.message,
        ),
      );
    }

    final query = _searchCtrl.text.trim().toLowerCase();
    final users = (state as UiSuccess<List<UserProfile>>).data.where((u) {
      if (_statusFilter != null && u.verificationStatus != _statusFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      return u.displayName.toLowerCase().contains(query) ||
          u.studentNumber.toLowerCase().contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
          child: AcademicPillSearchBar(
            controller: _searchCtrl,
            placeholderText: 'ابحث بالاسم أو الرقم الجامعي...',
            onChanged: (_) => setState(() {}),
            resultCountLabel: '${users.length}',
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(
            children: [
              FilterChip(
                selected: _statusFilter == null,
                label: const Text('الكل'),
                onSelected: (_) => setState(() => _statusFilter = null),
              ),
              const SizedBox(width: 6),
              for (final s in VerificationStatus.values) ...[
                FilterChip(
                  selected: _statusFilter == s,
                  label: Text(s.arabicLabel),
                  onSelected: (_) => setState(() => _statusFilter = s),
                ),
                const SizedBox(width: 6),
              ],
            ],
          ),
        ),
        Expanded(
          child: users.isEmpty
              ? const Center(
                  child: EmptyAcademicState(
                    icon: Icons.people_outline_rounded,
                    title: 'لا توجد حسابات مطابقة',
                    subtitle: 'جرّب تغيير معيار البحث أو التصفية.',
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: users.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) =>
                      _buildUserCard(context, users[idx]),
                ),
        ),
      ],
    );
  }

  Widget _buildUserCard(BuildContext context, UserProfile user) {
    final canReview = widget.profile.canApproveStudentsIn(user.departmentId) &&
        (user.role == UserRole.student || widget.profile.isSystemAdmin);
    final canAssignRole = widget.profile.isSystemAdmin ||
        (widget.profile.isDean &&
            widget.profile.canManageDepartmentHeads &&
            widget.profile.hasActiveDelegation()) ||
        (widget.profile.isDepartmentHead &&
            (user.role == UserRole.student ||
                user.role == UserRole.facultyMember));

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    user.displayName,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                VerificationStatusChip(status: user.verificationStatus),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${user.role.arabicLabel}${user.studentNumber.isNotEmpty ? " • ${user.studentNumber}" : ""} • ${user.academicYear.arabicLabel}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            if (user.statusReason.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'السبب: ${user.statusReason}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.statusRejectedFg,
                    ),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (canReview &&
                    user.verificationStatus != VerificationStatus.approved)
                  FilledButton.tonalIcon(
                    onPressed: widget.controller.isBusy
                        ? null
                        : () => widget.controller.reviewStudent(
                              student: user,
                              newStatus: VerificationStatus.approved,
                            ),
                    icon: const Icon(Icons.check_rounded, size: 16),
                    label: const Text('اعتماد'),
                  ),
                if (canReview &&
                    user.verificationStatus != VerificationStatus.rejected)
                  OutlinedButton.icon(
                    onPressed: widget.controller.isBusy
                        ? null
                        : () => _showReasonDialog(
                              context,
                              user,
                              VerificationStatus.rejected,
                            ),
                    icon: const Icon(Icons.close_rounded, size: 16),
                    label: const Text('رفض'),
                  ),
                if (canReview &&
                    user.verificationStatus == VerificationStatus.approved)
                  OutlinedButton.icon(
                    onPressed: widget.controller.isBusy
                        ? null
                        : () => _showReasonDialog(
                              context,
                              user,
                              VerificationStatus.suspended,
                            ),
                    icon: const Icon(Icons.block_rounded, size: 16),
                    label: const Text('إيقاف'),
                  ),
                if (canAssignRole && user.uid != widget.profile.uid)
                  TextButton.icon(
                    onPressed: widget.controller.isBusy
                        ? null
                        : () => _showRoleDialog(context, user),
                    icon: const Icon(Icons.manage_accounts_rounded, size: 16),
                    label: const Text('الصلاحية'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRequestsTab(BuildContext context) {
    final state = widget.controller.requestsState;
    final list = state is UiSuccess<List<AffiliationChangeRequest>>
        ? state.data
        : const <AffiliationChangeRequest>[];

    if (list.isEmpty) {
      return const Center(
        child: EmptyAcademicState(
          icon: Icons.swap_horiz_rounded,
          title: 'لا توجد طلبات تعديل انتساب',
          subtitle: 'ستظهر هنا طلبات الطلاب لتعديل التخصص أو المجموعة أو القسم.',
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: list.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final req = list[idx];
        final isPending = req.status == AffiliationRequestStatus.pending;
        final (bg, fg) = switch (req.status) {
          AffiliationRequestStatus.pending => (
              AppColors.statusPendingBg,
              AppColors.statusPendingFg,
            ),
          AffiliationRequestStatus.approved => (
              AppColors.statusApprovedBg,
              AppColors.statusApprovedFg,
            ),
          AffiliationRequestStatus.rejected => (
              AppColors.statusRejectedBg,
              AppColors.statusRejectedFg,
            ),
        };
        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        req.studentName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                    ),
                    StatusPill(label: req.status.arabicLabel, bg: bg, fg: fg),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'الرقم الحالي: ${req.currentStudentNumber} • المطلوب: ${req.requestedStudentNumber.isNotEmpty ? req.requestedStudentNumber : req.currentStudentNumber}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (req.reason.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('السبب: ${req.reason}'),
                ],
                if (isPending) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => _showAffiliationDecisionDialog(
                          context,
                          req,
                          AffiliationRequestStatus.rejected,
                        ),
                        child: const Text('رفض'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () => _showAffiliationDecisionDialog(
                          context,
                          req,
                          AffiliationRequestStatus.approved,
                        ),
                        child: const Text('اعتماد'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStudentImportTab(BuildContext context, String activeDeptId) {
    final importState = widget.controller.importState;
    final analysis = importState.analysis;
    final commitResult = importState.commitResult;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'استيراد كشف الطلاب المعتمد (Excel / CSV)',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 6),
                Text(
                  'الأعمدة المطلوبة: الرقم الجامعي، اسم الطالب، القسم، التخصص، المجموعة، السنة الدراسية.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: importState.isParsing ||
                          importState.isCommitting ||
                          activeDeptId.isEmpty
                      ? null
                      : () => widget.controller.pickAndLoadStudentImportFile(
                            departmentId: activeDeptId,
                            departments: widget.departments,
                            majors: widget.majors,
                            studyGroups: widget.studyGroups,
                          ),
                  icon: const Icon(Icons.upload_file_rounded),
                  label: Text(
                    importState.isParsing
                        ? 'جارٍ تحليل الملف...'
                        : 'اختيار ملف كشف الطلاب',
                  ),
                ),
              ],
            ),
          ),
        ),
        if (importState.parseError != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.statusRejectedBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              importState.parseError!,
              style: const TextStyle(color: AppColors.statusRejectedFg),
            ),
          ),
        ],
        if (analysis != null) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'معاينة: ${analysis.fileName} (${analysis.formatLabel})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  if (analysis.missingRequiredColumns.isNotEmpty)
                    Text(
                      'أعمدة مفقودة: ${analysis.missingRequiredColumns.join("، ")}',
                      style: const TextStyle(color: AppColors.statusRejectedFg),
                    )
                  else ...[
                    Text(
                      'جديد: ${analysis.newCount} • تحديث: ${analysis.updateProposedCount} • مطابق: ${analysis.unchangedCount} • تعارض مرتبط: ${analysis.conflictBoundCount} • أخطاء: ${analysis.errorCount}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 8),
                    for (final row in analysis.rows.take(50))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'صف ${row.rowNumber}: ${row.rawStudentNumber} - ${row.rawFullName}',
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          [
                            if (row.diffSummary.isNotEmpty) row.diffSummary,
                            ...row.errors,
                          ].join(' • '),
                        ),
                        trailing: StatusPill(
                          label: row.status.arabicLabel,
                          bg: switch (row.status) {
                            StudentImportRowStatus.newEntry =>
                              AppColors.statusApprovedBg,
                            StudentImportRowStatus.updateProposed =>
                              AppColors.statusPendingBg,
                            StudentImportRowStatus.unchanged =>
                              AppColors.statusNeutralBg,
                            _ => AppColors.statusRejectedBg,
                          },
                          fg: switch (row.status) {
                            StudentImportRowStatus.newEntry =>
                              AppColors.statusApprovedFg,
                            StudentImportRowStatus.updateProposed =>
                              AppColors.statusPendingFg,
                            StudentImportRowStatus.unchanged =>
                              AppColors.statusNeutralFg,
                            _ => AppColors.statusRejectedFg,
                          },
                        ),
                      ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: importState.isCommitting
                              ? null
                              : widget.controller.clearStudentImportPreview,
                          child: const Text('إلغاء'),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: importState.isCommitting ||
                                  analysis.validApplicableCount == 0
                              ? null
                              : () => widget.controller
                                  .commitStudentImport(activeDeptId),
                          child: Text(
                            importState.isCommitting
                                ? 'جارٍ الاعتماد...'
                                : 'اعتماد (${analysis.validApplicableCount} طالب)',
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
        if (commitResult != null &&
            commitResult.issuedActivationCodes.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            margin: EdgeInsets.zero,
            color: AppColors.statusApprovedBg,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'رموز التفعيل الصادرة (تُعرض مرة واحدة فقط)',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.statusApprovedFg,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'نسخ جميع الرموز',
                        icon: const Icon(
                          Icons.copy_rounded,
                          color: AppColors.statusApprovedFg,
                        ),
                        onPressed: () {
                          final text = commitResult
                              .issuedActivationCodes.entries
                              .map((e) => '${e.key}: ${e.value}')
                              .join('\n');
                          Clipboard.setData(ClipboardData(text: text));
                          widget.onFeedback('تم نسخ رموز التفعيل');
                        },
                      ),
                    ],
                  ),
                  for (final entry
                      in commitResult.issuedActivationCodes.entries)
                    Text(
                      '${entry.key} → ${entry.value}',
                      style: const TextStyle(color: AppColors.statusApprovedFg),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCatalogTab(BuildContext context, String activeDeptId) {
    final deptMajors =
        widget.majors.where((m) => m.departmentId == activeDeptId).toList();
    final deptGroups = widget.studyGroups
        .where((g) => g.departmentId == activeDeptId)
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (widget.profile.isSystemAdmin)
              FilledButton.tonalIcon(
                onPressed: () => _showAddDepartmentDialog(context),
                icon: const Icon(Icons.add_business_rounded, size: 18),
                label: const Text('إضافة قسم'),
              ),
            if (activeDeptId.isNotEmpty) ...[
              FilledButton.tonalIcon(
                onPressed: () => _showAddMajorDialog(context, activeDeptId),
                icon: const Icon(Icons.school_outlined, size: 18),
                label: const Text('إضافة تخصص'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _showAddGroupDialog(context, activeDeptId),
                icon: const Icon(Icons.group_add_outlined, size: 18),
                label: const Text('إضافة مجموعة'),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        Text(
          'التخصصات (${deptMajors.length})',
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        for (final m in deptMajors)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.bookmark_outline_rounded),
              title: Text(m.nameAr),
            ),
          ),
        const SizedBox(height: 14),
        Text(
          'المجموعات الدراسية (${deptGroups.length})',
          style: Theme.of(context)
              .textTheme
              .titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        for (final g in deptGroups)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              leading: const Icon(Icons.groups_outlined),
              title: Text(g.nameAr),
              trailing: Text(g.code),
            ),
          ),
      ],
    );
  }

  Widget _buildAuditTab(BuildContext context) {
    final state = widget.controller.auditState;
    if (state is UiLoading<List<AuditLogEntry>>) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state is UiError<List<AuditLogEntry>>) {
      return Center(
        child: EmptyAcademicState(
          icon: Icons.error_outline_rounded,
          title: 'تعذر تحميل سجل التدقيق',
          subtitle: state.message,
        ),
      );
    }
    final logs = (state as UiSuccess<List<AuditLogEntry>>).data;
    if (logs.isEmpty) {
      return const Center(
        child: EmptyAcademicState(
          icon: Icons.history_rounded,
          title: 'لا توجد سجلات تدقيق بعد',
          subtitle: 'سيتم توثيق جميع العمليات الإدارية هنا تلقائيًا.',
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      itemCount: logs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final log = logs[idx];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.fact_check_outlined),
            title: Text(log.summary),
            subtitle: Text(
              '${log.actorName} • ${log.action} • ${ArabicDateTimeFormatter.formatDateTime(log.createdAtMillis)}',
            ),
          ),
        );
      },
    );
  }

  Future<void> _showReasonDialog(
    BuildContext context,
    UserProfile user,
    VerificationStatus status,
  ) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${status.arabicLabel} حساب ${user.displayName}'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'السبب (5 أحرف على الأقل)',
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('تأكيد'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.reviewStudent(
        student: user,
        newStatus: status,
        reason: ctrl.text,
      );
    }
    ctrl.dispose();
  }

  Future<void> _showAffiliationDecisionDialog(
    BuildContext context,
    AffiliationChangeRequest req,
    AffiliationRequestStatus decision,
  ) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          decision == AffiliationRequestStatus.approved
              ? 'اعتماد طلب تعديل الانتساب'
              : 'رفض طلب تعديل الانتساب',
        ),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'ملاحظة المراجعة'),
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.reviewAffiliationChangeRequest(
        request: req,
        decision: decision,
        reviewNote: ctrl.text,
      );
    }
    ctrl.dispose();
  }

  Future<void> _showRoleDialog(BuildContext context, UserProfile target) async {
    final allowedRoles = widget.profile.isSystemAdmin
        ? const [
            UserRole.student,
            UserRole.facultyMember,
            UserRole.departmentHead,
            UserRole.dean,
          ]
        : (widget.profile.isDean && widget.profile.canManageDepartmentHeads
            ? const [
                UserRole.student,
                UserRole.facultyMember,
                UserRole.departmentHead,
              ]
            : const [UserRole.student, UserRole.facultyMember]);

    UserRole role = allowedRoles.contains(target.role)
        ? target.role
        : allowedRoles.first;
    final selectedDepts = <String>{
      ...target.assignedDepartmentIds,
      if (target.assignedDepartmentIds.isEmpty &&
          target.departmentId.isNotEmpty)
        target.departmentId,
    };
    final coursesCtrl =
        TextEditingController(text: target.assignedCourseCodes.join(', '));
    bool canManageHeads = target.canManageDepartmentHeads;
    bool canApprove = target.canApproveStudents;
    bool canManageContent = target.canManageContentAndSchedules;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: Text('إدارة صلاحية ${target.displayName}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                DropdownButtonFormField<UserRole>(
                  initialValue: role,
                  decoration: const InputDecoration(labelText: 'الدور الوظيفي'),
                  items: allowedRoles
                      .map(
                        (r) => DropdownMenuItem(
                          value: r,
                          child: Text(r.arabicLabel),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setLocal(() => role = v);
                  },
                ),
                if (role == UserRole.facultyMember) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: coursesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'رموز المقررات (مفصولة بفاصلة)',
                      hintText: 'CS101, CS201',
                    ),
                  ),
                ],
                if (role != UserRole.student) ...[
                  const SizedBox(height: 10),
                  const Text('الأقسام المسندة:'),
                  for (final d in widget.departments)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selectedDepts.contains(d.id),
                      title: Text(d.nameAr),
                      onChanged: (v) => setLocal(() {
                        if (v == true) {
                          selectedDepts.add(d.id);
                        } else {
                          selectedDepts.remove(d.id);
                        }
                      }),
                    ),
                ],
                if (role == UserRole.dean && widget.profile.isSystemAdmin) ...[
                  const Divider(),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: canManageHeads,
                    title: const Text('تفويض إدارة رؤساء الأقسام'),
                    onChanged: (v) =>
                        setLocal(() => canManageHeads = v ?? false),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: canApprove,
                    title: const Text('تفويض اعتماد الطلاب'),
                    onChanged: (v) => setLocal(() => canApprove = v ?? false),
                  ),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: canManageContent,
                    title: const Text('تفويض إدارة المحتوى والجداول'),
                    onChanged: (v) =>
                        setLocal(() => canManageContent = v ?? false),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                final courses = coursesCtrl.text
                    .split(',')
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty)
                    .toList();
                final ok = await widget.controller.assignRole(
                  targetUser: target,
                  role: role,
                  status: VerificationStatus.approved,
                  deptIds: selectedDepts.toList(),
                  canManageDepartmentHeads: canManageHeads,
                  assignedCourseCodes: courses,
                  canApproveStudents: canApprove,
                  canManageContentAndSchedules: canManageContent,
                );
                if (ok && ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('حفظ الصلاحية'),
            ),
          ],
        ),
      ),
    );
    coursesCtrl.dispose();
  }

  Future<void> _showAddDepartmentDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    String collegeId =
        widget.colleges.isNotEmpty ? widget.colleges.first.id : 'col_eng';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('إضافة قسم أكاديمي'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: collegeId,
                decoration: const InputDecoration(labelText: 'الكلية'),
                items: widget.colleges
                    .map(
                      (c) => DropdownMenuItem(value: c.id, child: Text(c.nameAr)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setLocal(() => collegeId = v);
                },
              ),
              const SizedBox(height: 8),
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'اسم القسم'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: codeCtrl,
                decoration: const InputDecoration(labelText: 'الرمز (مثل AI)'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await widget.controller.saveDepartment(
        collegeId: collegeId,
        nameAr: nameCtrl.text,
        code: codeCtrl.text,
        sortOrder: widget.departments.length + 1,
      );
    }
    nameCtrl.dispose();
    codeCtrl.dispose();
  }

  Future<void> _showAddMajorDialog(BuildContext context, String deptId) async {
    final nameCtrl = TextEditingController();
    Department? dept;
    for (final d in widget.departments) {
      if (d.id == deptId) {
        dept = d;
        break;
      }
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة تخصص أكاديمي'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(labelText: 'اسم التخصص'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.saveMajor(
        collegeId: dept?.collegeId ?? 'col_eng',
        departmentId: deptId,
        nameAr: nameCtrl.text,
        sortOrder: widget.majors.length + 1,
      );
    }
    nameCtrl.dispose();
  }

  Future<void> _showAddGroupDialog(BuildContext context, String deptId) async {
    final nameCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    Department? dept;
    for (final d in widget.departments) {
      if (d.id == deptId) {
        dept = d;
        break;
      }
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('إضافة مجموعة دراسية'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration:
                  const InputDecoration(labelText: 'اسم المجموعة (مثل المجموعة C)'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: codeCtrl,
              decoration: const InputDecoration(labelText: 'الرمز (مثل C)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await widget.controller.saveStudyGroup(
        collegeId: dept?.collegeId ?? 'col_eng',
        departmentId: deptId,
        nameAr: nameCtrl.text,
        code: codeCtrl.text,
        sortOrder: widget.studyGroups.length + 1,
      );
    }
    nameCtrl.dispose();
    codeCtrl.dispose();
  }
}
