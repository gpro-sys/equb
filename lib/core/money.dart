/// Money helpers. Every amount is stored as integer santim (1 ETB = 100).
library;

import 'package:intl/intl.dart';

final NumberFormat _whole = NumberFormat('#,##0', 'en');
final NumberFormat _decimal = NumberFormat('#,##0.00', 'en');

/// Formats [cents] as ETB, dropping `.00` for whole amounts.
String formatMoney(
  int cents, {
  String currency = 'ETB',
  bool withCurrency = true,
}) {
  final bool whole = cents % 100 == 0;
  final String value = whole
      ? _whole.format(cents ~/ 100)
      : _decimal.format(cents / 100);
  return withCurrency ? '$value $currency' : value;
}

/// Formats a bare number (no currency), useful inside fields.
String formatAmount(int cents) => formatMoney(cents, withCurrency: false);

/// Parses a user-entered money string into santim.
///
/// Accepts `1,000`, `1000.50`, `ETB 2 500` and returns null for invalid or
/// negative values.
int? parseMoneyToCents(String input) {
  final String cleaned = input
      .replaceAll(RegExp(r'[,\s]'), '')
      .replaceAll(RegExp(r'(ETB|Br|ብር)', caseSensitive: false), '');
  if (cleaned.isEmpty) return null;
  final double? value = double.tryParse(cleaned);
  if (value == null || value < 0 || !value.isFinite) return null;
  return (value * 100).round();
}
