/// One Equb: collection sheet, membership shares, draw and ledger history.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/phone.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../services/sms_templates.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/button_label.dart';
import '../widgets/draw_dialog.dart';
import '../widgets/finance_widgets.dart';
import '../widgets/sms_flow.dart';

class EqubDetailScreen extends StatefulWidget {
  const EqubDetailScreen({super.key, required this.groupId});

  final int groupId;

  @override
  State<EqubDetailScreen> createState() => _EqubDetailScreenState();
}

class _EqubDetailScreenState extends State<EqubDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  int? _selectedCycle;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  EqubGroup? _findGroup(AppState state) {
    for (final EqubGroup group in state.groups) {
      if (group.id == widget.groupId) return group;
    }
    return null;
  }

  EqubCycle? _selectedCycleFor(AppState state, EqubGroup group) {
    final List<EqubCycle> cycles = state.cyclesFor(group.id);
    if (cycles.isEmpty) return null;
    final int number =
        _selectedCycle ??
        state.currentCycleFor(group)?.cycleNumber ??
        cycles.last.cycleNumber;
    for (final EqubCycle cycle in cycles) {
      if (cycle.cycleNumber == number) return cycle;
    }
    return cycles.first;
  }

  Future<void> _drawWinner(AppState state, EqubGroup group) async {
    final DrawOutcome? outcome = await showDrawWinnerDialog(context, group);
    if (outcome == null || !mounted) return;
    setState(() => _selectedCycle = outcome.cycleNumber);
    final String names = outcome.winners
        .map((Membership membership) => membership.memberName)
        .join(' + ');
    final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
    showAppSnackOn(
      messenger,
      LocalizedText(
        'Cycle ${outcome.cycleNumber}: $names won ${formatMoney(outcome.totalCents)}.',
      ),
      action: SnackBarAction(
        label: context.tr('Send notice'),
        onPressed: () => sendWinnerNotices(
          context,
          group: group,
          cycleNumber: outcome.cycleNumber,
          outcome: outcome,
        ),
      ),
      duration: const Duration(seconds: 5),
    );
  }

  Future<void> _togglePayment({
    required AppState state,
    required EqubGroup group,
    required Membership membership,
    required EqubCycle cycle,
    required bool currentlyPaid,
  }) async {
    try {
      final ContributionChange change = await state.setContributionPaid(
        group: group,
        membership: membership,
        cycle: cycle,
        paid: !currentlyPaid,
      );
      if (!mounted) return;
      if (change.paid) {
        await showReceiptPrompt(context, change);
      }
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, LocalizedText('$error'));
    }
  }

  Future<void> _markAllPaid({
    required AppState state,
    required EqubGroup group,
    required EqubCycle cycle,
  }) async {
    final List<Membership> unpaid = state.unpaidForCycle(
      group,
      cycle.cycleNumber,
    );
    if (unpaid.isEmpty) return;
    for (final Membership membership in unpaid) {
      await state.setContributionPaid(
        group: group,
        membership: membership,
        cycle: cycle,
        paid: true,
      );
    }
    if (!mounted) return;
    showAppSnack(
      context,
      LocalizedText(
        '${unpaid.length} ${unpaid.length == 1 ? 'payment' : 'payments'} '
        'recorded for cycle ${cycle.cycleNumber}.',
      ),
    );
  }

  Future<void> _remindUnpaid({
    required AppState state,
    required EqubGroup group,
    required EqubCycle cycle,
  }) async {
    final List<Membership> unpaid = state.unpaidForCycle(
      group,
      cycle.cycleNumber,
    );
    if (unpaid.isEmpty) {
      showAppSnack(context, LocalizedText('Everyone has paid this cycle.'));
      return;
    }
    final List<SmsDraft> drafts = <SmsDraft>[];
    for (final Membership membership in unpaid) {
      final SmsDraft? draft = buildDraft(
        group: group,
        cycle: cycle,
        membership: membership,
        amountCents: membership.expectedCents(group.amountCents),
        kind: 'reminder',
        templates: state.templates,
      );
      if (draft != null) drafts.add(draft);
    }
    if (drafts.isEmpty) {
      showAppSnack(
        context,
        LocalizedText('No reminder template is available.'),
      );
      return;
    }
    if (!mounted) return;
    await showSmsFlow(
      context,
      drafts,
      heading: 'Remind ${drafts.length} unpaid',
    );
  }

  Future<void> _rename(AppState state, EqubGroup group) async {
    final TextEditingController controller = TextEditingController(
      text: group.name,
    );
    final String? name = await showDialog<String>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const LocalizedText('Rename Equb'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: context.tr('Equb name')),
          onSubmitted: (String value) => Navigator.pop(context, value),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const LocalizedText('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || !mounted) return;
    try {
      await state.renameGroup(group, name);
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, LocalizedText('$error'));
    }
  }

  Future<void> _exportCsv(AppState state, EqubGroup group) async {
    if (!state.native.isAndroid) {
      showAppSnack(
        context,
        LocalizedText('CSV export uses the Android file picker.'),
      );
      return;
    }
    final String safeName = group.name
        .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    try {
      final String? uri = await state.native.exportTextFile(
        fileName:
            'equb-${safeName.isEmpty ? 'statement' : safeName}-'
            '${DateTime.now().millisecondsSinceEpoch}.csv',
        mimeType: 'text/csv',
        content: state.buildGroupCsv(group),
      );
      if (!mounted || uri == null) return;
      showAppSnack(context, LocalizedText('Statement saved.'));
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, LocalizedText('$error'));
    }
  }

  Future<void> _delete(AppState state, EqubGroup group) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: LocalizedText('Delete ${group.name}?'),
        content: const LocalizedText(
          'Every member link, payment, payout and cycle in this Equb will be '
          'removed. Members stay in your directory. This cannot be undone.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.clay),
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText('Delete Equb'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await state.deleteGroup(group);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _addMember(AppState state, EqubGroup group) async {
    final bool? added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) =>
          _AddMemberSheet(state: state, group: group),
    );
    if (added == true && mounted) {
      showAppSnack(context, LocalizedText('Members added to this Equb.'));
    }
  }

  Future<void> _removeMember(
    AppState state,
    EqubGroup group,
    Membership membership,
  ) async {
    final String extra = membership.isHalf
        ? ' Their paired half-share member is removed too so the roster stays '
              'balanced.'
        : '';
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: LocalizedText('Remove ${membership.memberName}?'),
        content: LocalizedText(
          'This member has not started paying, so their spot can be removed '
          'and the cycle count recalculated.$extra',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.clay),
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await state.removeMembership(group: group, membership: membership);
      if (!mounted) return;
      showAppSnack(context, LocalizedText('Member removed from this Equb.'));
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, LocalizedText('$error'));
    }
  }

  Future<void> _replaceMember(
    AppState state,
    EqubGroup group,
    Membership membership,
  ) async {
    final int? newMemberId = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _ReplaceMemberSheet(
        state: state,
        group: group,
        membership: membership,
      ),
    );
    if (newMemberId == null || !mounted) return;
    try {
      await state.replaceMembership(
        group: group,
        membership: membership,
        newMemberId: newMemberId,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        LocalizedText('Member replaced. Recorded payments stay in place.'),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, LocalizedText('$error'));
    }
  }

  Future<void> _confirmPayoutPaid(
    AppState state,
    EqubGroup group,
    EqubCycle cycle,
  ) async {
    final List<Payout> payouts = state.payoutsForCycle(
      group.id,
      cycle.cycleNumber,
    );
    if (payouts.isEmpty) return;
    final String names = payouts
        .map(
          (Payout payout) =>
              state.membershipById(payout.membershipId)?.memberName ?? 'Member',
        )
        .join(' + ');
    final int total = payouts.fold<int>(
      0,
      (int sum, Payout payout) => sum + payout.amountCents,
    );
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const LocalizedText('Mark payout as paid?'),
        content: LocalizedText(
          'Confirm that ${formatMoney(total)} was handed over to $names. '
          'This settles the payout for cycle ${cycle.cycleNumber}.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText('Mark paid'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    try {
      await state.setCyclePayoutPaid(
        group: group,
        cycleNumber: cycle.cycleNumber,
        paid: true,
      );
      if (!mounted) return;
      showAppSnack(
        context,
        const LocalizedText('Payout marked as paid to the winner.'),
      );
    } catch (error) {
      if (!mounted) return;
      showAppSnack(context, LocalizedText('$error'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final EqubGroup? group = _findGroup(state);
    if (group == null) {
      return Scaffold(
        appBar: AppBar(title: const LocalizedText('Equb')),
        body: const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Equb not found',
          message: 'It may have been deleted.',
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: LocalizedText(group.name),
        actions: <Widget>[
          IconButton(
            tooltip: context.tr('Export statement'),
            onPressed: () => _exportCsv(state, group),
            icon: const Icon(Icons.ios_share_rounded),
          ),
          PopupMenuButton<String>(
            onSelected: (String value) {
              switch (value) {
                case 'rename':
                  _rename(state, group);
                case 'delete':
                  _delete(state, group);
              }
            },
            itemBuilder: (BuildContext context) =>
                const <PopupMenuEntry<String>>[
                  PopupMenuItem<String>(
                    value: 'rename',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.edit_outlined),
                      title: LocalizedText('Rename'),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'delete',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.delete_outline_rounded),
                      title: LocalizedText('Delete Equb'),
                    ),
                  ),
                ],
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          tabs: const <Widget>[
            Tab(child: LocalizedText('Cycle')),
            Tab(child: LocalizedText('Members')),
            Tab(child: LocalizedText('Ledger')),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: <Widget>[
          _buildCycleTab(state, group),
          _buildMembersTab(state, group),
          _buildLedgerTab(state, group),
        ],
      ),
    );
  }

  // ------------------------------- Cycle tab ------------------------------

  Widget _buildCycleTab(AppState state, EqubGroup group) {
    final List<EqubCycle> cycles = state.cyclesFor(group.id);
    if (cycles.isEmpty) {
      return const EmptyState(
        icon: Icons.event_busy_outlined,
        title: 'No cycles',
        message: 'This Equb has no schedule yet.',
      );
    }
    final EqubCycle cycle = _selectedCycleFor(state, group)!;
    final List<Membership> members = state.membershipsFor(group.id);
    final int pot = state.potCents(group);
    final int collected = state.collectedForCycle(group, cycle.cycleNumber);
    final List<Membership> unpaid = state.unpaidForCycle(
      group,
      cycle.cycleNumber,
    );
    final double ratio = pot == 0 ? 0 : (collected / pot).clamp(0.0, 1.0);
    final bool overdue =
        !cycle.isDrawn && unpaid.isNotEmpty && isPast(cycle.dueDate);
    final bool locked = cycle.isDrawn;
    final bool canDraw =
        !locked && unpaid.isEmpty && state.eligibleCandidates(group).isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              for (final EqubCycle item in cycles)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: item.cycleNumber == cycle.cycleNumber,
                    onSelected: (_) =>
                        setState(() => _selectedCycle = item.cycleNumber),
                    avatar: item.isDrawn
                        ? const Icon(Icons.check_rounded, size: 15)
                        : null,
                    label: LocalizedText('Cycle ${item.cycleNumber}'),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          LocalizedText(
                            'Due ${formatDate(cycle.dueDate)}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          LocalizedText(
                            '${formatMoney(collected)} of ${formatMoney(pot)} collected',
                            style: TextStyle(
                              fontSize: 12,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    StatusPill(
                      label: cycle.isDrawn
                          ? 'Drawn'
                          : overdue
                          ? 'Overdue'
                          : 'Open',
                      tone: cycle.isDrawn
                          ? PillTone.gold
                          : overdue
                          ? PillTone.late
                          : PillTone.pending,
                      icon: cycle.isDrawn ? Icons.emoji_events_outlined : null,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                ProgressLine(
                  value: ratio,
                  color: ratio >= 1 ? AppTheme.forest : AppTheme.gold,
                ),
                const SizedBox(height: 8),
                LocalizedText(
                  '${members.length - unpaid.length} of ${members.length} '
                  '${members.length == 1 ? 'member has' : 'members have'} paid',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                if (!locked) ...<Widget>[
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: unpaid.isEmpty
                              ? null
                              : () => _remindUnpaid(
                                  state: state,
                                  group: group,
                                  cycle: cycle,
                                ),
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 17,
                          ),
                          label: const ButtonLabel('Remind'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: unpaid.isEmpty
                              ? null
                              : () => _markAllPaid(
                                  state: state,
                                  group: group,
                                  cycle: cycle,
                                ),
                          icon: const Icon(Icons.done_all_rounded, size: 17),
                          label: const ButtonLabel('Mark all paid'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: canDraw ? () => _drawWinner(state, group) : null,
                    icon: const Icon(Icons.shuffle_rounded, size: 18),
                    label: const ButtonLabel('Draw winner'),
                  ),
                  if (unpaid.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    LocalizedText(
                      'The draw unlocks when every member has fully paid this '
                      'cycle.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
                if (cycle.isDrawn) ...<Widget>[
                  const SizedBox(height: 12),
                  _CycleWinner(
                    state: state,
                    group: group,
                    cycle: cycle,
                    onMarkPaid: () => _confirmPayoutPaid(state, group, cycle),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        SectionHeader(
          title: 'Contributions',
          trailing: StatusPill(
            label: '${members.length - unpaid.length}/${members.length}',
            tone: unpaid.isEmpty ? PillTone.paid : PillTone.neutral,
          ),
        ),
        if (members.isEmpty)
          const EmptyState(
            icon: Icons.people_outline_rounded,
            title: 'No members',
            message: 'Add members to start collecting.',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < members.length; i++) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  _PaymentTile(
                    state: state,
                    group: group,
                    membership: members[i],
                    cycle: cycle,
                    locked: locked,
                    onToggle: () => _togglePayment(
                      state: state,
                      group: group,
                      membership: members[i],
                      cycle: cycle,
                      currentlyPaid:
                          state.contributionFor(
                            members[i].id,
                            cycle.cycleNumber,
                          ) !=
                          null,
                    ),
                    onRemind: () => sendReminderForMembership(
                      context,
                      group: group,
                      cycle: cycle,
                      membership: members[i],
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  // ------------------------------ Members tab -----------------------------

  Widget _buildMembersTab(AppState state, EqubGroup group) {
    final List<Membership> members = state.membershipsFor(group.id);
    final bool hasActivity = state.groupHasActivity(group.id);
    final List<Member> available = state.members
        .where(
          (Member member) =>
              !members.any((Membership m) => m.memberId == member.id),
        )
        .toList();
    final double totalShares = members.fold<double>(
      0,
      (double sum, Membership membership) => sum + membership.share,
    );
    final bool canEditRoster = group.isActive && !hasActivity;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: LocalizedText(
                '${members.length} ${members.length == 1 ? 'member' : 'members'}'
                ' · ${_trimShares(totalShares)} shares',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            if (canEditRoster && available.isNotEmpty)
              TextButton.icon(
                onPressed: () => _addMember(state, group),
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const LocalizedText('Add'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        if (group.isActive && hasActivity)
          const InfoBanner(
            icon: Icons.lock_clock_outlined,
            title: 'Roster locked',
            message:
                'Payments have started, so members can no longer be added or '
                'removed. Until a member wins you can still replace them.',
            tone: PillTone.gold,
          ),
        const SizedBox(height: 10),
        if (members.isEmpty)
          EmptyState(
            icon: Icons.people_outline_rounded,
            title: 'No members yet',
            message: 'Add people and give each one a share.',
            action: FilledButton(
              onPressed: () => _addMember(state, group),
              child: const LocalizedText('Add member'),
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < members.length; i++) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  _MembershipTile(
                    state: state,
                    group: group,
                    membership: members[i],
                    onRemove: canEditRoster && !members[i].hasWon
                        ? () => _removeMember(state, group, members[i])
                        : null,
                    onReplace: group.isActive && !members[i].hasWon
                        ? () => _replaceMember(state, group, members[i])
                        : null,
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: 14),
        LocalizedText(
          'A double share uses two payout turns. Half-share pairs use one turn '
          'together and split the pot.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  // ------------------------------- Ledger tab -----------------------------

  Widget _buildLedgerTab(AppState state, EqubGroup group) {
    final List<EqubCycle> cycles = state.cyclesFor(group.id);
    final int collected = state.contributions
        .where((Contribution c) => c.equbId == group.id)
        .fold<int>(0, (int sum, Contribution c) => sum + c.amountCents);
    final int paidOut = state.payouts
        .where((Payout p) => p.equbId == group.id && p.paid)
        .fold<int>(0, (int sum, Payout p) => sum + p.amountCents);
    final int pending = state.payouts
        .where((Payout p) => p.equbId == group.id && !p.paid)
        .fold<int>(0, (int sum, Payout p) => sum + p.amountCents);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const LocalizedText(
                  'LEDGER TOTALS',
                  style: TextStyle(
                    fontSize: 10,
                    letterSpacing: 1,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.muted,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _LedgerStat(
                        label: 'Collected',
                        value: formatMoney(collected),
                        color: AppTheme.forest,
                      ),
                    ),
                    Expanded(
                      child: _LedgerStat(
                        label: 'Paid out',
                        value: formatMoney(paidOut),
                        color: AppTheme.gold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _LedgerStat(
                        label: 'Pending payouts',
                        value: formatMoney(pending),
                        color: pending > 0 ? AppTheme.clay : AppTheme.ink,
                      ),
                    ),
                    Expanded(
                      child: _LedgerStat(
                        label: 'In hand',
                        value: formatMoney(collected - paidOut),
                        color: collected - paidOut < 0
                            ? AppTheme.clay
                            : AppTheme.ink,
                      ),
                    ),
                  ],
                ),
                if (pending > 0) ...<Widget>[
                  const SizedBox(height: 10),
                  const LocalizedText(
                    'Pending payouts are won but not yet handed over. They are '
                    'counted once you mark them paid.',
                    style: TextStyle(fontSize: 11.5, height: 1.4),
                  ),
                ],
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () => _exportCsv(state, group),
                  icon: const Icon(Icons.table_view_outlined, size: 18),
                  label: const LocalizedText('Export statement (CSV)'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        const SectionHeader(title: 'Cycle history'),
        if (cycles.isEmpty)
          const EmptyState(
            icon: Icons.history_rounded,
            title: 'No history',
            message: 'Cycles appear here after the Equb starts.',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < cycles.length; i++) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  _CycleTile(
                    state: state,
                    group: group,
                    cycle: cycles[i],
                    onTap: () {
                      setState(() => _selectedCycle = cycles[i].cycleNumber);
                      _tabs.animateTo(0);
                    },
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }

  static String _trimShares(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';
}

// ------------------------------- Cycle bits -------------------------------

class _PaymentTile extends StatelessWidget {
  const _PaymentTile({
    required this.state,
    required this.group,
    required this.membership,
    required this.cycle,
    required this.locked,
    required this.onToggle,
    required this.onRemind,
  });

  final AppState state;
  final EqubGroup group;
  final Membership membership;
  final EqubCycle cycle;
  final bool locked;
  final VoidCallback onToggle;
  final VoidCallback onRemind;

  @override
  Widget build(BuildContext context) {
    final Contribution? contribution = state.contributionFor(
      membership.id,
      cycle.cycleNumber,
    );
    final bool paid = contribution != null;
    final EqubMembershipStatus status = state.statusFor(
      group: group,
      membership: membership,
      cycle: cycle,
    );
    final (String label, PillTone tone) = switch (status) {
      EqubMembershipStatus.paid => ('Paid', PillTone.paid),
      EqubMembershipStatus.partial => ('Partial', PillTone.gold),
      EqubMembershipStatus.late => ('Late', PillTone.late),
      EqubMembershipStatus.complete => ('Paid', PillTone.paid),
      EqubMembershipStatus.pending => ('Pending', PillTone.pending),
    };
    final String? pairName = membership.pairId == null
        ? null
        : state.membershipById(membership.pairId!)?.memberName;

    return InkWell(
      onTap: locked ? null : onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
        child: Row(
          children: <Widget>[
            MemberAvatar(
              initials: membership.initials,
              seed: membership.memberName,
              size: 40,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  LocalizedText(
                    membership.memberName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  LocalizedText(
                    pairName == null
                        ? '${membership.shareLabel} · ${formatMoney(membership.expectedCents(group.amountCents))}'
                        : 'Half share with $pairName',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: <Widget>[
                StatusPill(label: label, tone: tone),
                if (!paid && !locked)
                  InkWell(
                    onTap: onRemind,
                    borderRadius: BorderRadius.circular(8),
                    child: const Padding(
                      padding: EdgeInsets.only(top: 4, left: 4),
                      child: LocalizedText(
                        'Remind',
                        style: TextStyle(
                          color: AppTheme.gold,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: context.tr(
                locked
                    ? 'Cycle already drawn'
                    : paid
                    ? 'Mark unpaid'
                    : 'Mark paid',
              ),
              onPressed: locked ? null : onToggle,
              icon: Icon(
                locked
                    ? Icons.lock_outline_rounded
                    : paid
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: locked
                    ? Theme.of(context).colorScheme.outline
                    : paid
                    ? AppTheme.forest
                    : Theme.of(context).colorScheme.outline,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CycleWinner extends StatelessWidget {
  const _CycleWinner({
    required this.state,
    required this.group,
    required this.cycle,
    required this.onMarkPaid,
  });

  final AppState state;
  final EqubGroup group;
  final EqubCycle cycle;
  final VoidCallback onMarkPaid;

  @override
  Widget build(BuildContext context) {
    final List<Payout> payouts = state.payoutsForCycle(
      group.id,
      cycle.cycleNumber,
    );
    if (payouts.isEmpty) return const SizedBox.shrink();
    final String names = payouts
        .map(
          (Payout payout) =>
              state.membershipById(payout.membershipId)?.memberName ?? 'Member',
        )
        .join(' + ');
    final int total = payouts.fold<int>(
      0,
      (int sum, Payout payout) => sum + payout.amountCents,
    );
    final bool manual = payouts.first.isManual;
    final bool settled = payouts.every((Payout payout) => payout.paid);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.goldSoft.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(Icons.emoji_events_rounded, color: AppTheme.gold),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    LocalizedText(
                      names,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    LocalizedText(
                      '${formatMoney(total)} payout · '
                      '${manual ? 'manual' : 'random'}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              if (cycle.drawnAt != null)
                LocalizedText(
                  formatShortDate(cycle.drawnAt!),
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              StatusPill(
                label: settled ? 'Payout paid' : 'Payout pending',
                tone: settled ? PillTone.paid : PillTone.gold,
                icon: settled
                    ? Icons.check_circle_outline_rounded
                    : Icons.schedule_rounded,
              ),
              if (!settled)
                FilledButton.icon(
                  onPressed: onMarkPaid,
                  icon: const Icon(Icons.price_check_rounded, size: 16),
                  label: const ButtonLabel('Mark paid'),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => sendWinnerNotices(
                context,
                group: group,
                cycleNumber: cycle.cycleNumber,
              ),
              icon: const Icon(Icons.campaign_outlined, size: 16),
              label: const LocalizedText('Send notice'),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------ Membership bits ---------------------------

class _MembershipTile extends StatelessWidget {
  const _MembershipTile({
    required this.state,
    required this.group,
    required this.membership,
    this.onRemove,
    this.onReplace,
  });

  final AppState state;
  final EqubGroup group;
  final Membership membership;
  final VoidCallback? onRemove;
  final VoidCallback? onReplace;

  @override
  Widget build(BuildContext context) {
    final int paid = state.contributions
        .where((Contribution c) => c.membershipId == membership.id)
        .length;
    final String? pairName = membership.pairId == null
        ? null
        : state.membershipById(membership.pairId!)?.memberName;
    final String turn = membership.shareUnits == 1
        ? 'Half payout turn'
        : membership.shareUnits == 4
        ? '2 payout turns'
        : '1 payout turn';
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      leading: MemberAvatar(
        initials: membership.initials,
        seed: membership.memberName,
        size: 42,
      ),
      title: Row(
        children: <Widget>[
          Expanded(
            child: LocalizedText(
              membership.memberName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (membership.hasWon)
            const StatusPill(
              label: 'Won',
              tone: PillTone.paid,
              icon: Icons.emoji_events_outlined,
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const SizedBox(height: 2),
          LocalizedText(
            '$paid ${paid == 1 ? 'cycle' : 'cycles'} paid · $turn',
            style: const TextStyle(fontSize: 11.5),
          ),
          if (pairName != null)
            LocalizedText(
              'Paired with $pairName',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              LocalizedText(
                formatMoney(membership.expectedCents(group.amountCents)),
                style: const TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontFamilyFallback: AppTheme.displayFallback,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
              LocalizedText(
                membership.shareLabel,
                style: TextStyle(
                  fontSize: 10.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          if (onRemove != null || onReplace != null)
            PopupMenuButton<String>(
              tooltip: context.tr('Member options'),
              onSelected: (String action) {
                if (action == 'remove') onRemove?.call();
                if (action == 'replace') onReplace?.call();
              },
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                if (onReplace != null)
                  const PopupMenuItem<String>(
                    value: 'replace',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.swap_horiz_rounded),
                      title: LocalizedText('Replace member'),
                    ),
                  ),
                if (onRemove != null)
                  PopupMenuItem<String>(
                    value: 'remove',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(
                        Icons.person_remove_outlined,
                        color: AppTheme.clay,
                      ),
                      title: const LocalizedText(
                        'Remove member',
                        style: TextStyle(color: AppTheme.clay),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

// -------------------------------- Ledger bits -----------------------------

class _LedgerStat extends StatelessWidget {
  const _LedgerStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        LocalizedText(
          context.tr(label).toUpperCase(),
          style: TextStyle(
            fontSize: 9,
            letterSpacing: 0.7,
            fontWeight: FontWeight.w600,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 3),
        LocalizedText(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: AppTheme.displayFont,
            fontFamilyFallback: AppTheme.displayFallback,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _CycleTile extends StatelessWidget {
  const _CycleTile({
    required this.state,
    required this.group,
    required this.cycle,
    required this.onTap,
  });

  final AppState state;
  final EqubGroup group;
  final EqubCycle cycle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final List<Payout> payouts = state.payoutsForCycle(
      group.id,
      cycle.cycleNumber,
    );
    final String winner = payouts.isEmpty
        ? 'Awaiting draw'
        : payouts
              .map(
                (Payout payout) =>
                    state.membershipById(payout.membershipId)?.memberName ??
                    'Member',
              )
              .join(' + ');
    final int amount = payouts.fold<int>(
      0,
      (int sum, Payout payout) => sum + payout.amountCents,
    );
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: cycle.isDrawn
              ? AppTheme.goldSoft.withValues(alpha: 0.5)
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(11),
        ),
        child: cycle.isDrawn
            ? const Icon(
                Icons.emoji_events_rounded,
                size: 18,
                color: AppTheme.gold,
              )
            : LocalizedText(
                '${cycle.cycleNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
      ),
      title: LocalizedText(
        winner,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
      ),
      subtitle: LocalizedText(
        'Cycle ${cycle.cycleNumber} · due ${formatDate(cycle.dueDate)}',
        style: const TextStyle(fontSize: 11.5),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          LocalizedText(
            cycle.isDrawn ? formatMoney(amount) : '—',
            style: const TextStyle(
              fontFamily: AppTheme.displayFont,
              fontFamilyFallback: AppTheme.displayFallback,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          LocalizedText(
            cycle.isDrawn
                ? (payouts.every((Payout payout) => payout.paid)
                      ? 'paid'
                      : 'pending')
                : 'open',
            style: TextStyle(
              fontSize: 10.5,
              color:
                  cycle.isDrawn &&
                      !payouts.every((Payout payout) => payout.paid)
                  ? AppTheme.clay
                  : Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------ Add member sheet --------------------------

class _AddMemberSheet extends StatefulWidget {
  const _AddMemberSheet({required this.state, required this.group});

  final AppState state;
  final EqubGroup group;

  @override
  State<_AddMemberSheet> createState() => _AddMemberSheetState();
}

class _AddMemberSheetState extends State<_AddMemberSheet> {
  final TextEditingController _search = TextEditingController();
  final Map<int, double> _shares = <int, double>{};
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Member> get _available {
    final List<Membership> existing = widget.state.membershipsFor(
      widget.group.id,
    );
    return widget.state.members
        .where(
          (Member member) => !existing.any(
            (Membership membership) => membership.memberId == member.id,
          ),
        )
        .toList();
  }

  List<Member> get _visible {
    final String query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _available;
    return _available.where((Member member) {
      return member.fullName.toLowerCase().contains(query) ||
          displayPhone(member.phone).contains(query);
    }).toList();
  }

  double get _existingShares => widget.state
      .membershipsFor(widget.group.id)
      .fold<double>(0, (double sum, Membership m) => sum + m.share);

  double get _selectedShares =>
      _shares.values.fold<double>(0, (double sum, double share) => sum + share);

  double get _projectedShares => _existingShares + _selectedShares;

  int get _projectedCycles => _projectedShares.round();

  bool get _ready {
    if (_shares.isEmpty) return false;
    final double total = _projectedShares;
    return total >= 2 && (total - _projectedCycles).abs() < 0.0001;
  }

  void _toggle(Member member) {
    setState(() {
      if (_shares.containsKey(member.id)) {
        _shares.remove(member.id);
      } else {
        _shares[member.id] = 1;
      }
      _error = null;
    });
  }

  void _toggleAll(List<Member> visible) {
    if (visible.isEmpty) return;
    setState(() {
      final bool allSelected = visible.every(
        (Member member) => _shares.containsKey(member.id),
      );
      if (allSelected) {
        for (final Member member in visible) {
          _shares.remove(member.id);
        }
      } else {
        for (final Member member in visible) {
          _shares.putIfAbsent(member.id, () => 1);
        }
      }
      _error = null;
    });
  }

  Future<void> _save() async {
    if (_shares.isEmpty) {
      setState(() => _error = 'Select at least one member.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.state.addMemberships(
        group: widget.group,
        entries: <MemberShareInput>[
          for (final MapEntry<int, double> entry in _shares.entries)
            MemberShareInput(memberId: entry.key, share: entry.value),
        ],
      );
      if (mounted) Navigator.pop(context, true);
    } on EqubValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _saving = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Member> available = _available;
    final List<Member> visible = _visible;
    final bool allSelected =
        visible.isNotEmpty &&
        visible.every((Member member) => _shares.containsKey(member.id));

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const LocalizedText(
                      'Add members',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    LocalizedText(
                      'Pick one or more people and set each share. Adding '
                      'members recalculates the cycles.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (available.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: InfoBanner(
                    icon: Icons.check_circle_outline_rounded,
                    title: 'Everyone is already in',
                    message:
                        'Add a new person from the Members tab, then return '
                        'here to pick them.',
                    tone: PillTone.paid,
                  ),
                )
              else ...<Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: context.tr('Search name or phone'),
                      isDense: true,
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              tooltip: context.tr('Clear'),
                              onPressed: () => setState(_search.clear),
                            ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 20, 0),
                  child: Row(
                    children: <Widget>[
                      TextButton.icon(
                        onPressed: visible.isEmpty
                            ? null
                            : () => _toggleAll(visible),
                        icon: Icon(
                          allSelected
                              ? Icons.check_box_outlined
                              : Icons.check_box_outline_blank_rounded,
                          size: 18,
                        ),
                        label: LocalizedText(
                          allSelected ? 'Clear' : 'Select all',
                        ),
                      ),
                      const Spacer(),
                      LocalizedText(
                        '${_shares.length} selected',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: visible.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 34),
                          child: Center(
                            child: LocalizedText(
                              'No matches',
                              style: TextStyle(
                                fontSize: 13,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                          itemCount: visible.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (BuildContext context, int index) {
                            final Member member = visible[index];
                            return _MemberPickRow(
                              member: member,
                              share: _shares[member.id],
                              onToggle: () => _toggle(member),
                              onShareChanged: (double share) =>
                                  setState(() => _shares[member.id] = share),
                            );
                          },
                        ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    LocalizedText(
                      _shares.isEmpty
                          ? 'No members selected yet.'
                          : '${_trimShares(_selectedShares)} new shares · '
                                '$_projectedCycles cycles in total',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    LocalizedText(
                      'Half shares must be added in pairs so every cycle keeps a '
                      'full pot.',
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (_error != null) ...<Widget>[
                      const SizedBox(height: 10),
                      LocalizedText(
                        _error!,
                        style: const TextStyle(
                          color: AppTheme.clay,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextButton(
                        onPressed: _saving
                            ? null
                            : () => Navigator.pop(context),
                        child: const LocalizedText('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: _saving || !_ready ? null : _save,
                        child: LocalizedText(
                          _saving ? 'Adding…' : 'Add selected',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _trimShares(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';
}

class _MemberPickRow extends StatelessWidget {
  const _MemberPickRow({
    required this.member,
    required this.share,
    required this.onToggle,
    required this.onShareChanged,
  });

  final Member member;
  final double? share;
  final VoidCallback onToggle;
  final ValueChanged<double> onShareChanged;

  @override
  Widget build(BuildContext context) {
    final bool selected = share != null;
    return InkWell(
      onTap: onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 5, 8, 5),
        child: Row(
          children: <Widget>[
            Checkbox(value: selected, onChanged: (_) => onToggle()),
            MemberAvatar(
              initials: member.initials,
              seed: member.fullName,
              size: 38,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  LocalizedText(
                    member.fullName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  LocalizedText(
                    displayPhone(member.phone),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (selected)
              DropdownButton<double>(
                value: share,
                underline: const SizedBox.shrink(),
                borderRadius: BorderRadius.circular(12),
                items: const <DropdownMenuItem<double>>[
                  DropdownMenuItem<double>(
                    value: 0.5,
                    child: LocalizedText('Half · ½'),
                  ),
                  DropdownMenuItem<double>(
                    value: 1,
                    child: LocalizedText('Full · 1'),
                  ),
                  DropdownMenuItem<double>(
                    value: 2,
                    child: LocalizedText('Double · 2'),
                  ),
                ],
                onChanged: (double? value) {
                  if (value != null) onShareChanged(value);
                },
              )
            else
              LocalizedText(
                'Tap to add',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// --------------------------- Replace member sheet -------------------------

class _ReplaceMemberSheet extends StatefulWidget {
  const _ReplaceMemberSheet({
    required this.state,
    required this.group,
    required this.membership,
  });

  final AppState state;
  final EqubGroup group;
  final Membership membership;

  @override
  State<_ReplaceMemberSheet> createState() => _ReplaceMemberSheetState();
}

class _ReplaceMemberSheetState extends State<_ReplaceMemberSheet> {
  final TextEditingController _search = TextEditingController();
  int? _memberId;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<Member> get _available {
    final List<Membership> existing = widget.state.membershipsFor(
      widget.group.id,
    );
    return widget.state.members
        .where(
          (Member member) => !existing.any(
            (Membership membership) => membership.memberId == member.id,
          ),
        )
        .toList();
  }

  List<Member> get _visible {
    final String query = _search.text.trim().toLowerCase();
    if (query.isEmpty) return _available;
    return _available.where((Member member) {
      return member.fullName.toLowerCase().contains(query) ||
          displayPhone(member.phone).contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final List<Member> visible = _visible;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.86,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    LocalizedText(
                      'Replace ${widget.membership.memberName}',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    LocalizedText(
                      'The spot keeps its '
                      '${widget.membership.shareLabel.toLowerCase()} and any '
                      'payments already recorded.',
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.4,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (_available.isEmpty)
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: InfoBanner(
                    icon: Icons.person_off_outlined,
                    title: 'No one to swap in',
                    message:
                        'Everyone in your directory is already part of this '
                        'Equb. Add a new person first.',
                    tone: PillTone.gold,
                  ),
                )
              else ...<Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                  child: TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      hintText: context.tr('Search name or phone'),
                      isDense: true,
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              tooltip: context.tr('Clear'),
                              onPressed: () => setState(_search.clear),
                            ),
                    ),
                  ),
                ),
                Flexible(
                  child: visible.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.symmetric(vertical: 34),
                          child: Center(
                            child: LocalizedText(
                              'No matches',
                              style: TextStyle(
                                fontSize: 13,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                          itemCount: visible.length,
                          separatorBuilder: (_, _) => const Divider(height: 1),
                          itemBuilder: (BuildContext context, int index) {
                            final Member member = visible[index];
                            final bool selected = _memberId == member.id;
                            return ListTile(
                              onTap: () =>
                                  setState(() => _memberId = member.id),
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 8,
                              ),
                              leading: Icon(
                                selected
                                    ? Icons.radio_button_checked_rounded
                                    : Icons.radio_button_unchecked_rounded,
                                color: selected
                                    ? AppTheme.forest
                                    : Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                              ),
                              title: LocalizedText(
                                member.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: LocalizedText(
                                displayPhone(member.phone),
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              trailing: MemberAvatar(
                                initials: member.initials,
                                seed: member.fullName,
                                size: 38,
                              ),
                            );
                          },
                        ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const LocalizedText('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed: _memberId == null
                            ? null
                            : () => Navigator.pop(context, _memberId),
                        child: const LocalizedText('Replace member'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
