import 'package:intl/intl.dart';

enum PeriodType { daily, weekly, monthly, yearly }

abstract final class DateHelpers {
  /// Takvim günleriyle ilerler; yaz/kış saati geçişlerinde saat kaymaz.
  static DateTime shiftPeriod(PeriodType type, DateTime date, int delta) {
    return switch (type) {
      PeriodType.daily => DateTime(date.year, date.month, date.day + delta),
      PeriodType.weekly => DateTime(
        date.year,
        date.month,
        date.day + 7 * delta,
      ),
      PeriodType.monthly => DateTime(date.year, date.month + delta, 1),
      PeriodType.yearly => DateTime(date.year + delta, 1, 1),
    };
  }

  static int calendarDaysInclusive(DateTime start, DateTime end) {
    return DateTime.utc(
          end.year,
          end.month,
          end.day,
        ).difference(DateTime.utc(start.year, start.month, start.day)).inDays +
        1;
  }

  static String formatFull(DateTime date) {
    return DateFormat('d MMMM yyyy, HH:mm', 'tr_TR').format(date);
  }

  static String formatDateOnly(DateTime date) {
    return DateFormat('d MMMM yyyy', 'tr_TR').format(date);
  }

  static String formatShort(DateTime date) {
    return DateFormat('d MMM', 'tr_TR').format(date);
  }

  static String formatTime(DateTime date) {
    return DateFormat('HH:mm').format(date);
  }

  static String formatDayHeader(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(date.year, date.month, date.day);

    if (target == today) {
      return 'Bugün';
    } else if (target == today.subtract(const Duration(days: 1))) {
      return 'Dün';
    } else {
      return DateFormat('d MMMM EEEE', 'tr_TR').format(date);
    }
  }

  static String getPeriodTitle(
    PeriodType type,
    DateTime date, {
    bool mondayFirst = true,
  }) {
    switch (type) {
      case PeriodType.daily:
        return formatDayHeader(date);
      case PeriodType.weekly:
        final startOffset = mondayFirst ? date.weekday - 1 : date.weekday % 7;
        final start = DateTime(date.year, date.month, date.day - startOffset);
        final end = DateTime(start.year, start.month, start.day + 6);
        return '${DateFormat('d MMM', 'tr_TR').format(start)} - ${DateFormat('d MMM', 'tr_TR').format(end)}';
      case PeriodType.monthly:
        return DateFormat('MMMM yyyy', 'tr_TR').format(date);
      case PeriodType.yearly:
        return DateFormat('yyyy').format(date);
    }
  }

  static (DateTime start, DateTime end) getPeriodRange(
    PeriodType type,
    DateTime anchor, {
    bool mondayFirst = true,
  }) {
    switch (type) {
      case PeriodType.daily:
        final start = DateTime(anchor.year, anchor.month, anchor.day);
        final end = DateTime(
          anchor.year,
          anchor.month,
          anchor.day + 1,
        ).subtract(const Duration(microseconds: 1));
        return (start, end);

      case PeriodType.weekly:
        final startOffset = mondayFirst
            ? anchor.weekday - 1
            : anchor.weekday % 7;
        final start = DateTime(
          anchor.year,
          anchor.month,
          anchor.day - startOffset,
        );
        final end = DateTime(
          start.year,
          start.month,
          start.day + 7,
        ).subtract(const Duration(microseconds: 1));
        return (start, end);

      case PeriodType.monthly:
        final start = DateTime(anchor.year, anchor.month, 1);
        final nextMonth = DateTime(anchor.year, anchor.month + 1, 1);
        final end = nextMonth.subtract(const Duration(microseconds: 1));
        return (start, end);

      case PeriodType.yearly:
        final start = DateTime(anchor.year, 1, 1);
        final nextYear = DateTime(anchor.year + 1, 1, 1);
        final end = nextYear.subtract(const Duration(microseconds: 1));
        return (start, end);
    }
  }
}
