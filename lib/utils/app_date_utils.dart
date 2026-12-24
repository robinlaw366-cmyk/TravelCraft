import 'package:intl/intl.dart';

class AppDateUtils {
  static final DateFormat dateFormat = DateFormat('yyyy-MM-dd');
  static final DateFormat dateFormatCN = DateFormat('yyyy年MM月dd日');
  static final DateFormat dateFormatShort = DateFormat('MM月dd日'); // 简短格式，不含年份
  static final DateFormat timeFormat = DateFormat('HH:mm');
  static final DateFormat dateTimeFormat = DateFormat('yyyy-MM-dd HH:mm');

  static String formatDate(DateTime date) {
    return dateFormat.format(date);
  }

  static String formatDateCN(DateTime date) {
    return dateFormatCN.format(date);
  }

  /// 简短日期格式，不含年份
  static String formatDateShort(DateTime date) {
    return dateFormatShort.format(date);
  }

  static String formatTime(DateTime date) {
    return timeFormat.format(date);
  }

  static String formatDateTime(DateTime date) {
    return dateTimeFormat.format(date);
  }

  static String formatDateRange(DateTime start, DateTime end) {
    if (start.year == end.year &&
        start.month == end.month &&
        start.day == end.day) {
      return formatDateCN(start);
    }
    return '${formatDateCN(start)} - ${formatDateCN(end)}';
  }

  /// 简短日期范围格式，同年不显示年份
  static String formatDateRangeShort(DateTime start, DateTime end) {
    final now = DateTime.now();
    final isCurrentYear = start.year == now.year && end.year == now.year;

    if (start.year == end.year &&
        start.month == end.month &&
        start.day == end.day) {
      return isCurrentYear ? formatDateShort(start) : formatDateCN(start);
    }

    if (start.year == end.year) {
      // 同一年，使用简短格式
      return '${formatDateShort(start)} - ${formatDateShort(end)}';
    }

    // 不同年，显示完整格式
    return '${formatDateCN(start)} - ${formatDateCN(end)}';
  }

  static int calculateDays(DateTime start, DateTime end) {
    return end.difference(start).inDays + 1;
  }

  static List<DateTime> getDateRange(DateTime start, DateTime end) {
    final dates = <DateTime>[];
    for (var date = DateTime(start.year, start.month, start.day);
        date.isBefore(end) ||
            date.isAtSameMomentAs(DateTime(end.year, end.month, end.day));
        date = date.add(const Duration(days: 1))) {
      dates.add(date);
    }
    return dates;
  }

  static bool isSameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static String formatWeekday(DateTime date) {
    const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return weekdays[date.weekday - 1];
  }
}
