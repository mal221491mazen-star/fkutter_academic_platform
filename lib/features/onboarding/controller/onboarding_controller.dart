import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/batch_commit_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../../../core/mvc/ui_state.dart';
import '../model/onboarding_model.dart';

@immutable
class EnrollmentFormState {
  const EnrollmentFormState({
    this.displayName = '',
    this.studentNumber = '',
    this.activationCode = '',
    this.selectedCollegeId = '',
    this.selectedDepartmentId = '',
    this.selectedMajorId = '',
    this.selectedGroupId = '',
    this.selectedAcademicYear = AcademicYear.year1,
    this.isSubmitting = false,
    this.isClaimingRoster = false,
    this.isEditingAffiliation = false,
    this.errorMessage,
    this.claimOutcomeMessage,
  });

  final String displayName;
  final String studentNumber;
  final String activationCode;
  final String selectedCollegeId;
  final String selectedDepartmentId;
  final String selectedMajorId;
  final String selectedGroupId;
  final AcademicYear selectedAcademicYear;
  final bool isSubmitting;
  final bool isClaimingRoster;
  final bool isEditingAffiliation;
  final String? errorMessage;
  final String? claimOutcomeMessage;

  EnrollmentFormState copyWith({
    String? displayName,
    String? studentNumber,
    String? activationCode,
    String? selectedCollegeId,
    String? selectedDepartmentId,
    String? selectedMajorId,
    String? selectedGroupId,
    AcademicYear? selectedAcademicYear,
    bool? isSubmitting,
    bool? isClaimingRoster,
    bool? isEditingAffiliation,
    String? errorMessage,
    bool clearError = false,
    String? claimOutcomeMessage,
    bool clearClaimMessage = false,
  }) =>
      EnrollmentFormState(
        displayName: displayName ?? this.displayName,
        studentNumber: studentNumber ?? this.studentNumber,
        activationCode: activationCode ?? this.activationCode,
        selectedCollegeId: selectedCollegeId ?? this.selectedCollegeId,
        selectedDepartmentId: selectedDepartmentId ?? this.selectedDepartmentId,
        selectedMajorId: selectedMajorId ?? this.selectedMajorId,
        selectedGroupId: selectedGroupId ?? this.selectedGroupId,
        selectedAcademicYear: selectedAcademicYear ?? this.selectedAcademicYear,
        isSubmitting: isSubmitting ?? this.isSubmitting,
        isClaimingRoster: isClaimingRoster ?? this.isClaimingRoster,
        isEditingAffiliation: isEditingAffiliation ?? this.isEditingAffiliation,
        errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
        claimOutcomeMessage: clearClaimMessage
            ? null
            : (claimOutcomeMessage ?? this.claimOutcomeMessage),
      );
}

class OnboardingController extends BaseController {
  OnboardingController({
    required this.session,
    required this.model,
  }) {
    _formState = EnrollmentFormState(displayName: session.displayName);
    _gateSub = model.observeEnrollmentGate(session.uid).listen(
      (data) {
        _gateState = UiSuccess<EnrollmentCatalogData>(data);
        safeNotifyListeners();
      },
      onError: (Object error) {
        _gateState = UiError<EnrollmentCatalogData>(error.toString());
        safeNotifyListeners();
      },
    );
    unawaited(
      model.bootstrapAcademicDataIfEligible(session).catchError((Object e) {
        debugPrint('OnboardingController bootstrap error: $e');
      }),
    );
  }

  final AuthUserSession session;
  final OnboardingModel model;

  StreamSubscription<EnrollmentCatalogData>? _gateSub;

  UiState<EnrollmentCatalogData> _gateState =
      const UiLoading<EnrollmentCatalogData>();
  UiState<EnrollmentCatalogData> get gateState => _gateState;

  late EnrollmentFormState _formState;
  EnrollmentFormState get formState => _formState;

  void prefillFromExisting({
    required UserProfile? profile,
    required List<College> colleges,
    required List<Department> departments,
    required List<Major> majors,
    List<StudyGroup> studyGroups = const [],
  }) {
    final current = _formState;
    final collegeId = current.selectedCollegeId.trim().isNotEmpty
        ? current.selectedCollegeId
        : (profile != null && profile.collegeId.trim().isNotEmpty
            ? profile.collegeId
            : (colleges.isNotEmpty ? colleges.first.id : ''));
    final deptCandidates =
        departments.where((d) => d.collegeId == collegeId).toList();
    final departmentId = deptCandidates.any(
      (d) => d.id == current.selectedDepartmentId,
    )
        ? current.selectedDepartmentId
        : (profile != null &&
                deptCandidates.any((d) => d.id == profile.departmentId)
            ? profile.departmentId
            : (deptCandidates.isNotEmpty ? deptCandidates.first.id : ''));
    final majorCandidates =
        majors.where((m) => m.departmentId == departmentId).toList();
    final majorId = majorCandidates.any((m) => m.id == current.selectedMajorId)
        ? current.selectedMajorId
        : (profile != null && majorCandidates.any((m) => m.id == profile.majorId)
            ? profile.majorId
            : (majorCandidates.isNotEmpty ? majorCandidates.first.id : ''));
    final groupCandidates = studyGroups
        .where(
          (g) =>
              g.departmentId == departmentId &&
              (g.majorId.trim().isEmpty || g.majorId == majorId),
        )
        .toList();
    final groupId = groupCandidates.any((g) => g.id == current.selectedGroupId)
        ? current.selectedGroupId
        : (profile != null && groupCandidates.any((g) => g.id == profile.groupId)
            ? profile.groupId
            : (groupCandidates.isNotEmpty ? groupCandidates.first.id : ''));

    final resolvedName = (current.displayName.trim().isEmpty ||
            current.displayName == session.displayName)
        ? ((profile != null && profile.displayName.trim().isNotEmpty)
            ? profile.displayName
            : session.displayName)
        : current.displayName;
    final resolvedStudentNo = current.studentNumber.trim().isNotEmpty
        ? current.studentNumber
        : (profile?.studentNumber ?? '');
    final resolvedYear = (profile != null &&
            profile.academicYear != AcademicYear.all &&
            !current.isEditingAffiliation)
        ? profile.academicYear
        : current.selectedAcademicYear;

    _formState = current.copyWith(
      displayName: resolvedName,
      studentNumber: resolvedStudentNo,
      selectedCollegeId: collegeId,
      selectedDepartmentId: departmentId,
      selectedMajorId: majorId,
      selectedGroupId: groupId,
      selectedAcademicYear: resolvedYear,
    );
    safeNotifyListeners();
  }

  void onDisplayNameChanged(String value) {
    _formState = _formState.copyWith(displayName: value, clearError: true);
    safeNotifyListeners();
  }

  void onStudentNumberChanged(String value) {
    _formState = _formState.copyWith(
      studentNumber: value,
      clearError: true,
      clearClaimMessage: true,
    );
    safeNotifyListeners();
  }

  void onActivationCodeChanged(String value) {
    _formState = _formState.copyWith(
      activationCode: value,
      clearError: true,
      clearClaimMessage: true,
    );
    safeNotifyListeners();
  }

  void onCollegeSelected(
    String collegeId,
    List<Department> departments,
    List<Major> majors,
    List<StudyGroup> studyGroups,
  ) {
    final nextDepts =
        departments.where((d) => d.collegeId == collegeId).toList();
    final nextDeptId = nextDepts.isNotEmpty ? nextDepts.first.id : '';
    final nextMajors =
        majors.where((m) => m.departmentId == nextDeptId).toList();
    final nextMajorId = nextMajors.isNotEmpty ? nextMajors.first.id : '';
    final nextGroupId = studyGroups
            .where(
              (g) =>
                  g.departmentId == nextDeptId &&
                  (g.majorId.trim().isEmpty || g.majorId == nextMajorId),
            )
            .map((g) => g.id)
            .firstOrNull ??
        '';
    _formState = _formState.copyWith(
      selectedCollegeId: collegeId,
      selectedDepartmentId: nextDeptId,
      selectedMajorId: nextMajorId,
      selectedGroupId: nextGroupId,
      clearError: true,
    );
    safeNotifyListeners();
  }

  void onDepartmentSelected(
    String departmentId,
    List<Major> majors,
    List<StudyGroup> studyGroups,
  ) {
    final nextMajors =
        majors.where((m) => m.departmentId == departmentId).toList();
    final nextMajorId = nextMajors.isNotEmpty ? nextMajors.first.id : '';
    final nextGroupId = studyGroups
            .where(
              (g) =>
                  g.departmentId == departmentId &&
                  (g.majorId.trim().isEmpty || g.majorId == nextMajorId),
            )
            .map((g) => g.id)
            .firstOrNull ??
        '';
    _formState = _formState.copyWith(
      selectedDepartmentId: departmentId,
      selectedMajorId: nextMajorId,
      selectedGroupId: nextGroupId,
      clearError: true,
    );
    safeNotifyListeners();
  }

  void onMajorSelected(String majorId, List<StudyGroup> studyGroups) {
    final deptId = _formState.selectedDepartmentId;
    final nextGroupId = studyGroups
            .where(
              (g) =>
                  g.departmentId == deptId &&
                  (g.majorId.trim().isEmpty || g.majorId == majorId),
            )
            .map((g) => g.id)
            .firstOrNull ??
        '';
    _formState = _formState.copyWith(
      selectedMajorId: majorId,
      selectedGroupId: nextGroupId,
      clearError: true,
    );
    safeNotifyListeners();
  }

  void onGroupSelected(String groupId) {
    _formState = _formState.copyWith(selectedGroupId: groupId, clearError: true);
    safeNotifyListeners();
  }

  void onAcademicYearSelected(AcademicYear year) {
    _formState =
        _formState.copyWith(selectedAcademicYear: year, clearError: true);
    safeNotifyListeners();
  }

  void startEditingAffiliation() {
    _formState =
        _formState.copyWith(isEditingAffiliation: true, clearError: true);
    safeNotifyListeners();
  }

  void cancelEditingAffiliation() {
    _formState =
        _formState.copyWith(isEditingAffiliation: false, clearError: true);
    safeNotifyListeners();
  }

  Future<void> claimWithStudentNumberAndSecondFactor() async {
    final state = _formState;
    _formState = state.copyWith(
      isClaimingRoster: true,
      clearError: true,
      clearClaimMessage: true,
    );
    safeNotifyListeners();
    try {
      final outcome = await model.claimStudentRoster(
        session: session,
        displayName: state.displayName,
        studentNumber: state.studentNumber,
        activationCode: state.activationCode.trim().isEmpty
            ? null
            : state.activationCode,
      );
      switch (outcome) {
        case RosterBoundSuccess(:final rosterEntry):
          _formState = _formState.copyWith(
            isClaimingRoster: false,
            isEditingAffiliation: false,
            displayName: rosterEntry.fullName.trim().isNotEmpty
                ? rosterEntry.fullName
                : _formState.displayName,
            selectedCollegeId: rosterEntry.collegeId.trim().isNotEmpty
                ? rosterEntry.collegeId
                : _formState.selectedCollegeId,
            selectedDepartmentId: rosterEntry.departmentId.trim().isNotEmpty
                ? rosterEntry.departmentId
                : _formState.selectedDepartmentId,
            selectedMajorId: rosterEntry.majorId.trim().isNotEmpty
                ? rosterEntry.majorId
                : _formState.selectedMajorId,
            selectedGroupId: rosterEntry.groupId.trim().isNotEmpty
                ? rosterEntry.groupId
                : _formState.selectedGroupId,
            selectedAcademicYear: rosterEntry.academicYear != AcademicYear.all
                ? rosterEntry.academicYear
                : _formState.selectedAcademicYear,
            claimOutcomeMessage:
                'تم التحقق التلقائي وربط سجل الطالب (${rosterEntry.fullName}) بنجاح.',
          );
        case RosterConflictBlocked(:final reasonAr):
          _formState = _formState.copyWith(
            isClaimingRoster: false,
            errorMessage: reasonAr,
          );
        case RosterPendingManualReview(:final reasonAr):
          _formState = _formState.copyWith(
            isClaimingRoster: false,
            claimOutcomeMessage: reasonAr,
          );
      }
    } catch (e) {
      _formState = _formState.copyWith(
        isClaimingRoster: false,
        errorMessage: _friendlyMessage(e, 'تعذر التحقق التلقائي من الرقم الجامعي.'),
      );
    }
    safeNotifyListeners();
  }

  Future<void> submitEnrollment() async {
    final state = _formState;
    _formState = state.copyWith(isSubmitting: true, clearError: true);
    safeNotifyListeners();
    try {
      await model.submitEnrollment(
        session: session,
        displayName: state.displayName,
        studentNumber: state.studentNumber,
        collegeId: state.selectedCollegeId,
        departmentId: state.selectedDepartmentId,
        majorId: state.selectedMajorId,
        groupId: state.selectedGroupId,
        academicYear: state.selectedAcademicYear,
      );
      _formState = _formState.copyWith(
        isSubmitting: false,
        isEditingAffiliation: false,
      );
    } catch (e) {
      _formState = _formState.copyWith(
        isSubmitting: false,
        errorMessage: _friendlyMessage(e, 'تعذر حفظ طلب الانتساب الأكاديمي.'),
      );
    }
    safeNotifyListeners();
  }

  Future<void> signOut() => model.signOut();

  String _friendlyMessage(Object error, String fallback) {
    if (error is ArgumentError) {
      return (error.message?.toString() ?? fallback);
    }
    final text = error.toString().replaceFirst('Bad state: ', '');
    return text.trim().isEmpty ? fallback : text;
  }

  @override
  void dispose() {
    _gateSub?.cancel();
    super.dispose();
  }
}
