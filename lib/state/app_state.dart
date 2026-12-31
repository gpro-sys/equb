/// The single source of truth for the local Equb ledger.
library;

import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:sqflite/sqflite.dart';

import '../core/dates.dart';
import '../core/money.dart';
import '../core/phone.dart';
import '../data/app_database.dart';
import '../data/app_settings.dart';
import '../data/models.dart';
import '../services/backup_service.dart';
import '../services/native_bridge.dart';

class EqubValidationException implements Exception {
  const EqubValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class DuplicateMemberException implements Exception {
  const DuplicateMemberException(this.member);

  final Member member;
}

class MemberShareInput {
  const MemberShareInput({required this.memberId, required this.share});

  final int memberId;
  final double share;
}

class ContributionChange {
  const ContributionChange({
    required this.group,
    required this.membership,
    required this.cycle,
    required this.paid,
    required this.amountCents,
  });

  final EqubGroup group;
  final Membership membership;
  final EqubCycle cycle;
  final bool paid;
  final int amountCents;
}

class AppState extends ChangeNotifier {
  AppState({
    required this.database,
    required AppSettings settings,
    NativeBridge? native,
  }) : _settings = settings,
       native = native ?? NativeBridge() {
    configureDateFormatting(
      calendar: settings.calendar,
      language: settings.appLanguage,
    );
  }

  final AppDatabase database;
  final NativeBridge native;

  AppSettings _settings;
  AppSettings get settings => _settings;

  List<Member> members = <Member>[];
  List<EqubGroup> groups = <EqubGroup>[];
  List<Membership> memberships = <Membership>[];
  List<EqubCycle> cycles = <EqubCycle>[];
  List<Contribution> contributions = <Contribution>[];
  List<Payout> payouts = <Payout>[];
  List<SmsTemplate> templates = <SmsTemplate>[];
  List<SmsLog> smsLogs = <SmsLog>[];
  bool ready = false;

  Database get db => database.db;

  static const List<double> allowedShares = <double>[0.5, 1, 2];

  // --------------------------------- Load --------------------------------

  Future<void> load() async {
    final List<Member> loadedMembers = (await db.query(
      'members',
      orderBy: 'full_name COLLATE NOCASE ASC',
    )).map(Member.fromMap).toList();
    final List<EqubGroup> loadedGroups = (await db.query(
      'equb_groups',
      orderBy: "CASE status WHEN 'active' THEN 0 ELSE 1 END, created_at DESC",
    )).map(EqubGroup.fromMap).toList();
    final List<Membership> loadedMemberships = (await db.rawQuery('''
          SELECT em.*,
                 m.full_name AS member_name,
                 m.phone AS member_phone,
                 m.note AS member_note
          FROM equb_members em
          JOIN members m ON m.id = em.member_id
          ORDER BY em.id ASC
        ''')).map(Membership.fromMap).toList();
    final List<EqubCycle> loadedCycles = (await db.query(
      'cycles',
      orderBy: 'equb_id ASC, cycle_number ASC',
    )).map(EqubCycle.fromMap).toList();
    final List<Contribution> loadedContributions = (await db.query(
      'contributions',
      orderBy: 'cycle_number ASC, equb_member_id ASC',
    )).map(Contribution.fromMap).toList();
    final List<Payout> loadedPayouts = (await db.query(
      'payouts',
      orderBy: 'cycle_number ASC, id ASC',
    )).map(Payout.fromMap).toList();
    final List<SmsTemplate> loadedTemplates = (await db.query(
      'sms_templates',
      orderBy: 'kind ASC, id ASC',
    )).map(SmsTemplate.fromMap).toList();
    final List<SmsLog> loadedLogs = (await db.query(
      'sms_log',
      orderBy: 'created_at DESC, id DESC',
    )).map(SmsLog.fromMap).toList();

    members = loadedMembers;
    groups = loadedGroups;
    memberships = loadedMemberships;
    cycles = loadedCycles;
    contributions = loadedContributions;
    payouts = loadedPayouts;
    templates = loadedTemplates;
    smsLogs = loadedLogs;
    ready = true;
    notifyListeners();
  }

  // ------------------------------- Lookups -------------------------------

  List<Membership> membershipsFor(int equbId) =>
      memberships.where((Membership m) => m.equbId == equbId).toList();

  List<EqubCycle> cyclesFor(int equbId) =>
      cycles.where((EqubCycle c) => c.equbId == equbId).toList();

  List<Contribution> contributionsForCycle(int equbId, int cycleNumber) =>
      contributions
          .where(
            (Contribution c) =>
                c.equbId == equbId && c.cycleNumber == cycleNumber,
          )
          .toList();

  List<Payout> payoutsForCycle(int equbId, int cycleNumber) => payouts
      .where((Payout p) => p.equbId == equbId && p.cycleNumber == cycleNumber)
      .toList();

  Contribution? contributionFor(int membershipId, int cycleNumber) {
    for (final Contribution contribution in contributions) {
      if (contribution.membershipId == membershipId &&
          contribution.cycleNumber == cycleNumber) {
        return contribution;
      }
    }
    return null;
  }

  Membership? membershipById(int id) {
    for (final Membership membership in memberships) {
      if (membership.id == id) return membership;
    }
    return null;
  }

  EqubGroup? groupById(int id) {
    for (final EqubGroup group in groups) {
      if (group.id == id) return group;
    }
    return null;
  }

  Member? memberById(int id) {
    for (final Member member in members) {
      if (member.id == id) return member;
    }
    return null;
  }

  List<EqubGroup> groupsForMember(int memberId) {
    final Set<int> ids = <int>{
      for (final Membership membership in memberships)
        if (membership.memberId == memberId) membership.equbId,
    };
    return groups.where((EqubGroup g) => ids.contains(g.id)).toList();
  }

  EqubCycle? currentCycleFor(EqubGroup group) {
    for (final EqubCycle cycle in cyclesFor(group.id)) {
      if (!cycle.isDrawn) return cycle;
    }
    return null;
  }

  int drawnCyclesFor(EqubGroup group) =>
      cyclesFor(group.id).where((EqubCycle c) => c.isDrawn).length;

  /// The full expected pot for one cycle.
  int potCents(EqubGroup group) {
    int total = 0;
    for (final Membership membership in membershipsFor(group.id)) {
      total += membership.expectedCents(group.amountCents);
    }
    return total;
  }

  int collectedForCycle(EqubGroup group, int cycleNumber) {
    int total = 0;
    for (final Contribution contribution in contributionsForCycle(
      group.id,
      cycleNumber,
    )) {
      total += contribution.amountCents;
    }
    return total;
  }

  int paidCountForCycle(EqubGroup group, int cycleNumber) {
    final int total = membershipsFor(group.id).length;
    return total - unpaidForCycle(group, cycleNumber).length;
  }

  /// A member counts as unpaid until the contribution covers their full share;
  /// partial payments stay collectible.
  List<Membership> unpaidForCycle(EqubGroup group, int cycleNumber) =>
      membershipsFor(group.id).where((Membership m) {
        final Contribution? contribution = contributionFor(m.id, cycleNumber);
        if (contribution == null) return true;
        return contribution.amountCents < m.expectedCents(group.amountCents);
      }).toList();

  /// Whether every member has fully paid [cycleNumber].
  bool isCycleFullyPaid(EqubGroup group, int cycleNumber) =>
      unpaidForCycle(group, cycleNumber).isEmpty;

  bool groupHasActivity(int equbId) =>
      contributions.any((Contribution c) => c.equbId == equbId) ||
      payouts.any((Payout p) => p.equbId == equbId);

  int totalCollected() => contributions.fold<int>(
    0,
    (int sum, Contribution c) => sum + c.amountCents,
  );

  /// Only settled payouts leave the group's cash box.
  int totalPaidOut() => payouts
      .where((Payout payout) => payout.paid)
      .fold<int>(0, (int sum, Payout p) => sum + p.amountCents);

  int pendingPayoutsCents() => payouts
      .where((Payout payout) => !payout.paid)
      .fold<int>(0, (int sum, Payout p) => sum + p.amountCents);

  EqubMembershipStatus statusFor({
    required EqubGroup group,
    required Membership membership,
    required EqubCycle? cycle,
  }) {
    if (cycle == null) return EqubMembershipStatus.complete;
    final Contribution? contribution = contributionFor(
      membership.id,
      cycle.cycleNumber,
    );
    if (contribution != null) {
      return contribution.amountCents <
              membership.expectedCents(group.amountCents)
          ? EqubMembershipStatus.partial
          : EqubMembershipStatus.paid;
    }
    return isPast(cycle.dueDate)
        ? EqubMembershipStatus.late
        : EqubMembershipStatus.pending;
  }

  // ------------------------------- Members -------------------------------

  Future<int> addMember({
    required String fullName,
    required String phone,
    String? note,
  }) async {
    final String name = fullName.trim();
    if (name.isEmpty) throw const EqubValidationException('Enter a name.');
    if (!isValidPhone(phone)) {
      throw const EqubValidationException('Enter a valid phone number.');
    }
    final String normalized = normalizePhone(phone);
    for (final Member member in members) {
      if (member.phone == normalized) {
        throw DuplicateMemberException(member);
      }
    }
    final int id = await db.insert('members', <String, Object?>{
      'full_name': name,
      'phone': normalized,
      'note': note?.trim().isEmpty == true ? null : note?.trim(),
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await load();
    return id;
  }

  Future<void> updateMember(
    Member member, {
    required String fullName,
    required String phone,
    String? note,
  }) async {
    final String name = fullName.trim();
    if (name.isEmpty) throw const EqubValidationException('Enter a name.');
    if (!isValidPhone(phone)) {
      throw const EqubValidationException('Enter a valid phone number.');
    }
    final String normalized = normalizePhone(phone);
    for (final Member other in members) {
      if (other.id != member.id && other.phone == normalized) {
        throw DuplicateMemberException(other);
      }
    }
    await db.update(
      'members',
      <String, Object?>{
        'full_name': name,
        'phone': normalized,
        'note': note?.trim().isEmpty == true ? null : note?.trim(),
      },
      where: 'id = ?',
      whereArgs: <Object?>[member.id],
    );
    await load();
  }

  // -------------------------------- Equbs --------------------------------

  Future<int> createGroup({
    required String name,
    required int amountCents,
    required EqubFrequency frequency,
    required DateTime startDate,
    required List<MemberShareInput> entries,
  }) async {
    final String groupName = name.trim();
    if (groupName.isEmpty) {
      throw const EqubValidationException('Enter a group name.');
    }
    if (amountCents <= 0) {
      throw const EqubValidationException('Enter a contribution amount.');
    }
    if (entries.isEmpty) {
      throw const EqubValidationException('Select at least two shares.');
    }
    final Set<int> memberIds = <int>{};
    double totalShares = 0;
    for (final MemberShareInput entry in entries) {
      if (!memberIds.add(entry.memberId)) {
        throw const EqubValidationException('A member is selected twice.');
      }
      if (!allowedShares.contains(entry.share)) {
        throw const EqubValidationException('Unsupported share size.');
      }
      totalShares += entry.share;
    }
    if (totalShares < 2) {
      throw const EqubValidationException(
        'An Equb needs at least two full shares.',
      );
    }
    final int cycleCount = totalShares.round();
    if ((totalShares - cycleCount).abs() > 0.0001) {
      throw const EqubValidationException(
        'Half-share members must be added in pairs so every cycle has a full pot.',
      );
    }
    if (cycleCount > 500) {
      throw const EqubValidationException('That is too many cycles.');
    }

    final String placeholders = List<String>.filled(
      memberIds.length,
      '?',
    ).join(',');
    final List<Map<String, Object?>> memberRows = await db.query(
      'members',
      columns: <String>['id'],
      where: 'id IN ($placeholders)',
      whereArgs: memberIds.toList(),
    );
    if (memberRows.length != memberIds.length) {
      throw const EqubValidationException(
        'One of the members no longer exists.',
      );
    }

    final int now = DateTime.now().millisecondsSinceEpoch;
    final DateTime start = dateOnly(startDate);
    late int groupId;
    await db.transaction((Transaction txn) async {
      groupId = await txn.insert('equb_groups', <String, Object?>{
        'name': groupName,
        'amount_cents': amountCents,
        'frequency': frequency.dbValue,
        'start_date': start.millisecondsSinceEpoch,
        'total_cycles': cycleCount,
        'status': 'active',
        'created_at': now,
      });
      for (final MemberShareInput entry in entries) {
        await txn.insert('equb_members', <String, Object?>{
          'equb_id': groupId,
          'member_id': entry.memberId,
          'share': entry.share,
          'pair_id': null,
          'won_units': 0,
          'created_at': now,
        });
      }
      await _pairHalfShares(txn, groupId);
      for (int i = 0; i < cycleCount; i++) {
        await txn.insert('cycles', <String, Object?>{
          'equb_id': groupId,
          'cycle_number': i + 1,
          'due_date': frequency.addTo(start, i).millisecondsSinceEpoch,
          'status': 'open',
          'drawn_at': null,
        });
      }
    });
    await load();
    return groupId;
  }

  Future<void> addMembership({
    required EqubGroup group,
    required int memberId,
    required double share,
  }) => addMemberships(
    group: group,
    entries: <MemberShareInput>[
      MemberShareInput(memberId: memberId, share: share),
    ],
  );

  /// Adds one or more members in a single transaction, then rebuilds the cycle
  /// schedule. Only allowed before the first payment or draw.
  Future<void> addMemberships({
    required EqubGroup group,
    required List<MemberShareInput> entries,
  }) async {
    if (entries.isEmpty) return;
    if (!group.isActive) {
      throw const EqubValidationException('This Equb is already complete.');
    }
    if (groupHasActivity(group.id)) {
      throw const EqubValidationException(
        'Members can only be added before the first payment or draw.',
      );
    }
    final List<Membership> existing = membershipsFor(group.id);
    final Set<int> selected = <int>{};
    double addedShares = 0;
    for (final MemberShareInput entry in entries) {
      if (!allowedShares.contains(entry.share)) {
        throw const EqubValidationException('Unsupported share size.');
      }
      if (!selected.add(entry.memberId)) {
        throw const EqubValidationException('A member is selected twice.');
      }
      if (existing.any(
        (Membership membership) => membership.memberId == entry.memberId,
      )) {
        throw const EqubValidationException(
          'That member is already in this Equb.',
        );
      }
      if (memberById(entry.memberId) == null) {
        throw const EqubValidationException(
          'One of the members no longer exists.',
        );
      }
      addedShares += entry.share;
    }
    final double totalShares =
        existing.fold<double>(0, (double sum, Membership m) => sum + m.share) +
        addedShares;
    if (totalShares < 2) {
      throw const EqubValidationException(
        'An Equb needs at least two full shares.',
      );
    }
    final int cycleCount = totalShares.round();
    if ((totalShares - cycleCount).abs() > 0.0001) {
      throw const EqubValidationException(
        'Half-share members must be added in pairs so every cycle has a full pot.',
      );
    }
    if (cycleCount > 500) {
      throw const EqubValidationException('That is too many cycles.');
    }
    final int now = DateTime.now().millisecondsSinceEpoch;
    await db.transaction((Transaction txn) async {
      for (final MemberShareInput entry in entries) {
        await txn.insert('equb_members', <String, Object?>{
          'equb_id': group.id,
          'member_id': entry.memberId,
          'share': entry.share,
          'pair_id': null,
          'won_units': 0,
          'created_at': now,
        });
      }
      await txn.update(
        'equb_groups',
        <String, Object?>{'total_cycles': cycleCount},
        where: 'id = ?',
        whereArgs: <Object?>[group.id],
      );
      await _rebuildCycles(txn, group, cycleCount);
      await _pairHalfShares(txn, group.id);
    });
    await load();
  }

  /// Removes a member before the group has started. Removing a half-share
  /// member also removes their partner so half-share pairs stay valid.
  Future<void> removeMembership({
    required EqubGroup group,
    required Membership membership,
  }) async {
    if (!group.isActive) {
      throw const EqubValidationException('This Equb is already complete.');
    }
    if (groupHasActivity(group.id)) {
      throw const EqubValidationException(
        'Members can only be removed before the first payment or draw. '
        'Replace the member instead.',
      );
    }
    if (membership.hasWon) {
      throw const EqubValidationException(
        'A member who has already won cannot be removed.',
      );
    }
    final Set<int> removed = <int>{membership.id};
    if (membership.isHalf && membership.pairId != null) {
      removed.add(membership.pairId!);
    }
    final List<Membership> remaining = membershipsFor(
      group.id,
    ).where((Membership m) => !removed.contains(m.id)).toList();
    final double totalShares = remaining.fold<double>(
      0,
      (double sum, Membership m) => sum + m.share,
    );
    if (totalShares < 2) {
      throw const EqubValidationException(
        'An Equb needs at least two full shares. Delete the Equb instead.',
      );
    }
    final int cycleCount = totalShares.round();
    if ((totalShares - cycleCount).abs() > 0.0001) {
      throw const EqubValidationException(
        'Half-share members must be removed in pairs so every cycle has a '
        'full pot.',
      );
    }
    final String placeholders = List<String>.filled(
      removed.length,
      '?',
    ).join(',');
    await db.transaction((Transaction txn) async {
      await txn.delete(
        'equb_members',
        where: 'id IN ($placeholders)',
        whereArgs: removed.toList(),
      );
      await txn.update(
        'equb_groups',
        <String, Object?>{'total_cycles': cycleCount},
        where: 'id = ?',
        whereArgs: <Object?>[group.id],
      );
      await _rebuildCycles(txn, group, cycleCount);
      await _pairHalfShares(txn, group.id);
    });
    await load();
  }

  /// Swaps the person in a membership spot. Recorded payments stay attached to
  /// the spot, and a member who has already won cannot be replaced.
  Future<void> replaceMembership({
    required EqubGroup group,
    required Membership membership,
    required int newMemberId,
  }) async {
    if (!group.isActive) {
      throw const EqubValidationException('This Equb is already complete.');
    }
    if (membership.hasWon) {
      throw const EqubValidationException(
        'A member who has already won cannot be replaced.',
      );
    }
    if (newMemberId == membership.memberId) return;
    if (memberById(newMemberId) == null) {
      throw const EqubValidationException('That member no longer exists.');
    }
    if (membershipsFor(
      group.id,
    ).any((Membership other) => other.memberId == newMemberId)) {
      throw const EqubValidationException(
        'That member is already in this Equb.',
      );
    }
    await db.update(
      'equb_members',
      <String, Object?>{'member_id': newMemberId},
      where: 'id = ?',
      whereArgs: <Object?>[membership.id],
    );
    await load();
  }

  Future<void> _rebuildCycles(
    DatabaseExecutor txn,
    EqubGroup group,
    int cycleCount,
  ) async {
    await txn.delete(
      'cycles',
      where: 'equb_id = ?',
      whereArgs: <Object?>[group.id],
    );
    final DateTime start = dateOnly(group.startDate);
    for (int i = 0; i < cycleCount; i++) {
      await txn.insert('cycles', <String, Object?>{
        'equb_id': group.id,
        'cycle_number': i + 1,
        'due_date': group.frequency.addTo(start, i).millisecondsSinceEpoch,
        'status': 'open',
        'drawn_at': null,
      });
    }
  }

  Future<void> renameGroup(EqubGroup group, String name) async {
    final String next = name.trim();
    if (next.isEmpty) {
      throw const EqubValidationException('Enter a group name.');
    }
    await db.update(
      'equb_groups',
      <String, Object?>{'name': next},
      where: 'id = ?',
      whereArgs: <Object?>[group.id],
    );
    await load();
  }

  Future<void> deleteGroup(EqubGroup group) async {
    await db.transaction((Transaction txn) async {
      await txn.delete(
        'payouts',
        where: 'equb_id = ?',
        whereArgs: <Object?>[group.id],
      );
      await txn.delete(
        'contributions',
        where: 'equb_id = ?',
        whereArgs: <Object?>[group.id],
      );
      await txn.delete(
        'cycles',
        where: 'equb_id = ?',
        whereArgs: <Object?>[group.id],
      );
      await txn.delete(
        'equb_members',
        where: 'equb_id = ?',
        whereArgs: <Object?>[group.id],
      );
      await txn.delete(
        'equb_groups',
        where: 'id = ?',
        whereArgs: <Object?>[group.id],
      );
    });
    await load();
  }

  Future<void> _pairHalfShares(DatabaseExecutor txn, int equbId) async {
    final List<Map<String, Object?>> half = await txn.query(
      'equb_members',
      columns: <String>['id'],
      where: 'equb_id = ? AND share = ?',
      whereArgs: <Object?>[equbId, 0.5],
      orderBy: 'id ASC',
    );
    if (half.length.isOdd) {
      throw const EqubValidationException(
        'Half-share members must be added in pairs.',
      );
    }
    await txn.update(
      'equb_members',
      <String, Object?>{'pair_id': null},
      where: 'equb_id = ?',
      whereArgs: <Object?>[equbId],
    );
    for (int i = 0; i < half.length; i += 2) {
      final int a = half[i]['id'] as int;
      final int b = half[i + 1]['id'] as int;
      await txn.update(
        'equb_members',
        <String, Object?>{'pair_id': b},
        where: 'id = ?',
        whereArgs: <Object?>[a],
      );
      await txn.update(
        'equb_members',
        <String, Object?>{'pair_id': a},
        where: 'id = ?',
        whereArgs: <Object?>[b],
      );
    }
  }

  // ---------------------------- Contributions ----------------------------

  Future<ContributionChange> setContributionPaid({
    required EqubGroup group,
    required Membership membership,
    required EqubCycle cycle,
    required bool paid,
  }) async {
    if (cycle.isDrawn) {
      throw const EqubValidationException(
        'This cycle is already drawn. Payments are locked.',
      );
    }
    final Contribution? existing = contributionFor(
      membership.id,
      cycle.cycleNumber,
    );
    final int amount = membership.expectedCents(group.amountCents);
    if (paid && existing == null) {
      await db.insert('contributions', <String, Object?>{
        'equb_id': group.id,
        'equb_member_id': membership.id,
        'cycle_number': cycle.cycleNumber,
        'amount_cents': amount,
        'paid_at': DateTime.now().millisecondsSinceEpoch,
        'status': 'paid',
        'note': null,
      });
    } else if (paid && existing != null && existing.amountCents < amount) {
      await db.update(
        'contributions',
        <String, Object?>{
          'amount_cents': amount,
          'paid_at': DateTime.now().millisecondsSinceEpoch,
          'status': 'paid',
        },
        where: 'id = ?',
        whereArgs: <Object?>[existing.id],
      );
    } else if (!paid && existing != null) {
      await db.delete(
        'contributions',
        where: 'id = ?',
        whereArgs: <Object?>[existing.id],
      );
    }
    await load();
    return ContributionChange(
      group: group,
      membership: membership,
      cycle: cycle,
      paid: paid,
      amountCents: amount,
    );
  }

  // -------------------------------- Draw ---------------------------------

  List<DrawCandidate> eligibleCandidates(EqubGroup group) {
    final List<Membership> list = membershipsFor(group.id);
    final List<DrawCandidate> candidates = <DrawCandidate>[];
    for (final Membership membership in list) {
      if (membership.isHalf) continue;
      final int tickets = membership.remainingUnits ~/ 2;
      for (int i = 0; i < tickets; i++) {
        candidates.add(DrawCandidate(membership: membership, partner: null));
      }
    }
    final List<Membership> half =
        list.where((Membership m) => m.isHalf).toList()
          ..sort((Membership a, Membership b) => a.id.compareTo(b.id));
    final Set<int> seen = <int>{};
    for (final Membership membership in half) {
      if (seen.contains(membership.id)) continue;
      Membership? partner;
      if (membership.pairId != null) {
        for (final Membership candidate in half) {
          if (candidate.id == membership.pairId) {
            partner = candidate;
            break;
          }
        }
      }
      partner ??= _firstUnpaired(half, membership, seen);
      if (partner == null) continue;
      seen.add(membership.id);
      seen.add(partner.id);
      if (membership.remainingUnits >= 1 && partner.remainingUnits >= 1) {
        candidates.add(DrawCandidate(membership: membership, partner: partner));
      }
    }
    return candidates;
  }

  Membership? _firstUnpaired(
    List<Membership> half,
    Membership current,
    Set<int> seen,
  ) {
    for (final Membership candidate in half) {
      if (candidate.id != current.id && !seen.contains(candidate.id)) {
        return candidate;
      }
    }
    return null;
  }

  Future<DrawOutcome> drawWinner({
    required EqubGroup group,
    int? manualMembershipId,
    String? note,
  }) async {
    final EqubCycle? cycle = currentCycleFor(group);
    if (cycle == null) {
      throw const EqubValidationException('All cycles are already complete.');
    }
    final List<Membership> unpaid = unpaidForCycle(group, cycle.cycleNumber);
    if (unpaid.isNotEmpty) {
      throw EqubValidationException(
        'All members must pay before the draw. '
        '${unpaid.length} ${unpaid.length == 1 ? 'member is' : 'members are'} '
        'still unpaid.',
      );
    }
    final List<DrawCandidate> candidates = eligibleCandidates(group);
    if (candidates.isEmpty) {
      throw const EqubValidationException(
        'No eligible members are left for this cycle.',
      );
    }
    late DrawCandidate chosen;
    if (manualMembershipId != null) {
      final List<DrawCandidate> matches = candidates
          .where(
            (DrawCandidate candidate) => candidate.winners.any(
              (Membership membership) => membership.id == manualMembershipId,
            ),
          )
          .toList();
      if (matches.isEmpty) {
        throw const EqubValidationException(
          'That member is not eligible for this cycle.',
        );
      }
      chosen = matches.first;
    } else {
      chosen = candidates[Random.secure().nextInt(candidates.length)];
    }

    final int pot = potCents(group);
    if (pot <= 0) {
      throw const EqubValidationException('This Equb has no expected pot.');
    }
    final bool manual = manualMembershipId != null;
    final String method = manual ? 'manual' : 'random';
    final int now = DateTime.now().millisecondsSinceEpoch;
    final List<Payout> created = <Payout>[];

    await db.transaction((Transaction txn) async {
      if (chosen.isHalf) {
        final int first = pot ~/ 2;
        final int second = pot - first;
        for (int i = 0; i < chosen.winners.length; i++) {
          final Membership membership = chosen.winners[i];
          final int amount = i == 0 ? first : second;
          final bool settled = _settings.autoMarkPayout;
          final int id = await txn.insert('payouts', <String, Object?>{
            'equb_id': group.id,
            'equb_member_id': membership.id,
            'cycle_number': cycle.cycleNumber,
            'amount_cents': amount,
            'paid_at': now,
            'method': method,
            'note': note,
            'paid': settled ? 1 : 0,
          });
          created.add(
            Payout(
              id: id,
              equbId: group.id,
              membershipId: membership.id,
              cycleNumber: cycle.cycleNumber,
              amountCents: amount,
              paidAt: DateTime.fromMillisecondsSinceEpoch(now),
              method: method,
              note: note,
              paid: settled,
            ),
          );
          await txn.rawUpdate(
            'UPDATE equb_members SET won_units = won_units + 1 WHERE id = ?',
            <Object?>[membership.id],
          );
        }
      } else {
        final bool settled = _settings.autoMarkPayout;
        final int id = await txn.insert('payouts', <String, Object?>{
          'equb_id': group.id,
          'equb_member_id': chosen.membership.id,
          'cycle_number': cycle.cycleNumber,
          'amount_cents': pot,
          'paid_at': now,
          'method': method,
          'note': note,
          'paid': settled ? 1 : 0,
        });
        created.add(
          Payout(
            id: id,
            equbId: group.id,
            membershipId: chosen.membership.id,
            cycleNumber: cycle.cycleNumber,
            amountCents: pot,
            paidAt: DateTime.fromMillisecondsSinceEpoch(now),
            method: method,
            note: note,
            paid: settled,
          ),
        );
        await txn.rawUpdate(
          'UPDATE equb_members SET won_units = won_units + 2 WHERE id = ?',
          <Object?>[chosen.membership.id],
        );
      }
      await txn.update(
        'cycles',
        <String, Object?>{'status': 'drawn', 'drawn_at': now},
        where: 'id = ?',
        whereArgs: <Object?>[cycle.id],
      );
      final List<Map<String, Object?>> open = await txn.query(
        'cycles',
        columns: <String>['id'],
        where: 'equb_id = ? AND status = ?',
        whereArgs: <Object?>[group.id, 'open'],
        limit: 1,
      );
      if (open.isEmpty) {
        await txn.update(
          'equb_groups',
          <String, Object?>{'status': 'completed'},
          where: 'id = ?',
          whereArgs: <Object?>[group.id],
        );
      }
    });
    await load();
    return DrawOutcome(
      cycleNumber: cycle.cycleNumber,
      payouts: created,
      winners: chosen.winners,
      isManual: manual,
    );
  }

  /// Marks every payout for [cycleNumber] as handed over (or still pending).
  Future<void> setCyclePayoutPaid({
    required EqubGroup group,
    required int cycleNumber,
    required bool paid,
  }) async {
    await db.update(
      'payouts',
      <String, Object?>{'paid': paid ? 1 : 0},
      where: 'equb_id = ? AND cycle_number = ?',
      whereArgs: <Object?>[group.id, cycleNumber],
    );
    await load();
  }

  // ------------------------------ Templates ------------------------------

  Future<void> saveTemplate(SmsTemplate template) async {
    if (template.id == 0) {
      await db.insert('sms_templates', template.toMap(includeId: false));
    } else {
      await db.update(
        'sms_templates',
        template.toMap(includeId: false),
        where: 'id = ?',
        whereArgs: <Object?>[template.id],
      );
    }
    await load();
  }

  Future<void> deleteTemplate(SmsTemplate template) async {
    await db.delete(
      'sms_templates',
      where: 'id = ?',
      whereArgs: <Object?>[template.id],
    );
    await load();
  }

  // -------------------------------- SMS log ------------------------------

  Future<int> logSms({
    int? memberId,
    int? equbId,
    String? equbName,
    required String phone,
    required String body,
    required String kind,
    required String status,
    String? error,
  }) async {
    final int id = await db.insert('sms_log', <String, Object?>{
      'member_id': memberId,
      'equb_id': equbId,
      'equb_name': equbName,
      'phone': phone,
      'body': body,
      'kind': kind,
      'status': status,
      'error': error,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await _reloadSmsLogs();
    return id;
  }

  Future<void> updateSmsLog({
    required int id,
    required String status,
    String? error,
  }) async {
    await db.update(
      'sms_log',
      <String, Object?>{'status': status, 'error': error},
      where: 'id = ?',
      whereArgs: <Object?>[id],
    );
    await _reloadSmsLogs();
  }

  Future<void> _reloadSmsLogs() async {
    smsLogs = (await db.query(
      'sms_log',
      orderBy: 'created_at DESC, id DESC',
    )).map(SmsLog.fromMap).toList();
    notifyListeners();
  }

  // ------------------------------- Settings ------------------------------

  Future<void> updateSettings(AppSettings next) async {
    _settings = next;
    configureDateFormatting(
      calendar: next.calendar,
      language: next.appLanguage,
    );
    // Show the new language/theme/calendar right away; disk persistence
    // happens after the frame so the tap never feels blocked.
    notifyListeners();
    _pendingSettings = next;
    _settingsWriter ??= _drainSettingsWrites();
  }

  AppSettings? _pendingSettings;
  Future<void>? _settingsWriter;

  /// Serialises settings writes while collapsing bursts (sliders, toggles)
  /// down to the latest value instead of writing every intermediate step.
  Future<void> _drainSettingsWrites() async {
    while (_pendingSettings != null) {
      final AppSettings next = _pendingSettings!;
      _pendingSettings = null;
      try {
        await SettingsService.save(next);
      } catch (error, stack) {
        debugPrint('Could not save settings: $error\n$stack');
      }
    }
    _settingsWriter = null;
  }

  // ------------------------------- Backup --------------------------------

  Future<String> exportBackupJson() => BackupService.buildJson(db);

  Future<void> restoreBackup(String rawJson) async {
    await BackupService.restore(db, rawJson);
    await load();
  }

  Future<void> eraseLedger() async {
    await db.transaction((Transaction txn) async {
      for (final String table in <String>[
        'sms_log',
        'payouts',
        'contributions',
        'cycles',
        'equb_members',
        'equb_groups',
        'members',
      ]) {
        await txn.delete(table);
      }
    });
    await load();
  }

  /// CSV statement for one Equb, including payments and payouts.
  String buildGroupCsv(EqubGroup group) {
    final List<Membership> groupMembers = membershipsFor(group.id);
    final List<EqubCycle> groupCycles = cyclesFor(group.id);
    final int groupCollected = contributions
        .where((Contribution c) => c.equbId == group.id)
        .fold<int>(0, (int sum, Contribution c) => sum + c.amountCents);
    final int groupPaidOut = payouts
        .where((Payout p) => p.equbId == group.id && p.paid)
        .fold<int>(0, (int sum, Payout p) => sum + p.amountCents);
    final StringBuffer buffer = StringBuffer();
    void row(List<Object?> cells) {
      buffer.writeln(cells.map(_csvCell).join(','));
    }

    row(<Object?>['Equb', group.name]);
    row(<Object?>[
      'Contribution per full share',
      formatAmount(group.amountCents),
    ]);
    row(<Object?>['Frequency', group.frequency.label]);
    row(<Object?>['Start date', formatDate(group.startDate)]);
    row(<Object?>['Cycles', group.totalCycles]);
    row(<Object?>['Status', group.status]);
    row(<Object?>['Pot per cycle', formatAmount(potCents(group))]);
    row(<Object?>['Total collected', formatAmount(groupCollected)]);
    row(<Object?>['Paid out', formatAmount(groupPaidOut)]);
    row(<Object?>['In hand', formatAmount(groupCollected - groupPaidOut)]);
    buffer.writeln();

    row(<Object?>[
      'Member',
      'Phone',
      'Share',
      for (final EqubCycle cycle in groupCycles)
        'Cycle ${cycle.cycleNumber} (${formatDate(cycle.dueDate)})',
      'Total paid',
    ]);
    for (final Membership membership in groupMembers) {
      int total = 0;
      final List<Object?> cells = <Object?>[
        membership.memberName,
        membership.memberPhone,
        membership.shareLabel,
      ];
      for (final EqubCycle cycle in groupCycles) {
        final Contribution? contribution = contributionFor(
          membership.id,
          cycle.cycleNumber,
        );
        if (contribution == null) {
          cells.add('Unpaid');
        } else {
          total += contribution.amountCents;
          cells.add(formatAmount(contribution.amountCents));
        }
      }
      cells.add(formatAmount(total));
      row(cells);
    }
    buffer.writeln();

    row(<Object?>[
      'Cycle',
      'Draw date',
      'Winner',
      'Amount',
      'Method',
      'Payout status',
    ]);
    for (final EqubCycle cycle in groupCycles) {
      if (!cycle.isDrawn) continue;
      final List<Payout> cyclePayouts = payoutsForCycle(
        group.id,
        cycle.cycleNumber,
      );
      for (final Payout payout in cyclePayouts) {
        final Membership? membership = membershipById(payout.membershipId);
        row(<Object?>[
          cycle.cycleNumber,
          formatDate(payout.paidAt),
          membership?.memberName ?? 'Unknown',
          formatAmount(payout.amountCents),
          payout.method,
          payout.paid ? 'Paid' : 'Pending',
        ]);
      }
    }
    return buffer.toString();
  }

  static String _csvCell(Object? value) {
    String text = value?.toString() ?? '';
    if (text.startsWith(RegExp(r'[=+\-@]'))) text = "'$text";
    if (text.contains(RegExp(r'[",\n\r]'))) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }
}

enum EqubMembershipStatus { paid, partial, pending, late, complete }
