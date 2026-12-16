import 'package:equb/l10n/app_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('translates static labels', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    expect(am.translate('Equb Ledger'), 'የእቁብ መዝገብ');
    expect(ti.translate('Equb Ledger'), 'መዝገብ እቁብ');
    expect(am.translate('Members'), 'አባላት');
    expect(ti.translate('Members'), 'ኣባላት');
    expect(am.translate('Software Development Company'), isNotEmpty);
    expect(am.translate('Unknown proper name'), 'Unknown proper name');
  });

  test('translates dynamic labels and keeps numbers', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    expect(am.translate('3 members'), '3 አባላት');
    expect(ti.translate('3 members'), '3 ኣባላት');
    expect(am.translate('Cycle 2 · 1 unpaid'), contains('ዙር 2'));
    expect(ti.translate('Saved as +251911'), contains('+251911'));
  });

  test('translates the messages tabs and payout confirmation', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    expect(am.translate('Messaging'), isNot('Messaging'));
    expect(ti.translate('Messaging'), isNot('Messaging'));
    expect(am.translate('Recent'), isNot('Recent'));
    expect(ti.translate('Recent'), isNot('Recent'));
    expect(
      am.translate('Start from a template'),
      isNot('Start from a template'),
    );
    expect(
      ti.translate('Start from a template'),
      isNot('Start from a template'),
    );
    expect(am.translate('Payout paid'), isNot('Payout paid'));
    expect(ti.translate('Payout pending'), isNot('Payout pending'));
    expect(am.translate('Mark payout as paid?'), isNot('Mark payout as paid?'));
    expect(ti.translate('Mark payout as paid?'), isNot('Mark payout as paid?'));
  });

  test('translates settings and calendar options', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    for (final String label in <String>[
      'App permissions',
      'SMS, phone and contacts access',
      'Calendar',
      'Ethiopian',
      'Gregorian',
      'Select date',
      'Next month',
      'Previous month',
      'Review',
    ]) {
      expect(am.translate(label), isNot(label), reason: 'am: $label');
      expect(ti.translate(label), isNot(label), reason: 'ti: $label');
    }
  });

  test('translates dynamic payout and share sentences', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    final String confirmAm = am.translate(
      'Confirm that 1,000 ETB was handed over to Abebe. '
      'This settles the payout for cycle 2.',
    );
    expect(confirmAm, contains('1,000 ETB'));
    expect(confirmAm, contains('Abebe'));

    final String confirmTi = ti.translate(
      'Confirm that 1,000 ETB was handed over to Abebe. '
      'This settles the payout for cycle 2.',
    );
    expect(confirmTi, contains('1,000 ETB'));
    expect(confirmTi, isNot(contains('This settles')));

    expect(
      am.translate(
        'The spot keeps its full share and any payments already recorded.',
      ),
      isNot('The spot keeps its full share and any payments already recorded.'),
    );
    expect(
      ti.translate(
        'The spot keeps its full share and any payments already recorded.',
      ),
      isNot('The spot keeps its full share and any payments already recorded.'),
    );
  });

  test('English passes through unchanged', () {
    const AppLocalizations en = AppLocalizations(Locale('en'));

    expect(en.translate('Equb Ledger'), 'Equb Ledger');
    expect(en.translate('3 members'), '3 members');
  });
}
