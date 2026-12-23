import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';

enum AcademicTaskType {
  assignment('ASSIGNMENT', 'تكليف عملي'),
  project('PROJECT', 'مشروع مقرر'),
  quiz('QUIZ', 'اختبار قصير'),
  exam('EXAM', 'اختبار فصلي'),
  lab('LAB', 'تقرير معمل'),
  presentation('PRESENTATION', 'عرض تقديمي');

  const AcademicTaskType(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static AcademicTaskType fromRaw(String? raw) {
    final norm = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == norm) return value;
    }
    return AcademicTaskType.assignment;
  }
}

enum TaskPriority {
  high('HIGH', 'أولوية عالية'),
  medium('MEDIUM', 'أولوية متوسطة'),
  low('LOW', 'أولوية عادية');

  const TaskPriority(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static TaskPriority fromRaw(String? raw) {
    final norm = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == norm) return value;
    }
    return TaskPriority.medium;
  }
}

@immutable
class AcademicTask {
  const AcademicTask({
    required this.id,
    required this.title,
    required this.description,
    required this.courseCode,
    required this.courseName,
    required this.taskType,
    required this.priority,
    required this.collegeId,
    required this.departmentId,
    required this.majorId,
    this.groupId = '',
    required this.academicYear,
    required this.audienceKey,
    required this.dueAtMillis,
    required this.points,
    required this.instructorName,
    required this.submissionMethod,
    this.attachments = const [],
    this.active = true,
    required this.createdByUid,
    required this.createdByName,
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
    this.completed = false,
    this.completedAtMillis,
  });

  final String id;
  final String title;
  final String description;
  final String courseCode;
  final String courseName;
  final AcademicTaskType taskType;
  final TaskPriority priority;
  final String collegeId;
  final String departmentId;
  final String majorId;
  final String groupId;
  final AcademicYear academicYear;
  final String audienceKey;
  final int dueAtMillis;
  final int points;
  final String instructorName;
  final String submissionMethod;
  final List<PostAttachment> attachments;
  final bool active;
  final String createdByUid;
  final String createdByName;
  final int createdAtMillis;
  final int updatedAtMillis;
  final bool completed;
  final int? completedAtMillis;

  bool isOverdue([int? nowMillis]) {
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    return !completed && dueAtMillis > 0 && dueAtMillis < now;
  }

  bool isUrgent([int? nowMillis]) {
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    return !completed &&
        dueAtMillis >= now &&
        dueAtMillis <= now + 48 * 3600 * 1000;
  }
}

abstract final class TaskAttachmentPolicy {
  static const int maxAttachments = 5;
  static const int maxAttachmentSizeBytes = 10 * 1024 * 1024; // 10 MB

  static const Set<String> allowedMimeTypes = {
    'application/pdf',
    'image/png',
    'image/jpeg',
    'image/webp',
    'application/msword',
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'application/vnd.ms-excel',
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'text/plain',
  };

  static bool isAllowedMimeType(String mimeType) {
    final clean = mimeType.trim().toLowerCase();
    return allowedMimeTypes.contains(clean) || clean.startsWith('image/');
  }

  static void validateAttachments(List<PostAttachment> attachments) {
    if (attachments.length > maxAttachments) {
      throw ArgumentError('الحد الأقصى للمرفقات هو $maxAttachments ملفات.');
    }
    for (final att in attachments) {
      if (att.fileName.trim().isEmpty || att.fileName.length > 180) {
        throw ArgumentError('اسم أحد الملفات المرفقة غير صالح.');
      }
      if (att.sizeBytes > maxAttachmentSizeBytes) {
        throw ArgumentError(
          'الملف ${att.fileName} يتجاوز الحد الأقصى المسموح (10 م.ب).',
        );
      }
      if (!isAllowedMimeType(att.mimeType)) {
        throw ArgumentError('نوع الملف ${att.fileName} غير مسموح به.');
      }
    }
  }
}
