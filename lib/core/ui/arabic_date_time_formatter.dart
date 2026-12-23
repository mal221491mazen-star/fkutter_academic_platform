import 'package:intl/intl.dart';

/// Arabic date/time and relative deadline formatting matching Kotlin `ArabicDateTimeFormatter`.
abstract final class ArabicDateTimeFormatter {
  static DateFormat get _dateTimeFormat => DateFormat('d MMM yyyy • h:mm a', 'ar');
  static DateFormat get _dateOnlyFormat =>
      DateFormat('EEEE d MMMM yyyy', 'ar');

  static String formatDateTime(int millis) {
    if (millis <= 0) return 'الآن';
    return _dateTimeFormat.format(DateTime.fromMillisecondsSinceEpoch(millis));
  }

  static String formatDate(int millis) {
    if (millis <= 0) return 'غير محدد';
    return _dateOnlyFormat.format(DateTime.fromMillisecondsSinceEpoch(millis));
  }

  static String formatRelativeDue(int dueMillis, {int? nowMillis}) {
    if (dueMillis <= 0) return 'بدون موعد';
    final now = nowMillis ?? DateTime.now().millisecondsSinceEpoch;
    final diff = dueMillis - now;
    if (diff < 0) return 'متأخر';
    final hours = diff ~/ 3600000;
    if (hours < 24) return 'اليوم';
    if (hours < 48) return 'غدًا';
    final days = (diff / 86400000.0).ceil();
    return 'متبقي $days أيام';
  }
}
