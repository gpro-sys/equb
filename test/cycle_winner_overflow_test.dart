import 'package:equb/data/app_database.dart';
import 'package:equb/data/app_settings.dart';
import 'package:equb/data/models.dart';
import 'package:equb/l10n/app_localizations.dart';
import 'package:equb/services/native_bridge.dart';
import 'package:equb/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppDatabase database;
  late AppState state;

  setUp(() async {
    sqfliteFfiInit();
    database = await AppDatabase.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    state = AppState(
      database: database,
      settings: AppSettings.defaults.copyWith(appLanguage: 'ti'),
      native: NativeBridge(),
    );
    await state.load();
  });

  tearDown(() async {
    state.dispose();
    await database.close();
  });

  Future<void> drawFirstCycle() async {
    final int firstId = await state.addMember(
      fullName: 'Abebe',
      phone: '0912345678',
    );
    final int secondId = await state.addMember(
      fullName: 'Kebede',
      phone: '0912345679',
    );
    final int groupId = await state.createGroup(
      name: 'Merkato',
      amountCents: 100000,
      frequency: EqubFrequency.weekly,
      startDate: DateTime(2026, 1, 5),
      entries: <MemberShareInput>[
        MemberShareInput(memberId: firstId, share: 1),
        MemberShareInput(memberId: secondId, share: 1),
      ],
    );
    final EqubGroup group = state.groupById(groupId)!;
    final EqubCycle cycle = state
        .cyclesFor(group.id)
        .firstWhere((EqubCycle cycle) => cycle.cycleNumber == 1);
    for (final Membership membership in state.membershipsFor(group.id)) {
      await state.setContributionPaid(
        group: group,
        membership: membership,
        cycle: cycle,
        paid: true,
      );
    }
    await state.drawWinner(group: group);
  }

  test('Tigrinya winner card strings translate correctly', () {
    const ti = AppLocalizations(Locale('ti'));
    expect(ti.translate('Payout pending'), 'ኣብ ትፅቢት ዘሎ ክፍሊት');
    expect(ti.translate('Payout paid'), 'ክፍሊት ተኸፊሉ');
    expect(ti.translate('Mark paid'), 'ተኸፊሉ ምልክት ግበር');
    expect(ti.translate('Send notice'), 'ምልክታ ስደድ');
  });

  test('Mark paid works on drawn cycle in Tigrinya', () async {
    await drawFirstCycle();

    // Mark paid works through the state layer.
    final EqubGroup group = state.groupById(1)!;
    await state.setCyclePayoutPaid(group: group, cycleNumber: 1, paid: true);
    expect(
      state.payoutsForCycle(group.id, 1).every((Payout p) => p.paid),
      isTrue,
    );
  });
}
