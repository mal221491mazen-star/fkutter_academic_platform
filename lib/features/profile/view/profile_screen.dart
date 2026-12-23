import 'package:flutter/material.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/ui/academic_dropdown_field.dart';
import '../../../core/ui/arabic_date_time_formatter.dart';
import '../../../core/ui/design_components.dart';

/// Academic profile, notification preference, CSV export, and affiliation change request screen.
/// Ported from Kotlin `ProfileScreen.kt`.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.profile,
    required this.email,
    required this.colleges,
    required this.departments,
    required this.majors,
    this.studyGroups = const [],
    this.affiliationRequests = const [],
    this.isBusy = false,
    required this.onToggleNotifications,
    required this.onSubmitAffiliationChangeRequest,
    required this.onExportCsv,
    required this.onSignOut,
  });

  final UserProfile profile;
  final String email;
  final List<College> colleges;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final List<AffiliationChangeRequest> affiliationRequests;
  final bool isBusy;
  final ValueChanged<bool> onToggleNotifications;
  final Future<void> Function({
    required String requestedStudentNumber,
    required String requestedCollegeId,
    required String requestedDepartmentId,
    required String requestedMajorId,
    required String requestedGroupId,
    required AcademicYear requestedAcademicYear,
    required String reason,
    required VoidCallback onSubmitted,
  }) onSubmitAffiliationChangeRequest;
  final VoidCallback onExportCsv;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final collegeName = colleges
            .where((c) => c.id == profile.collegeId)
            .map((c) => c.nameAr)
            .firstOrNull ??
        profile.collegeId;
    final deptName = departments
            .where((d) => d.id == profile.departmentId)
            .map((d) => d.nameAr)
            .firstOrNull ??
        profile.departmentId;
    final majorName = majors
            .where((m) => m.id == profile.majorId)
            .map((m) => m.nameAr)
            .firstOrNull ??
        profile.majorId;
    final groupName = studyGroups
            .where((g) => g.id == profile.groupId)
            .map((g) => g.nameAr)
            .firstOrNull ??
        (profile.groupId.trim().isEmpty ? 'غير محددة' : profile.groupId);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22),
                side: BorderSide(color: scheme.outline.withValues(alpha: 0.4)),
              ),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 60,
                          height: 60,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            Icons.person_rounded,
                            size: 32,
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                profile.displayName,
                                style: theme.textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (email.trim().isNotEmpty)
                                Text(
                                  email,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.secondaryContainer,
                                      borderRadius: BorderRadius.circular(50),
                                    ),
                                    child: Text(
                                      profile.role.arabicLabel,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                        color: scheme.onSecondaryContainer,
                                      ),
                                    ),
                                  ),
                                  VerificationStatusChip(
                                    status: profile.verificationStatus,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Divider(),
                    const SizedBox(height: 10),
                    if (profile.studentNumber.trim().isNotEmpty)
                      _KeyValueRow('الرقم الجامعي', profile.studentNumber),
                    _KeyValueRow(
                      'الكلية',
                      collegeName.trim().isEmpty ? 'غير محدد' : collegeName,
                    ),
                    _KeyValueRow(
                      'القسم',
                      deptName.trim().isEmpty ? 'غير محدد' : deptName,
                    ),
                    _KeyValueRow(
                      'التخصص',
                      majorName.trim().isEmpty ? 'غير محدد' : majorName,
                    ),
                    _KeyValueRow('المجموعة الدراسية', groupName),
                    _KeyValueRow(
                      'السنة الدراسية',
                      profile.academicYear.arabicLabel,
                    ),
                    if (profile.assignedDepartmentIds.isNotEmpty)
                      _KeyValueRow(
                        'الأقسام المسندة',
                        profile.assignedDepartmentIds
                            .map(
                              (id) => departments
                                  .where((d) => d.id == id)
                                  .map((d) => d.nameAr)
                                  .firstOrNull,
                            )
                            .whereType<String>()
                            .join('، ')
                            .ifEmpty(
                              '${profile.assignedDepartmentIds.length} أقسام',
                            ),
                      ),
                    if (profile.isFacultyMember &&
                        profile.assignedCourseCodes.isNotEmpty)
                      _KeyValueRow(
                        'المقررات المسندة',
                        profile.assignedCourseCodes.join('، '),
                      ),
                    if (profile.isDean) ...[
                      _KeyValueRow(
                        'تفويضات العميد',
                        [
                          if (profile.canManageDepartmentHeads)
                            'إدارة الرؤساء وأعضاء التدريس',
                          if (profile.canApproveStudents) 'اعتماد الطلاب',
                          if (profile.canManageContentAndSchedules)
                            'المحتوى والجداول',
                        ].join(' • ').ifEmpty('إشراف وقراءة فقط'),
                      ),
                      if (profile.delegationExpiresAtMillis > 0)
                        _KeyValueRow(
                          'انتهاء التفويض',
                          profile.hasExpiredDelegation()
                              ? 'منتهي (${ArabicDateTimeFormatter.formatDateTime(profile.delegationExpiresAtMillis)})'
                              : ArabicDateTimeFormatter.formatDateTime(
                                  profile.delegationExpiresAtMillis,
                                ),
                        ),
                    ],
                    if (profile.statusReason.trim().isNotEmpty)
                      _KeyValueRow('سبب الحالة الإدارية', profile.statusReason),
                    if (profile.isIdentityLockedForStudentEdit()) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.lock_rounded,
                              size: 18,
                              color: scheme.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                profile.rosterBound
                                    ? 'سجل مربوط ومعتمد (للقراءة فقط) — التعديل يتم عبر طلب إداري معتمد.'
                                    : 'الانتساب معتمد (للقراءة فقط) — يمكنك رفع طلب تعديل لرئاسة القسم.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            if (!profile.isStaff && !profile.isFacultyMember) ...[
              const SizedBox(height: 14),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  key: const Key('open_affiliation_request_button'),
                  onPressed: isBusy
                      ? null
                      : () => _showAffiliationDialog(context),
                  icon: const Icon(Icons.edit_note_rounded),
                  label: const Text('طلب تعديل الانتساب / المجموعة'),
                ),
              ),
              if (affiliationRequests.isNotEmpty) ...[
                const SizedBox(height: 14),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                    side: BorderSide(
                      color: scheme.outline.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'طلبات تعديل الانتساب المقدمة',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final req in affiliationRequests) ...[
                          Container(
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest
                                  .withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${departments.where((d) => d.id == req.requestedDepartmentId).map((d) => d.nameAr).firstOrNull ?? req.requestedDepartmentId} • ${studyGroups.where((g) => g.id == req.requestedGroupId).map((g) => g.nameAr).firstOrNull ?? req.requestedGroupId.ifEmpty('بدون مجموعة')}',
                                        style: theme.textTheme.labelLarge,
                                      ),
                                    ),
                                    Text(
                                      req.status.arabicLabel,
                                      style:
                                          theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: switch (req.status) {
                                          AffiliationRequestStatus.approved =>
                                            scheme.primary,
                                          AffiliationRequestStatus.rejected =>
                                            scheme.error,
                                          AffiliationRequestStatus.pending =>
                                            scheme.secondary,
                                        },
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'السبب: ${req.reason}',
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                if (req.reviewNote.trim().isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'ملاحظة المراجع: ${req.reviewNote}',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.primary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 14),
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: scheme.outline.withValues(alpha: 0.4)),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'استلام تنبيهات القسم',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            'تشغيل أو إيقاف التنبيهات الفورية للمنشورات المستهدفة',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      key: const Key('notifications_switch'),
                      value: profile.notificationsEnabled,
                      onChanged: onToggleNotifications,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 50,
              child: OutlinedButton.icon(
                key: const Key('profile_export_csv_button'),
                onPressed: isBusy ? null : onExportCsv,
                icon: const Icon(Icons.download_rounded),
                label: const Text('تصدير ملخص أكاديمي CSV'),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 52,
              child: OutlinedButton.icon(
                key: const Key('profile_sign_out_button'),
                onPressed: onSignOut,
                icon: const Icon(Icons.logout_rounded),
                label: const Text('تسجيل الخروج'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAffiliationDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => _AffiliationChangeRequestDialog(
        profile: profile,
        colleges: colleges,
        departments: departments,
        majors: majors,
        studyGroups: studyGroups,
        isBusy: isBusy,
        onSubmit: onSubmitAffiliationChangeRequest,
      ),
    );
  }
}

class _AffiliationChangeRequestDialog extends StatefulWidget {
  const _AffiliationChangeRequestDialog({
    required this.profile,
    required this.colleges,
    required this.departments,
    required this.majors,
    required this.studyGroups,
    required this.isBusy,
    required this.onSubmit,
  });

  final UserProfile profile;
  final List<College> colleges;
  final List<Department> departments;
  final List<Major> majors;
  final List<StudyGroup> studyGroups;
  final bool isBusy;
  final Future<void> Function({
    required String requestedStudentNumber,
    required String requestedCollegeId,
    required String requestedDepartmentId,
    required String requestedMajorId,
    required String requestedGroupId,
    required AcademicYear requestedAcademicYear,
    required String reason,
    required VoidCallback onSubmitted,
  }) onSubmit;

  @override
  State<_AffiliationChangeRequestDialog> createState() =>
      _AffiliationChangeRequestDialogState();
}

class _AffiliationChangeRequestDialogState
    extends State<_AffiliationChangeRequestDialog> {
  late final TextEditingController _noCtrl;
  final TextEditingController _reasonCtrl = TextEditingController();
  late String _collegeId;
  late String _deptId;
  late String _majorId;
  late String _groupId;
  late AcademicYear _year;

  @override
  void initState() {
    super.initState();
    _noCtrl = TextEditingController(text: widget.profile.studentNumber);
    _collegeId = widget.profile.collegeId.trim().isNotEmpty
        ? widget.profile.collegeId
        : (widget.colleges.isNotEmpty ? widget.colleges.first.id : '');
    _deptId = widget.profile.departmentId;
    _majorId = widget.profile.majorId;
    _groupId = widget.profile.groupId;
    _year = widget.profile.academicYear == AcademicYear.all
        ? AcademicYear.year1
        : widget.profile.academicYear;
  }

  @override
  void dispose() {
    _noCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filteredDepts =
        widget.departments.where((d) => d.collegeId == _collegeId).toList();
    final filteredMajors =
        widget.majors.where((m) => m.departmentId == _deptId).toList();
    final filteredGroups = widget.studyGroups
        .where(
          (g) =>
              g.departmentId == _deptId &&
              (g.majorId.trim().isEmpty || g.majorId == _majorId),
        )
        .toList();

    return AlertDialog(
      title: const Text('طلب تعديل الانتساب الأكاديمي'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'ملاحظة: نقل الطالب إلى قسم آخر يتطلب اعتماد مسؤول النظام، أما تعديل التخصص أو المجموعة فيراجعه رئيس القسم.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _noCtrl,
              decoration: const InputDecoration(labelText: 'الرقم الجامعي'),
            ),
            const SizedBox(height: 10),
            AcademicDropdownField(
              label: 'الكلية',
              selectedValue: _collegeId,
              options: widget.colleges
                  .map((c) => (id: c.id, title: c.nameAr))
                  .toList(),
              onOptionSelected: (id) {
                setState(() {
                  _collegeId = id;
                  _deptId = widget.departments
                          .where((d) => d.collegeId == id)
                          .map((d) => d.id)
                          .firstOrNull ??
                      '';
                  _majorId = widget.majors
                          .where((m) => m.departmentId == _deptId)
                          .map((m) => m.id)
                          .firstOrNull ??
                      '';
                  _groupId = '';
                });
              },
            ),
            const SizedBox(height: 10),
            AcademicDropdownField(
              label: 'القسم',
              selectedValue: _deptId,
              options:
                  filteredDepts.map((d) => (id: d.id, title: d.nameAr)).toList(),
              onOptionSelected: (id) {
                setState(() {
                  _deptId = id;
                  _majorId = widget.majors
                          .where((m) => m.departmentId == id)
                          .map((m) => m.id)
                          .firstOrNull ??
                      '';
                  _groupId = '';
                });
              },
            ),
            const SizedBox(height: 10),
            AcademicDropdownField(
              label: 'التخصص',
              selectedValue: _majorId,
              options: filteredMajors
                  .map((m) => (id: m.id, title: m.nameAr))
                  .toList(),
              onOptionSelected: (id) => setState(() {
                _majorId = id;
                _groupId = '';
              }),
            ),
            if (filteredGroups.isNotEmpty) ...[
              const SizedBox(height: 10),
              AcademicDropdownField(
                label: 'المجموعة الدراسية',
                selectedValue: _groupId,
                options: [
                  (id: '', title: 'غير محددة'),
                  ...filteredGroups.map((g) => (id: g.id, title: g.nameAr)),
                ],
                onOptionSelected: (id) => setState(() => _groupId = id),
              ),
            ],
            const SizedBox(height: 10),
            AcademicDropdownField(
              label: 'السنة الدراسية',
              selectedValue: _year.wireName,
              options: AcademicYear.selectableStudentYears
                  .map((y) => (id: y.wireName, title: y.arabicLabel))
                  .toList(),
              onOptionSelected: (raw) =>
                  setState(() => _year = AcademicYear.fromRaw(raw)),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('change_req_reason_input'),
              controller: _reasonCtrl,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'سبب الطلب'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        TextButton(
          key: const Key('submit_affiliation_request_button'),
          onPressed: widget.isBusy
              ? null
              : () => widget.onSubmit(
                    requestedStudentNumber: _noCtrl.text,
                    requestedCollegeId: _collegeId,
                    requestedDepartmentId: _deptId,
                    requestedMajorId: _majorId,
                    requestedGroupId: _groupId,
                    requestedAcademicYear: _year,
                    reason: _reasonCtrl.text,
                    onSubmitted: () => Navigator.of(context).pop(),
                  ),
          child: const Text('إرسال الطلب'),
        ),
      ],
    );
  }
}

class _KeyValueRow extends StatelessWidget {
  const _KeyValueRow(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              style: theme.textTheme.titleSmall,
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

extension on String {
  String ifEmpty(String fallback) => trim().isEmpty ? fallback : this;
}
