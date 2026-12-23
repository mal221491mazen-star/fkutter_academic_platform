import 'package:flutter/foundation.dart';

import '../../../core/model/academic_enums.dart';

enum SessionType {
  lecture('LECTURE', 'محاضرة'),
  lab('LAB', 'معمل عملي'),
  tutorial('TUTORIAL', 'تمارين');

  const SessionType(this.wireName, this.arabicLabel);

  final String wireName;
  final String arabicLabel;

  static SessionType fromRaw(String? raw) {
    final norm = raw?.trim().toUpperCase();
    for (final value in values) {
      if (value.wireName == norm) return value;
    }
    return SessionType.lecture;
  }
}

@immutable
class CourseScheduleEntry {
  const CourseScheduleEntry({
    required this.id,
    required this.collegeId,
    required this.departmentId,
    required this.majorId,
    this.groupId = '',
    required this.academicYear,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.courseCode,
    required this.courseName,
    required this.instructorName,
    required this.room,
    required this.sessionType,
    this.academicTerm = 'الفصل الحالي',
    this.notes = '',
    this.active = true,
    this.importBatchId = '',
    this.createdByUid = '',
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
  final WeekdayArabic dayOfWeek;
  final String startTime;
  final String endTime;
  final String courseCode;
  final String courseName;
  final String instructorName;
  final String room;
  final SessionType sessionType;
  final String academicTerm;
  final String notes;
  final bool active;
  final String importBatchId;
  final String createdByUid;
  final String updatedByUid;
  final int createdAtMillis;
  final int updatedAtMillis;

  CourseScheduleEntry copyWith({
    String? id,
    String? collegeId,
    String? departmentId,
    String? majorId,
    String? groupId,
    AcademicYear? academicYear,
    WeekdayArabic? dayOfWeek,
    String? startTime,
    String? endTime,
    String? courseCode,
    String? courseName,
    String? instructorName,
    String? room,
    SessionType? sessionType,
    String? academicTerm,
    String? notes,
    bool? active,
    String? importBatchId,
    String? createdByUid,
    String? updatedByUid,
    int? createdAtMillis,
    int? updatedAtMillis,
  }) =>
      CourseScheduleEntry(
        id: id ?? this.id,
        collegeId: collegeId ?? this.collegeId,
        departmentId: departmentId ?? this.departmentId,
        majorId: majorId ?? this.majorId,
        groupId: groupId ?? this.groupId,
        academicYear: academicYear ?? this.academicYear,
        dayOfWeek: dayOfWeek ?? this.dayOfWeek,
        startTime: startTime ?? this.startTime,
        endTime: endTime ?? this.endTime,
        courseCode: courseCode ?? this.courseCode,
        courseName: courseName ?? this.courseName,
        instructorName: instructorName ?? this.instructorName,
        room: room ?? this.room,
        sessionType: sessionType ?? this.sessionType,
        academicTerm: academicTerm ?? this.academicTerm,
        notes: notes ?? this.notes,
        active: active ?? this.active,
        importBatchId: importBatchId ?? this.importBatchId,
        createdByUid: createdByUid ?? this.createdByUid,
        updatedByUid: updatedByUid ?? this.updatedByUid,
        createdAtMillis: createdAtMillis ?? this.createdAtMillis,
        updatedAtMillis: updatedAtMillis ?? this.updatedAtMillis,
      );
}
