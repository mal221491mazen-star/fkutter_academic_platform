import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/model/notification_and_audit_models.dart';
import '../../../core/model/roster_and_import_models.dart';
import '../../../core/model/user_profile.dart';
import '../../../core/mvc/base_controller.dart';
import '../../../core/mvc/ui_state.dart';
import '../model/notifications_model.dart';

class NotificationsController extends BaseController {
  NotificationsController({
    required UserProfile initialProfile,
    required String initialDeptId,
    required this.notificationsModel,
    required this.onFeedback,
  })  : _profile = initialProfile,
        _selectedDeptId = initialDeptId {
    _resubscribe();
  }

  final NotificationsModel notificationsModel;
  final void Function(String message) onFeedback;

  UserProfile _profile;
  String _selectedDeptId;

  StreamSubscription<List<TargetedNotification>>? _notifSub;
  StreamSubscription<List<NotificationDispatchLog>>? _dispatchSub;

  UiState<List<TargetedNotification>> _notificationsState =
      const UiLoading<List<TargetedNotification>>();
  UiState<List<TargetedNotification>> get notificationsState =>
      _notificationsState;

  UiState<List<NotificationDispatchLog>> _dispatchesState =
      const UiLoading<List<NotificationDispatchLog>>();
  UiState<List<NotificationDispatchLog>> get dispatchesState =>
      _dispatchesState;

  int get unreadCount {
    final s = _notificationsState;
    if (s is UiSuccess<List<TargetedNotification>>) {
      return s.data.where((n) => !n.isRead).length;
    }
    return 0;
  }

  void updateScope(UserProfile profile, String selectedDeptId) {
    final changed = profile.uid != _profile.uid ||
        profile.role != _profile.role ||
        profile.departmentId != _profile.departmentId ||
        profile.majorId != _profile.majorId ||
        profile.groupId != _profile.groupId ||
        profile.academicYear != _profile.academicYear ||
        selectedDeptId != _selectedDeptId;
    _profile = profile;
    _selectedDeptId = selectedDeptId;
    if (changed) _resubscribe();
  }

  String _resolveStaffDeptId() {
    if (_profile.assignedDepartmentIds.contains(_selectedDeptId)) {
      return _selectedDeptId;
    }
    return _profile.assignedDepartmentIds.isNotEmpty
        ? _profile.assignedDepartmentIds.first
        : '';
  }

  void _resubscribe() {
    _notifSub?.cancel();
    _dispatchSub?.cancel();

    final Stream<List<TargetedNotification>> notifStream;
    if (_profile.isSystemAdmin) {
      notifStream = notificationsModel.observeAllNotifications();
    } else if (_profile.isDepartmentHead ||
        _profile.isDean ||
        _profile.isFacultyMember) {
      final dept = _resolveStaffDeptId();
      notifStream = dept.isEmpty
          ? Stream.value(const [])
          : notificationsModel.observeDepartmentNotifications(dept);
    } else {
      notifStream = notificationsModel.observeNotificationsForStudent(_profile);
    }

    _notifSub = notifStream.listen(
      (list) {
        _notificationsState = UiSuccess<List<TargetedNotification>>(list);
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('NotificationsController error: $error');
        _notificationsState = UiError<List<TargetedNotification>>(
          'تعذر تحميل التنبيهات.',
        );
        safeNotifyListeners();
      },
    );

    final Stream<List<NotificationDispatchLog>> dispatchStream;
    if (_profile.isSystemAdmin) {
      dispatchStream = notificationsModel.observeNotificationDispatches(null);
    } else if (_profile.isDepartmentHead || _profile.isDean) {
      final dept = _resolveStaffDeptId();
      dispatchStream = dept.isEmpty
          ? Stream.value(const [])
          : notificationsModel.observeNotificationDispatches(dept);
    } else {
      dispatchStream = Stream.value(const []);
    }

    _dispatchSub = dispatchStream.listen(
      (list) {
        _dispatchesState = UiSuccess<List<NotificationDispatchLog>>(list);
        safeNotifyListeners();
      },
      onError: (Object error) {
        debugPrint('NotificationsController dispatch error: $error');
        _dispatchesState = UiError<List<NotificationDispatchLog>>(
          'تعذر تحميل تقارير الإشعارات.',
        );
        safeNotifyListeners();
      },
    );
  }

  Future<void> markNotificationRead(String notificationId) async {
    if (notificationId.trim().isEmpty) return;
    try {
      await notificationsModel.markNotificationRead(
        _profile.uid,
        notificationId,
      );
    } catch (e) {
      debugPrint('markNotificationRead error: $e');
    }
  }

  Future<void> markAllNotificationsRead(
    List<TargetedNotification> notifications,
  ) async {
    final unread = notifications.where((n) => !n.isRead).toList();
    if (unread.isEmpty) return;
    var failed = 0;
    for (final item in unread) {
      try {
        await notificationsModel.markNotificationRead(_profile.uid, item.id);
      } catch (_) {
        failed++;
      }
    }
    onFeedback(
      failed == 0
          ? 'تم تحديد جميع التنبيهات كمقروءة'
          : 'تعذر تحديد $failed تنبيهات كمقروءة',
    );
  }

  @override
  void dispose() {
    _notifSub?.cancel();
    _dispatchSub?.cancel();
    super.dispose();
  }
}
