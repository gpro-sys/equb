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

  test('English passes through unchanged', () {
    const AppLocalizations en = AppLocalizations(Locale('en'));

    expect(en.translate('Equb Ledger'), 'Equb Ledger');
    expect(en.translate('3 members'), '3 members');
  });
}
