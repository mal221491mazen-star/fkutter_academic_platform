import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../model/profile_model.dart';

class ProfileController extends BaseController {
  ProfileController({
    required UserProfile initialProfile,
    required this.profileModel,
    required this.onFeedback,
  }) : _profile = initialProfile {
    _resubscribe();
  }

  final ProfileModel profileModel;
  final void Function(String message) onFeedback;

  UserProfile _profile;
  StreamSubscription<List<AffiliationChangeRequest>>? _requestsSub;

  bool _isBusy = false;
  bool get isBusy => _isBusy;

  List<AffiliationChangeRequest> _myRequests = const [];
  List<AffiliationChangeRequest> get myRequests => _myRequests;

  void updateProfile(UserProfile profile) {
    final changed = profile.uid != _profile.uid || profile.role != _profile.role;
    _profile = profile;
    if (changed) _resubscribe();
  }

  void _resubscribe() {
    _requestsSub?.cancel();
    if (_profile.isStaff || _profile.isFacultyMember) {
      _myRequests = const [];
      safeNotifyListeners();
      return;
    }
    _requestsSub = profileModel
        .observeMyAffiliationChangeRequests(_profile.uid)
        .listen(
      (list) {
        _myRequests = list;
        safeNotifyListeners();
      },
      onError: (Object e) {
        debugPrint('ProfileController requests error: $e');
        _myRequests = const [];
        safeNotifyListeners();
      },
    );
  }

  Future<void> toggleNotificationsEnabled(bool enabled) async {
    try {
      await profileModel.updateNotificationsEnabled(_profile.uid, enabled);
      onFeedback(
        enabled ? 'تم تفعيل استلام تنبيهات القسم' : 'تم إيقاف تنبيهات القسم',
      );
    } catch (e) {
      onFeedback(e.toString().replaceFirst('Bad state: ', ''));
    }
  }

  Future<void> submitAffiliationChangeRequest({
    required String requestedStudentNumber,
    required String requestedCollegeId,
    required String requestedDepartmentId,
    required String requestedMajorId,
    required String requestedGroupId,
    required AcademicYear requestedAcademicYear,
    required String reason,
    required VoidCallback onSubmitted,
  }) async {
    _isBusy = true;
    safeNotifyListeners();
    try {
      await profileModel.submitAffiliationChangeRequest(
        actor: _profile,
        requestedStudentNumber: requestedStudentNumber,
        requestedCollegeId: requestedCollegeId,
        requestedDepartmentId: requestedDepartmentId,
        requestedMajorId: requestedMajorId,
        requestedGroupId: requestedGroupId,
        requestedAcademicYear: requestedAcademicYear,
        reason: reason,
      );
      onFeedback('تم إرسال طلب تعديل الانتساب للمراجعة الإدارية');
      onSubmitted();
    } catch (e) {
      final msg = e is ArgumentError
          ? (e.message?.toString() ?? 'تعذر إرسال طلب تعديل الانتساب')
          : e.toString().replaceFirst('Bad state: ', '');
      onFeedback(msg);
    } finally {
      _isBusy = false;
      safeNotifyListeners();
    }
  }

  Future<void> signOut() => profileModel.signOut(uid: _profile.uid);

  @override
  void dispose() {
    _requestsSub?.cancel();
    super.dispose();
  }
}
