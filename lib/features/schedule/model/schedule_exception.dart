import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';
import 'course_schedule_entry.dart';

enum ScheduleChangeType {
  makeupLecture('MAKEUP_LECTURE', 'محاضرة تعويضية'),
  timeChange('TIME_CHANGE', 'تغيير وقت مؤقت'),
  roomChange('ROOM_CHANGE', 'تغيير قاعة مؤقت'),
  cancellation('CANCELLATION', 'إلغاء / تأجيل حصة');

  const ScheduleChangeType(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static ScheduleChangeType fromRaw(String? raw) {
    final norm = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == norm) return value;
    }
    return ScheduleChangeType.makeupLecture;
  }
}

enum ScheduleChangeStatus {
  draft('DRAFT', 'مسودة'),
  published('PUBLISHED', 'منشورة'),
  cancelled('CANCELLED', 'ملغاة'),
  completed('COMPLETED', 'منتهية');

  const ScheduleChangeStatus(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static ScheduleChangeStatus fromRaw(String? raw) {
    final norm = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == norm) return value;
    }
    return ScheduleChangeStatus.published;
  }
}

enum ScheduleDeliveryMode {
  inPerson('IN_PERSON', 'حضوري في قاعة'),
  online('ONLINE', 'عن بُعد (رابط)');

  const ScheduleDeliveryMode(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static ScheduleDeliveryMode fromRaw(String? raw) {
    final norm = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == norm) return value;
    }
    return ScheduleDeliveryMode.inPerson;
  }
}

enum MakeupRelationType {
  additional('ADDITIONAL', 'إضافة لمحاضرة أخرى'),
  replacement('REPLACEMENT', 'بديل عن محاضرة أُلغيت');

  const MakeupRelationType(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static MakeupRelationType fromRaw(String? raw) {
    final norm = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == norm) return value;
    }
    return MakeupRelationType.additional;
  }
}

@immutable
class ScheduleException {
  const ScheduleException({
    this.id = '',
    required this.collegeId,
    required this.departmentId,
    this.majorId = '',
    this.groupId = '',
    this.academicYear = AcademicYear.all,
    required this.audienceKey,
    this.linkedScheduleId = '',
    required this.courseCode,
    required this.courseName,
    this.instructorName = '',
    required this.changeType,
    this.status = ScheduleChangeStatus.published,
    this.deliveryMode = ScheduleDeliveryMode.inPerson,
    this.onlineMeetingUrl = '',
    this.makeupRelation = MakeupRelationType.additional,
    required this.eventDateMillis,
    required this.eventDateLabel,
    required this.dayOfWeek,
    this.originalTimeRange = '',
    this.originalRoom = '',
    this.newStartTime = '',
    this.newEndTime = '',
    this.newRoom = '',
    this.sessionType = SessionType.lecture,
    this.reason = '',
    this.notifyAudience = true,
    this.createdByUid = '',
    this.createdByName = '',
    this.updatedByUid = '',
    this.createdAtMillis = 0,
    this.updatedAtMillis = 0,
  });

  final String id;
  final String collegeId;
  final String departmentId;
  final String majorId;
  final String groupId;
  final AcademicYear academicYear;
  final String audienceKey;
  final String linkedScheduleId;
  final String courseCode;
  final String courseName;
  final String instructorName;
  final ScheduleChangeType changeType;
  final ScheduleChangeStatus status;
  final ScheduleDeliveryMode deliveryMode;
  final String onlineMeetingUrl;
  final MakeupRelationType makeupRelation;
  final int eventDateMillis;
  final String eventDateLabel;
  final WeekdayArabic dayOfWeek;
  final String originalTimeRange;
  final String originalRoom;
  final String newStartTime;
  final String newEndTime;
  final String newRoom;
  final SessionType sessionType;
  final String reason;
  final bool notifyAudience;
  final String createdByUid;
  final String createdByName;
  final String updatedByUid;
  final int createdAtMillis;
  final int updatedAtMillis;
}
