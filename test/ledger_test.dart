import 'package:equb/data/app_database.dart';
import 'package:equb/data/app_settings.dart';
import 'package:equb/data/models.dart';
import 'package:equb/services/backup_service.dart';
import 'package:equb/state/app_state.dart';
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
    state = AppState(database: database, settings: AppSettings.defaults);
    await state.load();
  });

  tearDown(() async {
    await database.close();
  });

  Future<List<int>> addMembers(int count) async {
    final List<int> ids = <int>[];
    for (int i = 0; i < count; i++) {
      ids.add(
        await state.addMember(
          fullName: 'Member $i',
          phone: '09123456${i.toString().padLeft(2, '0')}',
        ),
      );
    }
    return ids;
  }

  Future<EqubGroup> groupById(int id) async {
    await state.load();
    return state.groups.firstWhere((EqubGroup group) => group.id == id);
  }

  Future<void> payAll(EqubGroup group, int cycleNumber) async {
    final EqubCycle cycle = state
        .cyclesFor(group.id)
        .firstWhere((EqubCycle cycle) => cycle.cycleNumber == cycleNumber);
    for (final Membership membership in state.membershipsFor(group.id)) {
      await state.setContributionPaid(
        group: group,
        membership: membership,
        cycle: cycle,
        paid: true,
      );
    }
  }

  test('creates cycles and tracks contributions', () async {
    final List<int> members = await addMembers(3);
    final int groupId = await state.createGroup(
      name: 'Merkato Weekly',
      amountCents: 100000,
      frequency: EqubFrequency.weekly,
      startDate: DateTime(2026, 1, 5),
      entries: <MemberShareInput>[
        for (final int id in members) MemberShareInput(memberId: id, share: 1),
      ],
    );
    final EqubGroup group = await groupById(groupId);

    expect(group.totalCycles, 3);
    expect(group.isActive, isTrue);
    expect(state.cyclesFor(groupId).length, 3);
    expect(state.potCents(group), 300000);
    expect(state.currentCycleFor(group)!.cycleNumber, 1);

    final EqubCycle cycle = state.currentCycleFor(group)!;
    final Membership membership = state.membershipsFor(groupId).first;
    await state.setContributionPaid(
      group: group,
      membership: membership,
      cycle: cycle,
      paid: true,
    );

    expect(state.collectedForCycle(group, 1), 100000);
    expect(state.paidCountForCycle(group, 1), 1);
    expect(state.unpaidForCycle(group, 1).length, 2);
    expect(
      state.statusFor(group: group, membership: membership, cycle: cycle),
      EqubMembershipStatus.paid,
    );

    await state.setContributionPaid(
      group: group,
      membership: membership,
      cycle: cycle,
      paid: false,
    );
    expect(state.collectedForCycle(group, 1), 0);
  });

  test('draws a random winner and consumes a payout turn', () async {
    final List<int> members = await addMembers(3);
    final int groupId = await state.createGroup(
      name: 'Bole Equb',
      amountCents: 50000,
      frequency: EqubFrequency.weekly,
      startDate: DateTime(2026, 1, 5),
      entries: <MemberShareInput>[
        for (final int id in members) MemberShareInput(memberId: id, share: 1),
      ],
    );
    final EqubGroup group = await groupById(groupId);

    await expectLater(
      state.drawWinner(group: group),
      throwsA(isA<EqubValidationException>()),
    );
    await payAll(group, 1);
    final DrawOutcome outcome = await state.drawWinner(group: group);
    expect(outcome.cycleNumber, 1);
    expect(outcome.isManual, isFalse);
    expect(outcome.payouts.length, 1);
    expect(outcome.totalCents, 150000);
    expect(outcome.winners.length, 1);
    expect(outcome.payouts.single.paid, isFalse);

    final EqubGroup updated = await groupById(groupId);
    expect(updated.totalCycles, 3);
    expect(state.currentCycleFor(updated)!.cycleNumber, 2);
    expect(state.payoutsForCycle(groupId, 1).length, 1);
    expect(state.membershipById(outcome.winners.first.id)!.wonUnits, 2);
    expect(state.eligibleCandidates(updated).length, 2);

    await state.setCyclePayoutPaid(group: updated, cycleNumber: 1, paid: true);
    expect(state.payoutsForCycle(groupId, 1).single.paid, isTrue);
    expect(state.totalPaidOut(), 150000);
    await state.setCyclePayoutPaid(group: updated, cycleNumber: 1, paid: false);
    expect(state.payoutsForCycle(groupId, 1).single.paid, isFalse);
    expect(state.totalPaidOut(), 0);
    expect(state.pendingPayoutsCents(), 150000);
  });

  test('pairs half shares and splits the pot on a manual draw', () async {
    final List<int> members = await addMembers(3);
    final int groupId = await state.createGroup(
      name: 'Half Share Equb',
      amountCents: 100000,
      frequency: EqubFrequency.monthly,
      startDate: DateTime(2026, 1, 10),
      entries: <MemberShareInput>[
        MemberShareInput(memberId: members[0], share: 0.5),
        MemberShareInput(memberId: members[1], share: 0.5),
        MemberShareInput(memberId: members[2], share: 1),
      ],
    );
    final EqubGroup group = await groupById(groupId);
    final List<Membership> memberships = state.membershipsFor(groupId);
    final List<Membership> halves = memberships
        .where((Membership membership) => membership.isHalf)
        .toList();

    expect(group.totalCycles, 2);
    expect(halves, hasLength(2));
    expect(halves[0].pairId, halves[1].id);
    expect(halves[1].pairId, halves[0].id);
    expect(state.potCents(group), 200000);
    expect(state.eligibleCandidates(group).length, 2);

    await payAll(group, 1);
    final DrawOutcome outcome = await state.drawWinner(
      group: group,
      manualMembershipId: halves.first.id,
    );

    expect(outcome.isManual, isTrue);
    expect(outcome.payouts, hasLength(2));
    expect(outcome.totalCents, 200000);
    expect(outcome.payouts.every((Payout payout) => payout.isManual), isTrue);
    expect(
      outcome.payouts.map((Payout payout) => payout.amountCents).toList(),
      <int>[100000, 100000],
    );

    final EqubGroup updated = await groupById(groupId);
    expect(state.currentCycleFor(updated)!.cycleNumber, 2);
    expect(state.eligibleCandidates(updated).length, 1);
    expect(
      state
          .membershipsFor(groupId)
          .where((Membership membership) => membership.isHalf)
          .every((Membership membership) => membership.remainingUnits == 0),
      isTrue,
    );
  });

  test('completes the group after the final draw', () async {
    final List<int> members = await addMembers(2);
    final int groupId = await state.createGroup(
      name: 'Two Cycle Equb',
      amountCents: 25000,
      frequency: EqubFrequency.daily,
      startDate: DateTime(2026, 1, 5),
      entries: <MemberShareInput>[
        for (final int id in members) MemberShareInput(memberId: id, share: 1),
      ],
    );

    await payAll(await groupById(groupId), 1);
    await state.drawWinner(group: await groupById(groupId));
    await payAll(await groupById(groupId), 2);
    await state.drawWinner(group: await groupById(groupId));

    final EqubGroup completed = await groupById(groupId);
    expect(completed.isCompleted, isTrue);
    expect(state.currentCycleFor(completed), isNull);
    expect(state.drawnCyclesFor(completed), 2);
    await expectLater(
      state.drawWinner(group: completed),
      throwsA(isA<EqubValidationException>()),
    );
  });

  test('backup round-trip restores the whole ledger', () async {
    final List<int> members = await addMembers(2);
    final int groupId = await state.createGroup(
      name: 'Backup Equb',
      amountCents: 40000,
      frequency: EqubFrequency.weekly,
      startDate: DateTime(2026, 2, 2),
      entries: <MemberShareInput>[
        for (final int id in members) MemberShareInput(memberId: id, share: 1),
      ],
    );
    final EqubGroup group = await groupById(groupId);
    final EqubCycle cycle = state.currentCycleFor(group)!;
    await payAll(group, cycle.cycleNumber);
    await state.drawWinner(group: group);

    final String json = await state.exportBackupJson();
    expect(json, contains(BackupService.appMarker));
    final int groupsBefore = state.groups.length;
    final int membersBefore = state.members.length;
    final int contributionsBefore = state.contributions.length;
    final int payoutsBefore = state.payouts.length;

    await state.eraseLedger();
    expect(state.groups, isEmpty);
    expect(state.members, isEmpty);

    await state.restoreBackup(json);
    expect(state.groups.length, groupsBefore);
    expect(state.members.length, membersBefore);
    expect(state.contributions.length, contributionsBefore);
    expect(state.payouts.length, payoutsBefore);
    expect(state.groups.first.name, 'Backup Equb');
    expect(state.buildGroupCsv(state.groups.first), contains('Backup Equb'));

    await expectLater(
      state.restoreBackup('{"app":"other","version":1}'),
      throwsA(isA<BackupException>()),
    );
    await expectLater(
      state.restoreBackup('not json'),
      throwsA(isA<BackupException>()),
    );
  });
}
