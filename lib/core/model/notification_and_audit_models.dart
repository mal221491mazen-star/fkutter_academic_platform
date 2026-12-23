import 'package:flutter/foundation.dart';

import 'academic_enums.dart';

@immutable
class TargetedNotification {
  const TargetedNotification({
    required this.id,
    required this.postId,
    required this.title,
    required this.body,
    required this.category,
    required this.departmentId,
    this.groupId = '',
    required this.audienceKey,
    required this.createdByUid,
    required this.createdAtMillis,
    this.isRead = false,
  });

  final String id;
  final String postId;
  final String title;
  final String body;
  final PostCategory category;
  final String departmentId;
  final String groupId;
  final String audienceKey;
  final String createdByUid;
  final int createdAtMillis;
  final bool isRead;
}

@immutable
class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.action,
    required this.actorUid,
    required this.actorName,
    required this.departmentId,
    required this.targetType,
    required this.targetId,
    required this.summary,
    this.outcome = 'SUCCESS',
    this.scope = '',
    required this.createdAtMillis,
  });

  final String id;
  final String action;
  final String actorUid;
  final String actorName;
  final String departmentId;
  final String targetType;
  final String targetId;
  final String summary;
  final String outcome;
  final String scope;
  final int createdAtMillis;
}
