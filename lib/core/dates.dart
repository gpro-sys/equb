/// Date helpers for Equb cycles, with Ethiopian/Gregorian display support.
library;

import 'package:intl/intl.dart';

import 'ethiopian_date.dart';

enum CalendarSystem { ethiopian, gregorian }

final DateFormat _date = DateFormat('MMM d, y');
final DateFormat _shortDate = DateFormat('MMM d');
final DateFormat _full = DateFormat('EEE, MMM d, y');

CalendarSystem _calendar = CalendarSystem.ethiopian;
String _language = 'en';

/// Applies the user's calendar and language choice to every date rendered by
/// the formatting helpers below.
void configureDateFormatting({
  required String calendar,
  required String language,
}) {
  _calendar = calendar == 'gregorian'
      ? CalendarSystem.gregorian
      : CalendarSystem.ethiopian;
  _language = language;
}

CalendarSystem get currentCalendar => _calendar;

bool get usesEthiopianCalendar => _calendar == CalendarSystem.ethiopian;

String formatDate(DateTime value) {
  if (!usesEthiopianCalendar) return _date.format(value);
  return EthiopianDateHelper.formatEthiopian(value, _language);
}

String formatShortDate(DateTime value) {
  if (!usesEthiopianCalendar) return _shortDate.format(value);
  final EthiopianDate eth = EthiopianDate.fromGregorian(value);
  return '${EthiopianDateHelper.monthName(eth.month, _language)} ${eth.day}';
}

String formatFullDate(DateTime value) {
  if (!usesEthiopianCalendar) return _full.format(value);
  final EthiopianDate eth = EthiopianDate.fromGregorian(value);
  return '${EthiopianDateHelper.weekdayName(value.weekday, _language)}, '
      '${EthiopianDateHelper.monthName(eth.month, _language)} ${eth.day}, '
      '${eth.year} ዓ/ም';
}

/// Shows the date in both calendars, e.g. "ጥቅምት 19, 2017 ዓ/ም (2024-10-29)".
String formatDualDate(DateTime value) {
  if (usesEthiopianCalendar) {
    return EthiopianDate.fromGregorian(value).formatDual(_language);
  }
  return EthiopianDateHelper.formatDual(value, _language);
}

/// Example: "ጥቅምት 19, 2017 ዓ/ም".
String formatEthiopianDate(DateTime value, [String? language]) =>
    EthiopianDateHelper.formatEthiopian(value, language ?? _language);

DateTime dateOnly(DateTime value) =>
    DateTime(value.year, value.month, value.day);

bool isPast(DateTime value) {
  final DateTime today = dateOnly(DateTime.now());
  return dateOnly(value).isBefore(today);
}

/// Adds whole calendar months, clamping to the last valid day.
DateTime addMonths(DateTime from, int months) {
  final int target = from.month + months;
  final int year = from.year + (target - 1) ~/ 12;
  final int month = (target - 1) % 12 + 1;
  final int lastDay = DateTime(year, month + 1, 0).day;
  final int day = from.day > lastDay ? lastDay : from.day;
  return DateTime(year, month, day);
}
