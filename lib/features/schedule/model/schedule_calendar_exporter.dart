import '../../../core/model/academic_enums.dart';
import '../../../core/spreadsheet/import_security_hasher.dart';
import 'course_schedule_entry.dart';
import 'schedule_exception.dart';

/// Pure-Dart RFC 5545 (`.ics`) calendar exporter for weekly schedules & exceptions.
/// Ported verbatim from Kotlin `features/schedule/model/ScheduleCalendarExporter.kt`.
abstract final class ScheduleCalendarExporter {
  static const int defaultWeeklyCount = 16;

  static String escapeIcsText(String raw) => raw
      .replaceAll(r'\', r'\\')
      .replaceAll('\r\n', r'\n')
      .replaceAll('\n', r'\n')
      .replaceAll('\r', r'\n')
      .replaceAll(',', r'\,')
      .replaceAll(';', r'\;');

  static String weekdayToIcsByDay(WeekdayArabic day) => switch (day) {
        WeekdayArabic.saturday => 'SA',
        WeekdayArabic.sunday => 'SU',
        WeekdayArabic.monday => 'MO',
        WeekdayArabic.tuesday => 'TU',
        WeekdayArabic.wednesday => 'WE',
        WeekdayArabic.thursday => 'TH',
      };

  static int _weekdayToDartWeekday(WeekdayArabic day) => switch (day) {
        WeekdayArabic.saturday => DateTime.saturday,
        WeekdayArabic.sunday => DateTime.sunday,
        WeekdayArabic.monday => DateTime.monday,
        WeekdayArabic.tuesday => DateTime.tuesday,
        WeekdayArabic.wednesday => DateTime.wednesday,
        WeekdayArabic.thursday => DateTime.thursday,
      };

  static ({int hour, int minute})? parseHourMinute(String raw) {
    final normalized = ImportSecurityHasher.normalizeDigits(raw)
        .trim()
        .replaceAll('ص', 'AM')
        .replaceAll('م', 'PM');
    final match = RegExp(
      r'(\d{1,2})\s*:\s*(\d{2})\s*(AM|PM)?',
      caseSensitive: false,
    ).firstMatch(normalized);
    if (match == null) return null;
    var hour = int.tryParse(match.group(1) ?? '');
    final minute = int.tryParse(match.group(2) ?? '');
    if (hour == null || minute == null || minute < 0 || minute > 59) {
      return null;
    }
    final amPm = (match.group(3) ?? '').toUpperCase();
    if (amPm == 'PM' && hour >= 1 && hour <= 11) hour += 12;
    if (amPm == 'AM' && hour == 12) hour = 0;
    if (hour < 0 || hour > 23) return null;
    return (hour: hour, minute: minute);
  }

  static String _p2(int n) => n.toString().padLeft(2, '0');
  static String _p4(int n) => n.toString().padLeft(4, '0');

  static String _formatLocal(DateTime dt) =>
      '${_p4(dt.year)}${_p2(dt.month)}${_p2(dt.day)}T${_p2(dt.hour)}${_p2(dt.minute)}00';

  static String _formatUtc(int millis) {
    final dt = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
    return '${_p4(dt.year)}${_p2(dt.month)}${_p2(dt.day)}T${_p2(dt.hour)}${_p2(dt.minute)}${_p2(dt.second)}Z';
  }

  static DateTime _nextOccurrence(
    int referenceMillis,
    WeekdayArabic targetDay,
    int hour,
    int minute,
  ) {
    final ref = DateTime.fromMillisecondsSinceEpoch(referenceMillis);
    final targetDow = _weekdayToDartWeekday(targetDay);
    var delta = targetDow - ref.weekday;
    if (delta < 0) delta += 7;
    return DateTime(ref.year, ref.month, ref.day + delta, hour, minute);
  }

  static String buildCalendarIcs({
    required List<CourseScheduleEntry> entries,
    required List<ScheduleException> exceptions,
    required String calendarName,
    int? referenceMillis,
    int weeklyRepeatCount = defaultWeeklyCount,
  }) {
    final refMs = referenceMillis ?? DateTime.now().millisecondsSinceEpoch;
    final dtStamp = _formatUtc(refMs);
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//Academic Department Portal//Schedule Exporter//AR',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'X-WR-CALNAME:${escapeIcsText(calendarName.trim().isEmpty ? "جدول المحاضرات" : calendarName)}',
    ];

    final sortedEntries = List<CourseScheduleEntry>.from(entries)
      ..sort((a, b) {
        final d = a.dayOfWeek.sortOrder.compareTo(b.dayOfWeek.sortOrder);
        if (d != 0) return d;
        final t = a.startTime.compareTo(b.startTime);
        if (t != 0) return t;
        return a.courseCode.compareTo(b.courseCode);
      });

    for (final entry in sortedEntries) {
      final startPair =
          parseHourMinute(entry.startTime) ?? (hour: 8, minute: 0);
      final endPair = parseHourMinute(entry.endTime) ??
          (hour: (startPair.hour + 1).clamp(0, 23), minute: startPair.minute);
      final startDt = _nextOccurrence(
        refMs,
        entry.dayOfWeek,
        startPair.hour,
        startPair.minute,
      );
      var endDt = DateTime(
        startDt.year,
        startDt.month,
        startDt.day,
        endPair.hour,
        endPair.minute,
      );
      if (!endDt.isAfter(startDt)) {
        endDt = startDt.add(const Duration(hours: 1));
      }

      final summary =
          '${entry.courseName}${entry.courseCode.trim().isNotEmpty ? " (${entry.courseCode})" : ""} - ${entry.sessionType.arabicLabel}';
      final descParts = <String>[
        if (entry.instructorName.trim().isNotEmpty)
          'الأستاذ: ${entry.instructorName}',
        if (entry.academicTerm.trim().isNotEmpty)
          'الفصل: ${entry.academicTerm}',
        if (entry.notes.trim().isNotEmpty) 'ملاحظات: ${entry.notes}',
      ];

      final uidKey = entry.id.trim().isNotEmpty
          ? entry.id
          : '${entry.courseCode}_${entry.dayOfWeek.wireName}';
      lines
        ..add('BEGIN:VEVENT')
        ..add('UID:sched-$uidKey@academic-dept.local')
        ..add('DTSTAMP:$dtStamp')
        ..add('DTSTART:${_formatLocal(startDt)}')
        ..add('DTEND:${_formatLocal(endDt)}')
        ..add(
          'RRULE:FREQ=WEEKLY;COUNT=$weeklyRepeatCount;BYDAY=${weekdayToIcsByDay(entry.dayOfWeek)}',
        )
        ..add('SUMMARY:${escapeIcsText(summary)}');
      if (entry.room.trim().isNotEmpty) {
        lines.add('LOCATION:${escapeIcsText(entry.room)}');
      }
      if (descParts.isNotEmpty) {
        lines.add('DESCRIPTION:${escapeIcsText(descParts.join('\n'))}');
      }
      lines.add('END:VEVENT');
    }

    final sortedExceptions = exceptions
        .where(
          (e) =>
              e.status == ScheduleChangeStatus.published ||
              e.status == ScheduleChangeStatus.cancelled,
        )
        .toList()
      ..sort((a, b) => a.eventDateMillis.compareTo(b.eventDateMillis));

    for (final ex in sortedExceptions) {
      final startPair = parseHourMinute(ex.newStartTime) ??
          parseHourMinute(ex.originalTimeRange.split('-').first) ??
          (hour: 8, minute: 0);
      final afterDash = ex.originalTimeRange.contains('-')
          ? ex.originalTimeRange.split('-').last
          : '';
      final endPair = parseHourMinute(ex.newEndTime) ??
          parseHourMinute(afterDash) ??
          (hour: (startPair.hour + 1).clamp(0, 23), minute: startPair.minute);

      final baseDate = DateTime.fromMillisecondsSinceEpoch(
        ex.eventDateMillis > 0 ? ex.eventDateMillis : refMs,
      );
      final startDt = DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day,
        startPair.hour,
        startPair.minute,
      );
      var endDt = DateTime(
        baseDate.year,
        baseDate.month,
        baseDate.day,
        endPair.hour,
        endPair.minute,
      );
      if (!endDt.isAfter(startDt)) {
        endDt = startDt.add(const Duration(hours: 1));
      }

      final isCancelled = ex.changeType == ScheduleChangeType.cancellation ||
          ex.status == ScheduleChangeStatus.cancelled;
      final prefix =
          isCancelled ? '[ملغاة] ' : '[${ex.changeType.arabicLabel}] ';
      final summary =
          '$prefix${ex.courseName}${ex.courseCode.trim().isNotEmpty ? " (${ex.courseCode})" : ""}';
      final location = (ex.deliveryMode == ScheduleDeliveryMode.online &&
              ex.onlineMeetingUrl.trim().isNotEmpty)
          ? ex.onlineMeetingUrl
          : (ex.newRoom.trim().isNotEmpty ? ex.newRoom : ex.originalRoom);

      final descParts = <String>[
        if (ex.instructorName.trim().isNotEmpty)
          'الأستاذ: ${ex.instructorName}',
        'نوع التغيير: ${ex.changeType.arabicLabel}',
        if (ex.deliveryMode == ScheduleDeliveryMode.online &&
            ex.onlineMeetingUrl.trim().isNotEmpty)
          'رابط المحاضرة: ${ex.onlineMeetingUrl}',
        if (ex.reason.trim().isNotEmpty) 'السبب: ${ex.reason}',
      ];

      final uidKey = ex.id.trim().isNotEmpty
          ? ex.id
          : '${ex.courseCode}_${ex.eventDateMillis}';
      lines
        ..add('BEGIN:VEVENT')
        ..add('UID:exc-$uidKey@academic-dept.local')
        ..add('DTSTAMP:$dtStamp')
        ..add('DTSTART:${_formatLocal(startDt)}')
        ..add('DTEND:${_formatLocal(endDt)}')
        ..add('STATUS:${isCancelled ? "CANCELLED" : "CONFIRMED"}')
        ..add('SUMMARY:${escapeIcsText(summary)}');
      if (location.trim().isNotEmpty) {
        lines.add('LOCATION:${escapeIcsText(location)}');
      }
      if (ex.deliveryMode == ScheduleDeliveryMode.online &&
          ex.onlineMeetingUrl.trim().toLowerCase().startsWith('http')) {
        lines.add('URL:${ex.onlineMeetingUrl.trim()}');
      }
      if (descParts.isNotEmpty) {
        lines.add('DESCRIPTION:${escapeIcsText(descParts.join('\n'))}');
      }
      lines.add('END:VEVENT');
    }

    lines.add('END:VCALENDAR');
    return '${lines.join('\r\n')}\r\n';
  }
}
