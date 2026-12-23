import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../model/portal_model.dart';

class PortalController extends BaseController {
  PortalController({
    required UserProfile initialProfile,
    required this.portalModel,
  })  : _profile = initialProfile,
        _selectedManagementDeptId = initialProfile.assignedDepartmentIds.isNotEmpty
            ? initialProfile.assignedDepartmentIds.first
            : initialProfile.departmentId {
    _subs.addAll([
      portalModel.observeUserProfile(initialProfile.uid).listen(
        (p) {
          _profile = p ?? initialProfile;
          safeNotifyListeners();
        },
        onError: (Object e) => debugPrint('PortalController profile error: $e'),
      ),
      portalModel.observeColleges().listen(
        (list) {
          _colleges = list;
          safeNotifyListeners();
        },
        onError: (Object e) => debugPrint('PortalController colleges error: $e'),
      ),
      portalModel.observeDepartments().listen(
        (list) {
          _departments = list;
          safeNotifyListeners();
        },
        onError: (Object e) => debugPrint('PortalController depts error: $e'),
      ),
      portalModel.observeMajors().listen(
        (list) {
          _majors = list;
          safeNotifyListeners();
        },
        onError: (Object e) => debugPrint('PortalController majors error: $e'),
      ),
      portalModel.observeStudyGroups().listen(
        (list) {
          _studyGroups = list;
          safeNotifyListeners();
        },
        onError: (Object e) => debugPrint('PortalController groups error: $e'),
      ),
    ]);
  }

  final PortalModel portalModel;
  final List<StreamSubscription<Object?>> _subs = [];

  UserProfile _profile;
  UserProfile get profile => _profile;

  String _selectedManagementDeptId;
  String get selectedManagementDeptId => _selectedManagementDeptId;

  String? _feedbackMessage;
  String? get feedbackMessage => _feedbackMessage;

  List<College> _colleges = const [];
  List<College> get colleges => _colleges;

  List<Department> _departments = const [];
  List<Department> get departments => _departments;

  List<Major> _majors = const [];
  List<Major> get majors => _majors;

  List<StudyGroup> _studyGroups = const [];
  List<StudyGroup> get studyGroups => _studyGroups;

  void selectManagementDepartment(String departmentId) {
    _selectedManagementDeptId = departmentId;
    safeNotifyListeners();
  }

  void showFeedback(String message) {
    _feedbackMessage = message;
    safeNotifyListeners();
  }

  void clearFeedback() {
    _feedbackMessage = null;
    safeNotifyListeners();
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }
}
