import 'package:equb/l10n/app_localizations.dart';
import 'package:equb/l10n/app_strings_am.dart';
import 'package:equb/l10n/app_strings_ti.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('translates static labels', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    expect(am.translate('Equb Ledger'), 'የእቁብ መዝገብ');
    expect(ti.translate('Equb Ledger'), 'መዝገብ ዕቁብ');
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

    for (final String label in <String>[
      'Sent',
      'Failed',
      'Opened in SMS app',
      'Retry',
      'Retry all',
      'Retry failed',
      'Retry all failed (2)',
      'Retry failed (2)',
      'Unknown Equb',
      'Basics',
      'Back',
      'Next',
      'Select at least two full shares.',
    ]) {
      expect(am.translate(label), isNot(label), reason: 'am: $label');
      expect(ti.translate(label), isNot(label), reason: 'ti: $label');
    }
  });

  test('translates settings and calendar options', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    for (final String label in <String>[
      'App permissions',
      'SMS, phone and contacts access',
      'Calendar',
      'Geez',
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
    expect(confirmAm, contains('1,000 ብር'));
    expect(confirmAm, contains('Abebe'));

    final String confirmTi = ti.translate(
      'Confirm that 1,000 ETB was handed over to Abebe. '
      'This settles the payout for cycle 2.',
    );
    expect(confirmTi, contains('1,000 ብር'));
    expect(confirmTi, isNot(contains('This settles')));

    expect(am.translate('1,000 ETB'), '1,000 ብር');
    expect(ti.translate('1,000 ETB'), '1,000 ብር');

    for (final String sharePhrase in <String>[
      'full share',
      'half share',
      'double share',
    ]) {
      final String spotAm = am.translate(
        'The spot keeps its $sharePhrase and any payments already recorded.',
      );
      final String spotTi = ti.translate(
        'The spot keeps its $sharePhrase and any payments already recorded.',
      );
      expect(spotAm, isNot(contains(sharePhrase)));
      expect(spotTi, isNot(contains(sharePhrase)));
    }

    expect(am.translate('2 members · 2 shares'), '2 አባላት · 2 ድርሻ');
    expect(ti.translate('2 members · 2 shares'), '2 ኣባላት · 2 ድርሻ');
    expect(am.translate('3 members · 2.5 shares'), '3 አባላት · 2.5 ድርሻ');
    expect(ti.translate('3 members · 2.5 shares'), '3 ኣባላት · 2.5 ድርሻ');

    for (final String shareWord in <String>['half', 'full', 'double']) {
      expect(am.translate('Share $shareWord'), isNot(contains(shareWord)));
      expect(ti.translate('Share $shareWord'), isNot(contains(shareWord)));
    }

    expect(am.translate('Day 15'), 'ቀን 15');
    expect(ti.translate('Day 15'), 'መዓልቲ 15');
    expect(am.translate('1 member'), '1 አባል');
    expect(ti.translate('1 member'), '1 ኣባል');
    expect(am.translate('1 contact imported.'), '1 አባል ተጨምሯል።');
    expect(ti.translate('1 contact imported.'), '1 ኣባል ተወሲኹ።');
    expect(am.translate('Retry all failed (2)'), 'ያልተላኩትን ሁሉንም እንደገና ላክ (2)');
    expect(ti.translate('Retry all failed (2)'), 'ዘይተላእኩ ኩሎም ደጊምካ ስደድ (2)');
    expect(ti.translate('Retry failed (2)'), 'ዘይተላእኩ ደጊምካ ስደድ (2)');
    expect(ti.translate('Retry'), 'ደጊምካ ስደድ');
    expect(ti.translate('Unknown Equb'), 'ዘይተፈልጠ ዕቁብ');
  });

  test('Amharic and Tigrinya dictionaries maintain key parity', () {
    expect(appStringsAm.keys.toSet(), appStringsTi.keys.toSet());
    for (final MapEntry<String, String> entry in appStringsTi.entries) {
      expect(entry.value, isNot(contains('ድሮ')), reason: entry.key);
      expect(entry.value, isNot(contains('እንደገና')), reason: entry.key);
    }
    expect(
      const AppLocalizations(
        Locale('ti'),
      ).translate('2 imported · 1 skipped (already saved or invalid).'),
      isNot(contains('ድሮ')),
    );
    expect(
      const AppLocalizations(Locale('ti')).translate(
        'The spot keeps its full share and any payments already recorded.',
      ),
      isNot(contains('ድሮ')),
    );
  });

  test('translates validation, dialog and platform messages', () {
    const AppLocalizations am = AppLocalizations(Locale('am'));
    const AppLocalizations ti = AppLocalizations(Locale('ti'));

    for (final String label in <String>[
      'OK',
      'ETB',
      'Equb could not open its local ledger.',
      'Members can only be removed before the first payment or draw. Replace the member instead.',
      'A member who has already won cannot be removed.',
      'An Equb needs at least two full shares. Delete the Equb instead.',
      'Half-share members must be removed in pairs so every cycle has a full pot.',
      'A member who has already won cannot be replaced.',
      'That member no longer exists.',
      'This cycle is already drawn. Payments are locked.',
      'Another permission request is open.',
      'Address and body are required.',
      'SMS permission was not granted.',
      'SMS could not be queued.',
      'No SMS app found.',
      'Contacts permission was not granted.',
      'Could not read contacts.',
      'Content is required.',
      'A file picker is already open.',
      'Could not write file.',
      'Could not read file.',
    ]) {
      expect(am.translate(label), isNot(label), reason: 'am: $label');
      expect(ti.translate(label), isNot(label), reason: 'ti: $label');
    }

    expect(am.translate('Remove Abebe?'), isNot('Remove Abebe?'));
    expect(am.translate('Remove Abebe?'), contains('Abebe'));
    expect(ti.translate('Replace Abebe'), contains('Abebe'));
    expect(am.translate('3 selected'), contains('3'));
    expect(ti.translate('3 selected'), contains('3'));
    expect(
      am.translate('Backup table "payouts" is malformed.'),
      contains('payouts'),
    );
    expect(
      ti.translate('Backup table "payouts" has a bad row.'),
      contains('payouts'),
    );
    expect(
      am.translate(
        'All members must pay before the draw. 1 member is still unpaid.',
      ),
      contains('1'),
    );
    expect(
      ti.translate(
        'All members must pay before the draw. 2 members are still unpaid.',
      ),
      contains('2'),
    );
  });

  test('English passes through unchanged', () {
    const AppLocalizations en = AppLocalizations(Locale('en'));

    expect(en.translate('Equb Ledger'), 'Equb Ledger');
    expect(en.translate('3 members'), '3 members');
  });
}
