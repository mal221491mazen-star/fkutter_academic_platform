import 'package:flutter/foundation.dart';

import '../../../core/model/academic_catalog_models.dart';
import '../../../core/model/academic_enums.dart';
import '../../../core/model/academic_post.dart';
import '../../../core/model/user_profile.dart';

@immutable
class TaskReportItem {
  const TaskReportItem({
    required this.id,
    required this.departmentId,
    required this.courseCode,
    required this.courseName,
    required this.title,
    required this.taskTypeLabel,
    required this.priorityLabel,
    required this.points,
    required this.active,
  });

  final String id;
  final String departmentId;
  final String courseCode;
  final String courseName;
  final String title;
  final String taskTypeLabel;
  final String priorityLabel;
  final int points;
  final bool active;
}

@immutable
class ScheduleReportItem {
  const ScheduleReportItem({
    required this.departmentId,
    required this.dayLabel,
    required this.startTime,
    required this.endTime,
    required this.courseCode,
    required this.courseName,
    required this.room,
    required this.sessionTypeLabel,
    required this.active,
  });

  final String departmentId;
  final String dayLabel;
  final String startTime;
  final String endTime;
  final String courseCode;
  final String courseName;
  final String room;
  final String sessionTypeLabel;
  final bool active;
}

@immutable
class RegulationReportItem {
  const RegulationReportItem({
    required this.departmentId,
    required this.active,
  });

  final String departmentId;
  final bool active;
}

/// Generates privacy-preserving UTF-8 BOM CSV exports strictly scoped to the caller's role.
/// Never outputs raw student numbers, emails, UIDs, activation code hashes, or personal PII rows.
/// Ported verbatim from Kotlin `features/portal/model/GovernanceReportExporter.kt`.
abstract final class GovernanceReportExporter {
  static const String utf8Bom = '\uFEFF';

  static String buildRoleScopedCsv({
    required UserProfile actor,
    required List<Department> departments,
    required List<UserProfile> users,
    required List<AcademicPost> posts,
    required List<TaskReportItem> tasks,
    required List<ScheduleReportItem> schedules,
    required List<RegulationReportItem> regulations,
    required Set<String> completedTaskIds,
  }) {
    final sb = StringBuffer(utf8Bom);
    final deptNames = {for (final d in departments) d.id: d.nameAr};

    if (actor.isSystemAdmin || actor.isDean || actor.isDepartmentHead) {
      final scopedDeptIds = actor.isSystemAdmin
          ? departments.map((d) => d.id).toList()
          : actor.assignedDepartmentIds.toSet().toList();
      sb.writeln(
        'section,department_id,department_name,approved_students,pending_students,published_posts,active_tasks,active_schedule_sessions,active_regulations',
      );
      for (final deptId in scopedDeptIds) {
        final deptUsers = users
            .where((u) => u.departmentId == deptId && u.role == UserRole.student)
            .toList();
        final approvedCount = deptUsers
            .where((u) => u.verificationStatus == VerificationStatus.approved)
            .length;
        final pendingCount = deptUsers
            .where((u) => u.verificationStatus == VerificationStatus.pending)
            .length;
        final publishedPostsCount = posts
            .where(
              (p) =>
                  p.departmentId == deptId && p.status == PostStatus.published,
            )
            .length;
        final activeTasksCount =
            tasks.where((t) => t.departmentId == deptId && t.active).length;
        final activeScheduleCount =
            schedules.where((s) => s.departmentId == deptId && s.active).length;
        final activeRegsCount = regulations
            .where((r) => r.departmentId == deptId && r.active)
            .length;

        sb.writeln(
          [
            'DEPARTMENT_SUMMARY',
            deptId,
            deptNames[deptId] ?? deptId,
            '$approvedCount',
            '$pendingCount',
            '$publishedPostsCount',
            '$activeTasksCount',
            '$activeScheduleCount',
            '$activeRegsCount',
          ].map(csvCell).join(','),
        );
      }
      sb.writeln();
      sb.writeln(
        'section,department_id,course_code,course_name,task_title,task_type,priority,points',
      );
      for (final task in tasks.where(
        (t) =>
            t.active &&
            (actor.isSystemAdmin || scopedDeptIds.contains(t.departmentId)),
      )) {
        sb.writeln(
          [
            'ACTIVE_TASK',
            task.departmentId,
            task.courseCode,
            task.courseName,
            task.title,
            task.taskTypeLabel,
            task.priorityLabel,
            '${task.points}',
          ].map(csvCell).join(','),
        );
      }
    } else if (actor.isFacultyMember) {
      final allowedDepts = actor.assignedDepartmentIds.toSet();
      final allowedCourses =
          actor.assignedCourseCodes.map((c) => c.trim().toUpperCase()).toSet();
      sb.writeln(
        'section,department_id,course_code,course_name,task_title,task_type,priority,points',
      );
      for (final task in tasks.where(
        (t) =>
            t.active &&
            allowedDepts.contains(t.departmentId) &&
            allowedCourses.contains(t.courseCode.trim().toUpperCase()),
      )) {
        sb.writeln(
          [
            'FACULTY_COURSE_TASK',
            task.departmentId,
            task.courseCode,
            task.courseName,
            task.title,
            task.taskTypeLabel,
            task.priorityLabel,
            '${task.points}',
          ].map(csvCell).join(','),
        );
      }
    } else {
      sb.writeln('section,field,value');
      sb.writeln(['OWN_AFFILIATION', 'role', actor.role.arabicLabel]
          .map(csvCell)
          .join(','));
      sb.writeln(
        ['OWN_AFFILIATION', 'verification_status', actor.verificationStatus.arabicLabel]
            .map(csvCell)
            .join(','),
      );
      sb.writeln(
        ['OWN_AFFILIATION', 'department', deptNames[actor.departmentId] ?? actor.departmentId]
            .map(csvCell)
            .join(','),
      );
      sb.writeln(
        ['OWN_AFFILIATION', 'academic_year', actor.academicYear.arabicLabel]
            .map(csvCell)
            .join(','),
      );
      sb.writeln();
      sb.writeln('section,day,time_range,course_code,course_name,room,session_type');
      for (final s in schedules.where((e) => e.active)) {
        sb.writeln(
          [
            'OWN_SCHEDULE',
            s.dayLabel,
            '${s.startTime}-${s.endTime}',
            s.courseCode,
            s.courseName,
            s.room,
            s.sessionTypeLabel,
          ].map(csvCell).join(','),
        );
      }
      sb.writeln();
      sb.writeln('section,course_code,task_title,task_type,completed');
      for (final task in tasks.where((t) => t.active)) {
        sb.writeln(
          [
            'OWN_TASK',
            task.courseCode,
            task.title,
            task.taskTypeLabel,
            completedTaskIds.contains(task.id) ? 'نعم' : 'لا',
          ].map(csvCell).join(','),
        );
      }
    }

    return sb.toString();
  }

  /// Neutralizes spreadsheet formula injection (`=`, `+`, `-`, `@`, `\t`) and escapes quotes.
  static String csvCell(String raw) {
    final clean = raw
        .replaceAll('\r\n', ' ')
        .replaceAll('\n', ' ')
        .replaceAll('\r', ' ');
    final neutralized = clean.isNotEmpty &&
            const {'=', '+', '-', '@', '\t'}.contains(clean[0])
        ? "'$clean"
        : clean;
    final escaped = neutralized.replaceAll('"', '""');
    return '"$escaped"';
  }
}
