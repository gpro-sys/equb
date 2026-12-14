/// Ethiopian calendar value object and formatting helpers, built on `kenat`.
///
/// The picker and formatters follow the same dual-calendar approach used in
/// the WaveMart app: dates are stored as Gregorian [DateTime] values and are
/// displayed (and picked) in either the Ethiopian or Gregorian calendar.
library;

import 'package:flutter/foundation.dart';
import 'package:kenat/kenat.dart';

/// Immutable representation of a date in the Ethiopian Calendar (ዓመተ ምሕረት).
@immutable
class EthiopianDate implements Comparable<EthiopianDate> {
  EthiopianDate(this.year, this.month, this.day) {
    if (month < 1 || month > 13) {
      throw ArgumentError.value(
        month,
        'month',
        'Ethiopian month must be between 1 and 13.',
      );
    }
    final int maxDays = month == 13 ? (isLeapYear ? 6 : 5) : 30;
    if (day < 1 || day > maxDays) {
      throw ArgumentError.value(
        day,
        'day',
        'Ethiopian day for month $month in year $year must be between 1 and '
            '$maxDays.',
      );
    }
  }

  const EthiopianDate._raw(this.year, this.month, this.day);

  final int year;
  final int month;
  final int day;

  /// Whether this Ethiopian year is a leap year (ዘመነ ሉቃስ, year % 4 == 3).
  bool get isLeapYear => year % 4 == 3;

  int get maxDaysInMonth => month == 13 ? (isLeapYear ? 6 : 5) : 30;

  factory EthiopianDate.now() => EthiopianDate.fromGregorian(DateTime.now());

  factory EthiopianDate.fromGregorian(DateTime gregorian) {
    final Map<String, int> ec = Conversions.toEC(
      gregorian.year,
      gregorian.month,
      gregorian.day,
    );
    return EthiopianDate._raw(ec['year']!, ec['month']!, ec['day']!);
  }

  DateTime toGregorian([int hour = 0, int minute = 0, int second = 0]) {
    final Map<String, int> gc = Conversions.toGC(year, month, day);
    return DateTime(
      gc['year']!,
      gc['month']!,
      gc['day']!,
      hour,
      minute,
      second,
    );
  }

  static EthiopianDate? tryParse(String? input) {
    if (input == null || input.trim().isEmpty) return null;
    final String clean = input.trim();
    final List<String> parts = clean.contains('/')
        ? clean.split('/')
        : clean.split('-');
    if (parts.length != 3) return null;
    final int? y = int.tryParse(parts[0]);
    final int? m = int.tryParse(parts[1]);
    final int? d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null) return null;
    try {
      return EthiopianDate(y, m, d);
    } catch (_) {
      return null;
    }
  }

  /// Example: "ጥቅምት 19, 2017 ዓ/ም" or "Tikimt 19, 2017 ዓ/ም".
  String format([String locale = 'am']) =>
      '${EthiopianDateHelper.monthName(month, locale)} $day, $year ዓ/ም';

  /// Example: "ጥቅምት 19, 2017 ዓ/ም (2024-10-29)".
  String formatDual([String locale = 'am']) {
    final DateTime greg = toGregorian();
    final String gregStr =
        '${greg.year}-${greg.month.toString().padLeft(2, '0')}-'
        '${greg.day.toString().padLeft(2, '0')}';
    return '${format(locale)} ($gregStr)';
  }

  EthiopianDate addDays(int days) =>
      EthiopianDate.fromGregorian(toGregorian().add(Duration(days: days)));

  EthiopianDate subtractDays(int days) => addDays(-days);

  bool isBefore(EthiopianDate other) => compareTo(other) < 0;
  bool isAfter(EthiopianDate other) => compareTo(other) > 0;

  @override
  int compareTo(EthiopianDate other) {
    if (year != other.year) return year.compareTo(other.year);
    if (month != other.month) return month.compareTo(other.month);
    return day.compareTo(other.day);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is EthiopianDate &&
          year == other.year &&
          month == other.month &&
          day == other.day;

  @override
  int get hashCode => Object.hash(year, month, day);

  @override
  String toString() =>
      '$year-${month.toString().padLeft(2, '0')}-'
      '${day.toString().padLeft(2, '0')}';
}

/// Conversions, names, and formatters for the Ethiopian calendar.
class EthiopianDateHelper {
  EthiopianDateHelper._();

  static const List<String> _monthNamesEn = MonthNames.english;

  static const List<String> _monthNamesAm = <String>[
    'መስከረም',
    'ጥቅምት',
    'ህዳር',
    'ታህሳስ',
    'ጥር',
    'የካቲት',
    'መጋቢት',
    'ሚያዝያ',
    'ግንቦት',
    'ሰኔ',
    'ሐምሌ',
    'ነሐሴ',
    'ጳጉሜ',
  ];

  static const List<String> _monthNamesTi = <String>[
    'መስከረም',
    'ጥቅምቲ',
    'ሕዳር',
    'ታሕሳስ',
    'ጥሪ',
    'ለካቲት',
    'መጋቢት',
    'ሚያዝያ',
    'ግንቦት',
    'ሰነ',
    'ሓምለ',
    'ነሓሰ',
    'ጳጉሜ',
  ];

  static const List<String> _weekdayNamesAm = <String>[
    'ሰኞ',
    'ማክሰኞ',
    'ረቡዕ',
    'ሐሙስ',
    'ዓርብ',
    'ቅዳሜ',
    'እሁድ',
  ];

  static const List<String> _weekdayNamesTi = <String>[
    'ሰኑይ',
    'ሰሉስ',
    'ረቡዕ',
    'ሓሙስ',
    'ዓርቢ',
    'ቀዳም',
    'ሰንበት',
  ];

  static const List<String> _weekdayNamesEn = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  static String monthName(int month, [String locale = 'en']) {
    final String norm = _normalizeLocale(locale);
    final List<String> list = switch (norm) {
      'am' => _monthNamesAm,
      'ti' => _monthNamesTi,
      _ => _monthNamesEn,
    };
    if (month < 1 || month > 13) return '$month';
    return list[month - 1];
  }

  static List<String> monthNames([String locale = 'en']) {
    final String norm = _normalizeLocale(locale);
    return switch (norm) {
      'am' => _monthNamesAm,
      'ti' => _monthNamesTi,
      _ => _monthNamesEn,
    };
  }

  static List<String> weekdayNames([String locale = 'en']) {
    final String norm = _normalizeLocale(locale);
    return switch (norm) {
      'am' => _weekdayNamesAm,
      'ti' => _weekdayNamesTi,
      _ => _weekdayNamesEn,
    };
  }

  static String weekdayName(int weekday, [String locale = 'en']) {
    final List<String> list = weekdayNames(locale);
    if (weekday < 1 || weekday > 7) return '$weekday';
    return list[weekday - 1];
  }

  static List<String> weekdayShortNames([String locale = 'en']) {
    final String norm = _normalizeLocale(locale);
    return switch (norm) {
      'am' => const <String>['ሰኞ', 'ማክ', 'ረቡ', 'ሐሙ', 'ዓር', 'ቅዳ', 'እሁ'],
      'ti' => const <String>['ሰኑ', 'ሰሉ', 'ረቡ', 'ሓሙ', 'ዓር', 'ቀዳ', 'ሰን'],
      _ => const <String>['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
    };
  }

  static EthiopianDate gregorianToEthiopian(DateTime greg) =>
      EthiopianDate.fromGregorian(greg);

  static DateTime ethiopianToGregorian(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
  ]) => EthiopianDate(year, month, day).toGregorian(hour, minute);

  static bool isValidEthiopianDate(int year, int month, int day) {
    if (year < 1 || month < 1 || month > 13) return false;
    final int maxDays = month == 13 ? (year % 4 == 3 ? 6 : 5) : 30;
    return day >= 1 && day <= maxDays;
  }

  /// Returns e.g. "Tikimt 12, 2018 ዓ/ም" or "ጥቅምት 12, 2018 ዓ/ም".
  static String formatEthiopian(DateTime greg, [String locale = 'en']) =>
      EthiopianDate.fromGregorian(greg).format(locale);

  /// Formats a Gregorian date with both calendars side by side.
  /// Example: "Mar 12, 2026 / መጋቢት 03, 2018 ዓ/ም".
  static String formatDual(DateTime greg, [String locale = 'en']) {
    const List<String> months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final String gregStr =
        '${months[greg.month - 1]} ${greg.day}, ${greg.year}';
    final EthiopianDate eth = EthiopianDate.fromGregorian(greg);
    final String month = monthName(eth.month, locale);
    final String dayStr = eth.day.toString().padLeft(2, '0');
    return '$gregStr / $month $dayStr, ${eth.year} ዓ/ም';
  }

  static String _normalizeLocale(String locale) {
    final String l = locale.toLowerCase().split('_').first;
    if (l == 'ti' || l == 'tir') return 'ti';
    if (l == 'am' || l == 'amh') return 'am';
    return 'en';
  }
}
