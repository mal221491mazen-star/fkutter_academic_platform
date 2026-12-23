import 'package:flutter/foundation.dart';

import '../model/academic_enums.dart';
import '../model/notification_and_audit_models.dart';
import '../spreadsheet/import_security_hasher.dart';

/// Pure-Dart helper for FCM token validation, deterministic document IDs,
/// and payload mapping matching `functions/index.js`.
/// Ported from Kotlin `core/notifications/FcmTokenModel.kt`.
abstract final class FcmPayloadHelper {
  static const int minTokenLength = 20;
  static const int maxTokenLength = 512;
  static const String platformAndroid = 'ANDROID';
  static const String platformIos = 'IOS';

  static const String extraNotificationId = 'extra_notification_id';
  static const String extraPostId = 'extra_post_id';
  static const String extraTaskId = 'extra_task_id';
  static const String extraOpenTab = 'extra_open_tab';

  static const String tabTasks = 'TASKS';
  static const String tabSchedule = 'SCHEDULE';
  static const String tabRegulations = 'REGULATIONS';

  static const String keyCategory = 'category';
  static const String keyDepartmentId = 'departmentId';
  static const String keyAudienceKey = 'audienceKey';
  static const String keyTitle = 'title';
  static const String keyBody = 'body';

  static bool isValidToken(String? token) {
    final clean = (token ?? '').trim();
    return clean.length >= minTokenLength &&
        clean.length <= maxTokenLength &&
        !RegExp(r'\s').hasMatch(clean);
  }

  /// Stable Firestore document ID (lowercase SHA-256 hex, 64 chars).
  static String tokenDocumentId(String token) {
    return ImportSecurityHasher.sha256Hex(token.trim());
  }

  static String? buildOpenTabForCategory(PostCategory category) {
    return switch (category) {
      PostCategory.task => tabTasks,
      PostCategory.schedule => tabSchedule,
      PostCategory.regulation => tabRegulations,
      _ => null,
    };
  }

  static Map<String, String> buildFcmDataPayload(
    TargetedNotification notification,
  ) {
    final map = <String, String>{
      extraNotificationId: notification.id,
      extraPostId: notification.postId,
      keyCategory: notification.category.wireName,
      keyDepartmentId: notification.departmentId,
      keyAudienceKey: notification.audienceKey,
      keyTitle: notification.title,
      keyBody: notification.body,
    };
    if (notification.category == PostCategory.task &&
        notification.postId.trim().isNotEmpty) {
      map[extraTaskId] = notification.postId;
    }
    final openTab = buildOpenTabForCategory(notification.category);
    if (openTab != null) {
      map[extraOpenTab] = openTab;
    }
    return map;
  }

  static TargetedNotification? parseNotificationData(
    Map<String, dynamic> data, {
    String? fallbackTitle,
    String? fallbackBody,
    String? fallbackId,
  }) {
    String str(String key) => (data[key]?.toString() ?? '').trim();

    final notifId = str(extraNotificationId).isNotEmpty
        ? str(extraNotificationId)
        : (fallbackId ?? '').trim();
    if (notifId.isEmpty) return null;

    final category = PostCategory.fromRaw(str(keyCategory));
    final postId = str(extraPostId).isNotEmpty
        ? str(extraPostId)
        : str(extraTaskId);

    final title = str(keyTitle).isNotEmpty
        ? str(keyTitle)
        : ((fallbackTitle ?? '').trim().isNotEmpty
            ? (fallbackTitle ?? '').trim()
            : category.arabicLabel);
    final body = str(keyBody).isNotEmpty
        ? str(keyBody)
        : ((fallbackBody ?? '').trim().isNotEmpty
            ? (fallbackBody ?? '').trim()
            : title);

    return TargetedNotification(
      id: notifId,
      postId: postId,
      title: title,
      body: body,
      category: category,
      departmentId: str(keyDepartmentId),
      audienceKey: str(keyAudienceKey),
      createdByUid: '',
      createdAtMillis: DateTime.now().millisecondsSinceEpoch,
      isRead: false,
    );
  }
}

@immutable
class TaskReminderItem {
  const TaskReminderItem({
    required this.id,
    required this.title,
    required this.courseName,
    required this.dueAtMillis,
    required this.active,
    required this.completed,
  });

  final String id;
  final String title;
  final String courseName;
  final int dueAtMillis;
  final bool active;
  final bool completed;
}

/// Pure-Dart snapshot codec for persisting scheduled 24h task reminders.
/// Ported verbatim from Kotlin `TaskReminderSnapshotCodec`.
abstract final class TaskReminderSnapshotCodec {
  static const String _recordSep = '\u001E';
  static const String _fieldSep = '\u001F';
  static const String _esc = r'\';
  static const int hours24Ms = 24 * 3600 * 1000;

  static String _escape(String raw) => raw
      .replaceAll(_esc, '$_esc$_esc')
      .replaceAll(_recordSep, '${_esc}R')
      .replaceAll(_fieldSep, '${_esc}F');

  static String _unescape(String raw) {
    final out = StringBuffer();
    var i = 0;
    while (i < raw.length) {
      final ch = raw[i];
      if (ch == _esc && i + 1 < raw.length) {
        switch (raw[i + 1]) {
          case _esc:
            out.write(_esc);
          case 'R':
            out.write(_recordSep);
          case 'F':
            out.write(_fieldSep);
          default:
            out.write(raw[i + 1]);
        }
        i += 2;
      } else {
        out.write(ch);
        i += 1;
      }
    }
    return out.toString();
  }

  static List<TaskReminderItem> pruneActiveUpcoming(
    List<TaskReminderItem> items,
    int nowMillis,
  ) {
    final seen = <String>{};
    final filtered = items.where((it) {
      if (it.id.trim().isEmpty ||
          !it.active ||
          it.completed ||
          it.dueAtMillis <= nowMillis) {
        return false;
      }
      return seen.add(it.id);
    }).toList()
      ..sort((a, b) => a.dueAtMillis.compareTo(b.dueAtMillis));
    return filtered.length > 100 ? filtered.sublist(0, 100) : filtered;
  }

  static String encode(List<TaskReminderItem> items, int nowMillis) {
    return pruneActiveUpcoming(items, nowMillis)
        .map(
          (item) => [
            _escape(item.id),
            _escape(item.title),
            _escape(item.courseName),
            item.dueAtMillis.toString(),
          ].join(_fieldSep),
        )
        .join(_recordSep);
  }

  static List<TaskReminderItem> decode(String? encoded, int nowMillis) {
    if (encoded == null || encoded.trim().isEmpty) return const [];
    final parsed = <TaskReminderItem>[];
    for (final record in encoded.split(_recordSep)) {
      if (record.isEmpty) continue;
      final parts = record.split(_fieldSep);
      if (parts.length != 4) continue;
      final due = int.tryParse(parts[3]);
      if (due == null) continue;
      final id = _unescape(parts[0]);
      if (id.trim().isEmpty) continue;
      parsed.add(
        TaskReminderItem(
          id: id,
          title: _unescape(parts[1]),
          courseName: _unescape(parts[2]),
          dueAtMillis: due,
          active: true,
          completed: false,
        ),
      );
    }
    return pruneActiveUpcoming(parsed, nowMillis);
  }
}
