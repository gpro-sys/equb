import 'package:equb/core/dates.dart';
import 'package:equb/core/ethiopian_date.dart';
import 'package:equb/core/money.dart';
import 'package:equb/core/phone.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('phone normalisation', () {
    test('normalises common Ethiopian formats', () {
      expect(normalizePhone('0912 345 678'), '+251912345678');
      expect(normalizePhone('912345678'), '+251912345678');
      expect(normalizePhone('+251 912 345 678'), '+251912345678');
      expect(normalizePhone('00251912345678'), '00251912345678');
    });

    test('keeps international numbers usable', () {
      expect(normalizePhone('+1 (202) 555-0147'), '+12025550147');
      expect(normalizePhone(''), '');
    });

    test('validates and formats for display', () {
      expect(isValidPhone('0912345678'), isTrue);
      expect(isValidPhone('123'), isFalse);
      expect(displayPhone('+251912345678'), '0912 345 678');
    });
  });

  group('money', () {
    test('parses user-entered amounts to santim', () {
      expect(parseMoneyToCents('1,000'), 100000);
      expect(parseMoneyToCents('1000.50'), 100050);
      expect(parseMoneyToCents('ETB 2 500'), 250000);
      expect(parseMoneyToCents('12.345'), 1235);
      expect(parseMoneyToCents('-5'), isNull);
      expect(parseMoneyToCents('abc'), isNull);
    });

    test('formats whole and fractional amounts', () {
      expect(formatMoney(100000), '1,000 ETB');
      expect(formatMoney(100050), '1,000.50 ETB');
      expect(formatAmount(2500), '25');
      expect(formatMoney(100000, withCurrency: false), '1,000');
    });
  });

  group('dates', () {
    test('adds months while clamping the day', () {
      expect(addMonths(DateTime(2026, 1, 31), 1), DateTime(2026, 2, 28));
      expect(addMonths(DateTime(2026, 12, 15), 2), DateTime(2027, 2, 15));
    });

    test('dateOnly removes the time part', () {
      expect(dateOnly(DateTime(2026, 12, 11, 22, 30)), DateTime(2026, 12, 11));
    });
  });

  group('ethiopian calendar', () {
    test('converts Gregorian to Ethiopian and back (1 Meskerem 2017)', () {
      // Ethiopian New Year (1 Meskerem 2017) falls on Gregorian 2024-09-11.
      final EthiopianDate eth = EthiopianDateHelper.gregorianToEthiopian(
        DateTime(2024, 9, 11),
      );
      expect(eth.year, 2017);
      expect(eth.month, 1);
      expect(eth.day, 1);
      expect(eth.toGregorian(), DateTime(2024, 9, 11));
    });

    test('round-trips Gregorian -> Ethiopian -> Gregorian', () {
      final List<DateTime> dates = <DateTime>[
        DateTime(2026, 1, 5),
        DateTime(2026, 12, 14),
        DateTime(2025, 1, 1),
        DateTime(2024, 9, 11),
      ];
      for (final DateTime greg in dates) {
        final EthiopianDate eth = EthiopianDate.fromGregorian(greg);
        expect(eth.toGregorian(), greg);
      }
    });

    test('Ethiopian date formatting shows dual calendar', () {
      final DateTime greg = DateTime(2024, 10, 29);
      final EthiopianDate eth = EthiopianDate.fromGregorian(greg);
      expect(eth.formatDual(), contains('19'));
      expect(eth.formatDual(), contains('2017'));
      expect(eth.formatDual(), contains('2024-10-29'));
    });

    test('validates Ethiopian dates including Pagume leap year', () {
      expect(EthiopianDateHelper.isValidEthiopianDate(2017, 13, 5), isTrue);
      // Non-leap year Pagume has only 5 days.
      expect(EthiopianDateHelper.isValidEthiopianDate(2018, 13, 6), isFalse);
      expect(EthiopianDateHelper.isValidEthiopianDate(2018, 13, 5), isTrue);
      expect(EthiopianDateHelper.isValidEthiopianDate(2017, 0, 1), isFalse);
      expect(EthiopianDateHelper.isValidEthiopianDate(2017, 14, 1), isFalse);
    });

    test('month names in English and Amharic', () {
      expect(EthiopianDateHelper.monthName(1, 'en'), 'Meskerem');
      expect(EthiopianDateHelper.monthName(1, 'am'), 'መስከረም');
      expect(EthiopianDateHelper.monthName(13, 'en'), 'Pagume');
    });
  });

  group('calendar preference formatting', () {
    setUp(() {
      configureDateFormatting(calendar: 'ethiopian', language: 'en');
    });

    tearDown(() {
      configureDateFormatting(calendar: 'ethiopian', language: 'en');
    });

    test('formatShortDate shows Ethiopian month/day', () {
      final String result = formatShortDate(DateTime(2024, 10, 29));
      expect(result, contains('Tikimt'));
      expect(result, contains('19'));
    });

    test('formatDualDate shows both calendars', () {
      final String result = formatDualDate(DateTime(2024, 10, 29));
      expect(result, contains('Tikimt'));
      expect(result, contains('19'));
      expect(result, contains('2017'));
      expect(result, contains('2024-10-29'));
    });

    test('switching to Gregorian shows plain month/day', () {
      configureDateFormatting(calendar: 'gregorian', language: 'en');
      final String result = formatShortDate(DateTime(2024, 10, 29));
      expect(result, 'Oct 29');
    });
  });
}
