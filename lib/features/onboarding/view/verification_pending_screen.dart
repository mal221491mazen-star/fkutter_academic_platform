import 'package:flutter/material.dart';

import '../../../core/model/academic_enums.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/ui/design_components.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../model/onboarding_model.dart';

/// Verification status gate screen mirroring Kotlin `VerificationPendingScreen.kt`.
class VerificationPendingScreen extends StatelessWidget {
  const VerificationPendingScreen({
    super.key,
    required this.profile,
    required this.catalogData,
    required this.onEditAffiliation,
    required this.onSignOut,
  });

  final UserProfile profile;
  final EnrollmentCatalogData catalogData;
  final VoidCallback onEditAffiliation;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    final collegeName = catalogData.colleges
            .where((c) => c.id == profile.collegeId)
            .map((c) => c.nameAr)
            .firstOrNull ??
        profile.collegeId;
    final deptName = catalogData.departments
            .where((d) => d.id == profile.departmentId)
            .map((d) => d.nameAr)
            .firstOrNull ??
        profile.departmentId;
    final majorName = catalogData.majors
            .where((m) => m.id == profile.majorId)
            .map((m) => m.nameAr)
            .firstOrNull ??
        profile.majorId;
    final groupName = catalogData.studyGroups
            .where((g) => g.id == profile.groupId)
            .map((g) => g.nameAr)
            .firstOrNull ??
        (profile.groupId.trim().isEmpty ? 'غير محدد' : profile.groupId);

    final (icon, headline, description) = switch (profile.verificationStatus) {
      VerificationStatus.pending => (
          Icons.hourglass_top_rounded,
          'طلب الانتساب قيد المراجعة',
          'تم استلام بياناتك الأكاديمية بنجاح. المحتوى الرسمي والمرفقات المقيدة بالقسم محجوبة مؤقتًا لحين اعتماد حسابك من رئيس القسم.',
        ),
      VerificationStatus.rejected => (
          Icons.block_rounded,
          'تم رفض طلب الانتساب',
          'يرجى مراجعة بيانات الكلية أو القسم أو الرقم الجامعي وتحديثها لإعادة إرسال الطلب للمراجعة.',
        ),
      VerificationStatus.suspended => (
          Icons.lock_rounded,
          'الحساب الأكاديمي موقوف',
          'تم إيقاف الوصول إلى محتوى القسم مؤقتًا. يرجى التواصل مع رئاسة القسم أو مشرف النظام.',
        ),
      VerificationStatus.approved => (
          Icons.hourglass_top_rounded,
          'حساب معتمد',
          '',
        ),
    };

    final showReason = (profile.verificationStatus ==
                VerificationStatus.rejected ||
            profile.verificationStatus == VerificationStatus.suspended) &&
        profile.statusReason.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('حالة التحقق الأكاديمي'),
        actions: [
          IconButton(
            tooltip: 'تسجيل الخروج',
            onPressed: onSignOut,
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                children: [
                  Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      icon,
                      size: 44,
                      color: scheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 16),
                  VerificationStatusChip(status: profile.verificationStatus),
                  const SizedBox(height: 14),
                  Text(
                    headline,
                    style: theme.textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  if (showReason) ...[
                    const SizedBox(height: 16),
                    Container(
                      key: const Key('status_reason_card'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.statusRejectedBg,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.verificationStatus ==
                                    VerificationStatus.rejected
                                ? 'سبب الرفض المسجل'
                                : 'سبب إيقاف الحساب',
                            style: theme.textTheme.titleSmall?.copyWith(
                              color: AppColors.statusRejectedFg,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            profile.statusReason,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: AppColors.statusRejectedFg,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Card(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'بيانات الانتساب المسجلة',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 10),
                          const Divider(),
                          const SizedBox(height: 10),
                          _DetailRow(label: 'الاسم', value: profile.displayName),
                          _DetailRow(
                            label: 'الرقم الجامعي',
                            value: profile.studentNumber.trim().isEmpty
                                ? 'غير مدخل'
                                : profile.studentNumber,
                          ),
                          _DetailRow(label: 'الكلية', value: collegeName),
                          _DetailRow(label: 'القسم', value: deptName),
                          _DetailRow(label: 'التخصص', value: majorName),
                          _DetailRow(
                            label: 'المجموعة الدراسية',
                            value: groupName,
                          ),
                          _DetailRow(
                            label: 'السنة الدراسية',
                            value: profile.academicYear.arabicLabel,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (profile.verificationStatus !=
                          VerificationStatus.suspended &&
                      !profile.isIdentityLockedForStudentEdit())
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton.icon(
                        key: const Key('edit_affiliation_button'),
                        onPressed: onEditAffiliation,
                        icon: const Icon(Icons.edit_rounded),
                        label: const Text(
                          'تعديل بيانات الانتساب أو التحقق برمز التفعيل',
                        ),
                      ),
                    )
                  else if (profile.isIdentityLockedForStudentEdit())
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Text(
                        'تم ربط الانتساب بالسجل المعتمد ولا يمكن تعديله مباشرة. تواصل مع رئيس القسم إذا احتجت لتغيير البيانات.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: OutlinedButton.icon(
                      onPressed: onSignOut,
                      icon: const Icon(Icons.logout_rounded),
                      label: const Text('تسجيل الخروج'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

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
