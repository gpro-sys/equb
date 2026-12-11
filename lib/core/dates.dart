/// Date helpers for Equb cycles.
library;

import 'package:intl/intl.dart';

final DateFormat _date = DateFormat('MMM d, y');
final DateFormat _shortDate = DateFormat('MMM d');
final DateFormat _full = DateFormat('EEE, MMM d, y');

String formatDate(DateTime value) => _date.format(value);
String formatShortDate(DateTime value) => _shortDate.format(value);
String formatFullDate(DateTime value) => _full.format(value);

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
