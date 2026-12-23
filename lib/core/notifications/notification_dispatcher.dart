import '../model/academic_enums.dart';
import '../model/roster_and_import_models.dart';

/// Interface implemented by `features/notifications` for dispatching notifications.
/// Ported from Kotlin `core/notifications/NotificationDispatcher.kt`.
abstract interface class NotificationDispatcher {
  Future<String> createTargetedNotification({
    required String postId,
    required String title,
    required String body,
    required PostCategory category,
    required String departmentId,
    required String majorId,
    required String groupId,
    required AcademicYear academicYear,
    required String createdByUid,
    AcademicPostScope scope = AcademicPostScope.department,
  });

  Future<void> recordNotificationDispatchLog(NotificationDispatchLog log);
}
