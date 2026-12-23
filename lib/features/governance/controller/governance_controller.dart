import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/notification_and_audit_models.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../../../core/mvc/ui_state.dart';
import '../../../core/spreadsheet/spreadsheet_parser.dart';
import '../model/governance_model.dart';
import '../model/student_roster_import_analyzer.dart';

class GovernanceController extends BaseController {
  GovernanceController({
    required UserProfile initialProfile,
    required String initialDeptId,
    required this.governanceModel,
    required this.onFeedback,
  })  : _profile = initialProfile,
        _selectedDeptId = initialDeptId {
    _resubscribe();
  }

  final GovernanceModel governanceModel;
  final void Function(String message) onFeedback;

  UserProfile _profile;
  String _selectedDeptId;

  StreamSubscription<List<UserProfile>>? _usersSub;
  StreamSubscription<List<StudentRosterEntry>>? _rosterSub;
  StreamSubscription<List<AffiliationChangeRequest>>? _requestsSub;
  StreamSubscription<List<ImportBatchRecord>>? _batchesSub;
  StreamSubscription<List<AuditLogEntry>>? _auditSub;

  UiState<List<UserProfile>> _usersState =
      const UiLoading<List<UserProfile>>();
  UiState<List<UserProfile>> get usersState => _usersState;

  UiState<List<StudentRosterEntry>> _rosterState =
      const UiSuccess<List<StudentRosterEntry>>([]);
  UiState<List<StudentRosterEntry>> get rosterState => _rosterState;

  UiState<List<AffiliationChangeRequest>> _requestsState =
      const UiSuccess<List<AffiliationChangeRequest>>([]);
  UiState<List<AffiliationChangeRequest>> get requestsState => _requestsState;

  UiState<List<ImportBatchRecord>> _batchesState =
      const UiSuccess<List<ImportBatchRecord>>([]);
  UiState<List<ImportBatchRecord>> get batchesState => _batchesState;

  UiState<List<AuditLogEntry>> _auditState =
      const UiLoading<List<AuditLogEntry>>();
  UiState<List<AuditLogEntry>> get auditState => _auditState;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  StudentImportUiState _importState = const StudentImportUiState();
  StudentImportUiState get importState => _importState;

  String get selectedDeptId => _selectedDeptId;

  void updateScope(UserProfile profile, String selectedDeptId) {
    final changed = profile.uid != _profile.uid ||
        profile.role != _profile.role ||
        selectedDeptId != _selectedDeptId;
    _profile = profile;
    _selectedDeptId = selectedDeptId;
    if (changed) _resubscribe();
  }

  String resolveStaffDeptId(List<Department> departments) {
    if (_profile.isSystemAdmin) {
      if (_selectedDeptId.trim().isNotEmpty) return _selectedDeptId;
      return departments.isNotEmpty ? departments.first.id : '';
    }
    if (_profile.assignedDepartmentIds.contains(_selectedDeptId)) {
      return _selectedDeptId;
    }
    return _profile.assignedDepartmentIds.isNotEmpty
        ? _profile.assignedDepartmentIds.first
        : '';
  }

  static int _verificationRank(VerificationStatus s) => switch (s) {
        VerificationStatus.pending => 0,
        VerificationStatus.approved => 1,
        VerificationStatus.suspended => 2,
        VerificationStatus.rejected => 3,
      };

  void _resubscribe() {
    _usersSub?.cancel();
    _rosterSub?.cancel();
    _requestsSub?.cancel();
    _batchesSub?.cancel();
    _auditSub?.cancel();

    final isAdmin = _profile.isSystemAdmin;
    final isStaff = _profile.isDepartmentHead || _profile.isDean;

    final String staffDept =
        _profile.assignedDepartmentIds.contains(_selectedDeptId)
            ? _selectedDeptId
            : (_profile.assignedDepartmentIds.isNotEmpty
                ? _profile.assignedDepartmentIds.first
                : '');

    if (!isAdmin && !isStaff) {
      _usersState = const UiSuccess<List<UserProfile>>([]);
      _rosterState = const UiSuccess<List<StudentRosterEntry>>([]);
      _requestsState = const UiSuccess<List<AffiliationChangeRequest>>([]);
      _batchesState = const UiSuccess<List<ImportBatchRecord>>([]);
      _auditState = const UiSuccess<List<AuditLogEntry>>([]);
      safeNotifyListeners();
      return;
    }

    final usersStream = isAdmin
        ? governanceModel.observeAllUsers()
        : (staffDept.isEmpty
            ? Stream.value(const <UserProfile>[])
            : governanceModel.observeDepartmentUsers(staffDept));

    final rosterStream = isAdmin
        ? governanceModel.observeAllRoster()
        : (staffDept.isEmpty
            ? Stream.value(const <StudentRosterEntry>[])
            : governanceModel.observeDepartmentRoster(staffDept));

    final requestsStream = isAdmin
        ? governanceModel.observeAffiliationChangeRequests(null)
        : (staffDept.isEmpty
            ? Stream.value(const <AffiliationChangeRequest>[])
            : governanceModel.observeAffiliationChangeRequests(staffDept));

    final batchesStream = isAdmin
        ? governanceModel.observeImportBatches(null)
        : (staffDept.isEmpty
            ? Stream.value(const <ImportBatchRecord>[])
            : governanceModel.observeImportBatches(staffDept));

    final auditStream = isAdmin
        ? governanceModel.observeAuditLogs(null)
        : (staffDept.isEmpty
            ? Stream.value(const <AuditLogEntry>[])
            : governanceModel.observeAuditLogs(staffDept));

    _usersSub = usersStream.listen(
      (list) {
        final sorted = List<UserProfile>.from(list)
          ..sort((a, b) {
            final r = _verificationRank(a.verificationStatus)
                .compareTo(_verificationRank(b.verificationStatus));
            if (r != 0) return r;
            return a.displayName.compareTo(b.displayName);
          });
        _usersState = UiSuccess<List<UserProfile>>(sorted);
        safeNotifyListeners();
      },
      onError: (Object err) {
        debugPrint('GovernanceController users error: $err');
        _usersState =
            const UiError<List<UserProfile>>('تعذر تحميل قائمة المستخدمين.');
        safeNotifyListeners();
      },
    );

    _rosterSub = rosterStream.listen(
      (list) {
        _rosterState = UiSuccess<List<StudentRosterEntry>>(list);
        safeNotifyListeners();
      },
      onError: (Object err) {
        debugPrint('GovernanceController roster error: $err');
        _rosterState = const UiError<List<StudentRosterEntry>>(
          'تعذر تحميل كشف الطلاب المعتمد.',
        );
        safeNotifyListeners();
      },
    );

    _requestsSub = requestsStream.listen(
      (list) {
        _requestsState = UiSuccess<List<AffiliationChangeRequest>>(list);
        safeNotifyListeners();
      },
      onError: (Object err) {
        debugPrint('GovernanceController requests error: $err');
        _requestsState = const UiError<List<AffiliationChangeRequest>>(
          'تعذر تحميل طلبات تعديل الانتساب.',
        );
        safeNotifyListeners();
      },
    );

    _batchesSub = batchesStream.listen(
      (list) {
        _batchesState = UiSuccess<List<ImportBatchRecord>>(list);
        safeNotifyListeners();
      },
      onError: (Object err) {
        debugPrint('GovernanceController batches error: $err');
        _batchesState = const UiError<List<ImportBatchRecord>>(
          'تعذر تحميل سجل دفعات الاستيراد.',
        );
        safeNotifyListeners();
      },
    );

    _auditSub = auditStream.listen(
      (list) {
        _auditState = UiSuccess<List<AuditLogEntry>>(list);
        safeNotifyListeners();
      },
      onError: (Object err) {
        debugPrint('GovernanceController audit error: $err');
        _auditState =
            const UiError<List<AuditLogEntry>>('تعذر تحميل سجل التدقيق.');
        safeNotifyListeners();
      },
    );
  }

  static String _cleanError(Object e) => e
      .toString()
      .replaceFirst('Bad state: ', '')
      .replaceFirst('Invalid argument(s): ', '');

  Future<bool> reviewStudent({
    required UserProfile student,
    required VerificationStatus newStatus,
    String reason = '',
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await governanceModel.reviewStudentWithPolicy(
        actor: _profile,
        student: student,
        newStatus: newStatus,
        reason: reason,
      );
      onFeedback(
        'تم تحديث حالة ${student.displayName} إلى ${newStatus.arabicLabel}',
      );
      return true;
    } catch (e) {
      onFeedback(_cleanError(e));
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<bool> assignRole({
    required UserProfile targetUser,
    required UserRole role,
    required VerificationStatus status,
    required List<String> deptIds,
    bool canManageDepartmentHeads = false,
    List<String> assignedCourseCodes = const [],
    bool canApproveStudents = false,
    bool canManageContentAndSchedules = false,
    int delegationExpiresAtMillis = 0,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await governanceModel.assignRoleWithPolicy(
        actor: _profile,
        targetUser: targetUser,
        newRole: role,
        newStatus: status,
        assignedDepartmentIds: deptIds,
        canManageDepartmentHeads: canManageDepartmentHeads,
        assignedCourseCodes: assignedCourseCodes,
        canApproveStudents: canApproveStudents,
        canManageContentAndSchedules: canManageContentAndSchedules,
        delegationExpiresAtMillis: delegationExpiresAtMillis,
      );
      onFeedback('تم تحديث صلاحية ${targetUser.displayName}');
      return true;
    } catch (e) {
      onFeedback(_cleanError(e));
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<bool> saveDepartment({
    required String collegeId,
    required String nameAr,
    required String code,
    int sortOrder = 0,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await governanceModel.saveDepartment(
        actor: _profile,
        department: Department(
          id: '',
          collegeId: collegeId,
          nameAr: nameAr.trim(),
          code: code.trim().toUpperCase(),
          sortOrder: sortOrder,
        ),
      );
      onFeedback('تمت إضافة القسم إلى الهيكل الأكاديمي');
      return true;
    } catch (e) {
      onFeedback(_cleanError(e));
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<bool> saveMajor({
    required String collegeId,
    required String departmentId,
    required String nameAr,
    int sortOrder = 0,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await governanceModel.saveMajor(
        actor: _profile,
        major: Major(
          id: '',
          collegeId: collegeId,
          departmentId: departmentId,
          nameAr: nameAr.trim(),
          sortOrder: sortOrder,
        ),
      );
      onFeedback('تمت إضافة التخصص بنجاح');
      return true;
    } catch (e) {
      onFeedback(_cleanError(e));
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<bool> saveStudyGroup({
    required String collegeId,
    required String departmentId,
    String majorId = '',
    required String nameAr,
    required String code,
    int sortOrder = 0,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await governanceModel.saveStudyGroup(
        actor: _profile,
        studyGroup: StudyGroup(
          id: '',
          collegeId: collegeId,
          departmentId: departmentId,
          majorId: majorId,
          nameAr: nameAr.trim(),
          code: code.trim().toUpperCase(),
          sortOrder: sortOrder,
        ),
      );
      onFeedback('تمت إضافة المجموعة الدراسية بنجاح');
      return true;
    } catch (e) {
      onFeedback(_cleanError(e));
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<bool> reviewAffiliationChangeRequest({
    required AffiliationChangeRequest request,
    required AffiliationRequestStatus decision,
    required String reviewNote,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await governanceModel.reviewAffiliationChangeRequest(
        actor: _profile,
        request: request,
        decision: decision,
        reviewNote: reviewNote,
      );
      onFeedback(
        decision == AffiliationRequestStatus.approved
            ? 'تم اعتماد طلب تعديل انتساب ${request.studentName}'
            : 'تم رفض طلب تعديل انتساب ${request.studentName}',
      );
      return true;
    } catch (e) {
      onFeedback(_cleanError(e));
      return false;
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> pickAndLoadStudentImportFile({
    required String departmentId,
    required List<Department> departments,
    required List<Major> majors,
    required List<StudyGroup> studyGroups,
  }) async {
    if (!_profile.canManageDepartment(departmentId)) {
      _importState = StudentImportUiState(
        parseError: 'ليست لديك صلاحية استيراد كشوف طلاب هذا القسم.',
      );
      safeNotifyListeners();
      return;
    }
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'csv', 'tsv'],
      );
      if (files.isEmpty) return;
      final picked = files.first;
      final path = picked.path;
      if (path == null || path.isEmpty) {
        onFeedback('تعذر قراءة مسار الملف المختار.');
        return;
      }
      final bytes = await File(path).readAsBytes();
      await loadStudentImportBytes(
        fileName: picked.name,
        bytes: bytes,
        departmentId: departmentId,
        departments: departments,
        majors: majors,
        studyGroups: studyGroups,
      );
    } catch (e) {
      _importState = StudentImportUiState(
        parseError: 'تعذر فتح الملف: $e',
      );
      safeNotifyListeners();
    }
  }

  Future<void> loadStudentImportBytes({
    required String fileName,
    required Uint8List bytes,
    required String departmentId,
    required List<Department> departments,
    required List<Major> majors,
    required List<StudyGroup> studyGroups,
  }) async {
    if (!_profile.canManageDepartment(departmentId)) {
      _importState = const StudentImportUiState(
        parseError: 'ليست لديك صلاحية استيراد كشوف طلاب هذا القسم.',
      );
      safeNotifyListeners();
      return;
    }
    _importState = _importState.copyWith(
      isParsing: true,
      clearParseError: true,
      clearCommitResult: true,
    );
    safeNotifyListeners();
    try {
      final parsed = SpreadsheetParser.parse(fileName, bytes);
      final r = _rosterState;
      final existing = r is UiSuccess<List<StudentRosterEntry>>
          ? r.data
          : const <StudentRosterEntry>[];
      final analysis = StudentRosterImportAnalyzer.analyze(
        spreadsheet: parsed,
        actor: _profile,
        authorizedDepartmentId: departmentId,
        departments: departments,
        majors: majors,
        groups: studyGroups,
        existingRoster: existing,
      );
      _importState = StudentImportUiState(
        isParsing: false,
        analysis: analysis,
      );
    } catch (e) {
      _importState = StudentImportUiState(
        isParsing: false,
        parseError: _cleanError(e),
      );
    }
    safeNotifyListeners();
  }

  Future<bool> commitStudentImport(String departmentId) async {
    final analysis = _importState.analysis;
    if (analysis == null) return false;
    _importState = _importState.copyWith(
      isCommitting: true,
      clearParseError: true,
    );
    safeNotifyListeners();
    try {
      final res = await governanceModel.commitStudentRosterImport(
        actor: _profile,
        authorizedDepartmentId: departmentId,
        preview: analysis,
      );
      _importState = StudentImportUiState(
        isCommitting: false,
        commitResult: res,
      );
      onFeedback(
        'تم اعتماد استيراد ${res.batchOutcome.createdCount} طالبًا بنجاح',
      );
      safeNotifyListeners();
      return true;
    } catch (e) {
      _importState = _importState.copyWith(
        isCommitting: false,
        parseError: _cleanError(e),
      );
      onFeedback(_cleanError(e));
      safeNotifyListeners();
      return false;
    }
  }

  void clearStudentImportPreview() {
    _importState = const StudentImportUiState();
    safeNotifyListeners();
  }

  @override
  void dispose() {
    _usersSub?.cancel();
    _rosterSub?.cancel();
    _requestsSub?.cancel();
    _batchesSub?.cancel();
    _auditSub?.cancel();
    super.dispose();
  }
}
