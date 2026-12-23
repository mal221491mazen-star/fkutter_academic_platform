import 'package:flutter/material.dart';

import '../../../core/model/academic_enums.dart';
import '../../../core/ui/academic_dropdown_field.dart';
import '../../../core/ui/theme/app_colors.dart';
import '../controller/onboarding_controller.dart';
import '../model/onboarding_model.dart';

/// Enrollment and 2FA roster binding screen mirroring Kotlin `EnrollmentOnboardingScreen.kt`.
class EnrollmentOnboardingScreen extends StatefulWidget {
  const EnrollmentOnboardingScreen({
    super.key,
    required this.data,
    required this.controller,
    this.showCancelButton = false,
    this.onCancel,
  });

  final EnrollmentCatalogData data;
  final OnboardingController controller;
  final bool showCancelButton;
  final VoidCallback? onCancel;

  @override
  State<EnrollmentOnboardingScreen> createState() =>
      _EnrollmentOnboardingScreenState();
}

class _EnrollmentOnboardingScreenState
    extends State<EnrollmentOnboardingScreen> {
  final _nameCtrl = TextEditingController();
  final _studentNoCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  @override
  void didUpdateWidget(covariant EnrollmentOnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.data != widget.data) {
      _prefill();
    }
  }

  void _prefill() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.controller.prefillFromExisting(
        profile: widget.data.profile,
        colleges: widget.data.colleges,
        departments: widget.data.departments,
        majors: widget.data.majors,
        studyGroups: widget.data.studyGroups,
      );
      final s = widget.controller.formState;
      if (_nameCtrl.text != s.displayName) _nameCtrl.text = s.displayName;
      if (_studentNoCtrl.text != s.studentNumber) {
        _studentNoCtrl.text = s.studentNumber;
      }
      if (_codeCtrl.text != s.activationCode) _codeCtrl.text = s.activationCode;
    });
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _studentNoCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final data = widget.data;

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final formState = widget.controller.formState;
        final filteredDepartments = data.departments
            .where((d) => d.collegeId == formState.selectedCollegeId)
            .toList();
        final filteredMajors = data.majors
            .where((m) => m.departmentId == formState.selectedDepartmentId)
            .toList();
        final filteredGroups = data.studyGroups
            .where(
              (g) =>
                  g.departmentId == formState.selectedDepartmentId &&
                  (g.majorId.trim().isEmpty ||
                      g.majorId == formState.selectedMajorId),
            )
            .toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('استكمال الانتساب الأكاديمي'),
            actions: [
              IconButton(
                tooltip: 'تسجيل الخروج',
                onPressed: widget.controller.signOut,
                icon: const Icon(Icons.logout_rounded),
              ),
            ],
          ),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_rounded, color: scheme.primary),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'أدخل رقمك الجامعي وتحقق عبر رمز التفعيل أو بريدك الجامعي الموثق لربط حسابك تلقائيًا بالقسم والتخصص والمجموعة، أو أرسل طلبًا للمراجعة الإدارية.',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Card(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(18),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.verified_user_rounded,
                                    color: scheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'التحقق التلقائي وربط السجل الأكاديمي',
                                      style: theme.textTheme.titleMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'لا يكفي الرقم الجامعي وحده؛ يلزم رمز التفعيل المرسل من القسم أو مطابقة بريد Google الجامعي المسجل في الكشف.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('enrollment_student_number_input'),
                                controller: _studentNoCtrl,
                                onChanged:
                                    widget.controller.onStudentNumberChanged,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'الرقم الجامعي',
                                  prefixIcon: Icon(Icons.badge_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextField(
                                key: const Key('enrollment_activation_code_input'),
                                controller: _codeCtrl,
                                onChanged:
                                    widget.controller.onActivationCodeChanged,
                                decoration: const InputDecoration(
                                  labelText:
                                      'رمز التفعيل لمرة واحدة (اختياري عند مطابقة البريد الجامعي)',
                                  prefixIcon: Icon(Icons.vpn_key_rounded),
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                height: 48,
                                child: OutlinedButton.icon(
                                  key: const Key('claim_roster_button'),
                                  onPressed: (formState.isClaimingRoster ||
                                          formState.isSubmitting)
                                      ? null
                                      : widget.controller
                                          .claimWithStudentNumberAndSecondFactor,
                                  icon: formState.isClaimingRoster
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.verified_user_rounded),
                                  label:
                                      const Text('تحقق وربط الحساب تلقائيًا'),
                                ),
                              ),
                              if (formState.claimOutcomeMessage != null &&
                                  formState.claimOutcomeMessage!
                                      .trim()
                                      .isNotEmpty) ...[
                                const SizedBox(height: 12),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: scheme.secondaryContainer
                                        .withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    formState.claimOutcomeMessage!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSecondaryContainer,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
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
                                'بيانات الانتساب للمراجعة الإدارية',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 12),
                              const Divider(),
                              const SizedBox(height: 14),
                              TextField(
                                key: const Key('enrollment_name_input'),
                                controller: _nameCtrl,
                                onChanged:
                                    widget.controller.onDisplayNameChanged,
                                decoration: const InputDecoration(
                                  labelText: 'الاسم الكامل',
                                  prefixIcon: Icon(Icons.person_rounded),
                                ),
                              ),
                              const SizedBox(height: 14),
                              AcademicDropdownField(
                                label: 'الكلية',
                                selectedValue: formState.selectedCollegeId,
                                options: data.colleges
                                    .map((c) => (id: c.id, title: c.nameAr))
                                    .toList(),
                                onOptionSelected: (id) =>
                                    widget.controller.onCollegeSelected(
                                  id,
                                  data.departments,
                                  data.majors,
                                  data.studyGroups,
                                ),
                              ),
                              const SizedBox(height: 14),
                              AcademicDropdownField(
                                label: 'القسم الأكاديمي',
                                selectedValue: formState.selectedDepartmentId,
                                options: filteredDepartments
                                    .map((d) => (id: d.id, title: d.nameAr))
                                    .toList(),
                                onOptionSelected: (id) =>
                                    widget.controller.onDepartmentSelected(
                                  id,
                                  data.majors,
                                  data.studyGroups,
                                ),
                              ),
                              const SizedBox(height: 14),
                              AcademicDropdownField(
                                label: 'التخصص',
                                selectedValue: formState.selectedMajorId,
                                options: filteredMajors
                                    .map((m) => (id: m.id, title: m.nameAr))
                                    .toList(),
                                onOptionSelected: (id) => widget.controller
                                    .onMajorSelected(id, data.studyGroups),
                              ),
                              if (filteredGroups.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                AcademicDropdownField(
                                  label: 'المجموعة الدراسية',
                                  selectedValue: formState.selectedGroupId,
                                  options: [
                                    (id: '', title: 'غير محددة'),
                                    ...filteredGroups.map(
                                      (g) => (id: g.id, title: g.nameAr),
                                    ),
                                  ],
                                  onOptionSelected:
                                      widget.controller.onGroupSelected,
                                ),
                              ],
                              const SizedBox(height: 14),
                              AcademicDropdownField(
                                label: 'السنة الدراسية',
                                selectedValue:
                                    formState.selectedAcademicYear.wireName,
                                options: AcademicYear.selectableStudentYears
                                    .map(
                                      (y) => (
                                        id: y.wireName,
                                        title: y.arabicLabel,
                                      ),
                                    )
                                    .toList(),
                                onOptionSelected: (raw) => widget.controller
                                    .onAcademicYearSelected(
                                  AcademicYear.fromRaw(raw),
                                ),
                              ),
                              if (formState.errorMessage != null &&
                                  formState.errorMessage!
                                      .trim()
                                      .isNotEmpty) ...[
                                const SizedBox(height: 14),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.statusRejectedBg,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    formState.errorMessage!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: AppColors.statusRejectedFg,
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  if (widget.showCancelButton) ...[
                                    Expanded(
                                      child: SizedBox(
                                        height: 52,
                                        child: OutlinedButton(
                                          onPressed: widget.onCancel,
                                          child: const Text('إلغاء'),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                  ],
                                  Expanded(
                                    child: SizedBox(
                                      height: 52,
                                      child: ElevatedButton.icon(
                                        key: const Key(
                                          'submit_enrollment_button',
                                        ),
                                        onPressed: (formState.isSubmitting ||
                                                formState.isClaimingRoster)
                                            ? null
                                            : widget.controller.submitEnrollment,
                                        icon: formState.isSubmitting
                                            ? const SizedBox(
                                                width: 20,
                                                height: 20,
                                                child:
                                                    CircularProgressIndicator(
                                                  color: Colors.white,
                                                  strokeWidth: 2,
                                                ),
                                              )
                                            : const Icon(Icons.school_rounded),
                                        label: const Text('إرسال طلب الاعتماد'),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
