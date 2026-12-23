import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../../core/model/academic_enums.dart';
import 'course_schedule_entry.dart';
import 'schedule_exception.dart';

/// Arabic RTL PDF generator for weekly schedules using bundled `cairo.ttf`.
abstract final class SchedulePdfExporter {
  static Future<Uint8List> buildSchedulePdfBytes({
    required String title,
    required List<CourseScheduleEntry> entries,
    required List<ScheduleException> exceptions,
    pw.Font? overrideFont,
  }) async {
    final font = overrideFont ??
        pw.Font.ttf(await rootBundle.load('assets/fonts/cairo.ttf'));
    final doc = pw.Document();

    final byDay = <WeekdayArabic, List<CourseScheduleEntry>>{};
    for (final day in WeekdayArabic.values) {
      final dayItems = entries.where((e) => e.dayOfWeek == day).toList()
        ..sort((a, b) => a.startTime.compareTo(b.startTime));
      if (dayItems.isNotEmpty) {
        byDay[day] = dayItems;
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        textDirection: pw.TextDirection.rtl,
        theme: pw.ThemeData.withFont(base: font, bold: font),
        build: (context) => [
          pw.Header(
            level: 0,
            child: pw.Text(
              title,
              style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold),
            ),
          ),
          for (final entry in byDay.entries) ...[
            pw.SizedBox(height: 10),
            pw.Text(
              entry.key.arabicLabel,
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headers: const ['الوقت', 'رمز المقرر', 'اسم المقرر', 'القاعة', 'النوع'],
              data: entry.value
                  .map(
                    (s) => [
                      '${s.startTime} - ${s.endTime}',
                      s.courseCode,
                      s.courseName,
                      s.room,
                      s.sessionType.arabicLabel,
                    ],
                  )
                  .toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              cellAlignment: pw.Alignment.centerRight,
            ),
          ],
          if (exceptions.isNotEmpty) ...[
            pw.SizedBox(height: 16),
            pw.Text(
              'المحاضرات التعويضية والتغييرات المؤقتة',
              style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.TableHelper.fromTextArray(
              headers: const ['التاريخ', 'المقرر', 'نوع التغيير', 'الوقت / القاعة'],
              data: exceptions
                  .map(
                    (ex) => [
                      ex.eventDateLabel,
                      ex.courseName,
                      ex.changeType.arabicLabel,
                      '${ex.newStartTime}-${ex.newEndTime} ${ex.newRoom}'.trim(),
                    ],
                  )
                  .toList(),
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              cellAlignment: pw.Alignment.centerRight,
            ),
          ],
        ],
      ),
    );

    return doc.save();
  }
}
