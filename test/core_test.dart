import 'package:equb/core/dates.dart';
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
}
