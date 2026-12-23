import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/notifications/fcm_payload_helper.dart';
import 'academic_task.dart';

/// Persists 24-hour task reminder snapshots in `SharedPreferences` using
/// `TaskReminderSnapshotCodec`, ready to feed `flutter_local_notifications`
/// scheduled alarms on Android/iOS.
abstract final class TaskReminderService {
  static const String _enabledKey = 'task_24h_reminders_enabled';
  static const String _snapshotsKey = 'task_24h_reminder_snapshots';

  static Future<bool> isEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_enabledKey) ?? true;
  }

  static Future<void> setEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
  }

  static Future<List<TaskReminderItem>> syncSnapshots(
    List<AcademicTask> tasks, {
    required bool enabled,
    int? nowMillis,
  }) async {
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    final prefs = await SharedPreferences.getInstance();
    final items = tasks
        .map(
          (t) => TaskReminderItem(
            id: t.id,
            title: t.title,
            courseName: t.courseName,
            dueAtMillis: t.dueAtMillis,
            active: t.active,
            completed: t.completed,
          ),
        )
        .toList();
    final pruned = enabled
        ? TaskReminderSnapshotCodec.pruneActiveUpcoming(items, now)
        : const <TaskReminderItem>[];
    await prefs.setString(
      _snapshotsKey,
      TaskReminderSnapshotCodec.encode(pruned, now),
    );
    return pruned;
  }

  static Future<List<TaskReminderItem>> loadDueWithin24Hours({
    int? nowMillis,
  }) async {
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_enabledKey) ?? true)) return const [];
    final raw = prefs.getString(_snapshotsKey);
    final all = TaskReminderSnapshotCodec.decode(raw, now);
    return all
        .where(
          (item) =>
              item.dueAtMillis > now &&
              item.dueAtMillis <= now + TaskReminderSnapshotCodec.hours24Ms,
        )
        .toList();
  }
}
