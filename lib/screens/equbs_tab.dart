/// Equb list tab with the current-cycle overview.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../data/models.dart';
import '../l10n/localized_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/finance_widgets.dart';
import 'create_equb_screen.dart';
import 'equb_detail_screen.dart';

class EqubsTab extends StatelessWidget {
  const EqubsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<EqubGroup> active = state.groups
        .where((EqubGroup group) => group.isActive)
        .toList();
    int expected = 0;
    int collected = 0;
    int memberCount = 0;
    for (final EqubGroup group in active) {
      memberCount += state.membershipsFor(group.id).length;
      final EqubCycle? cycle = state.currentCycleFor(group);
      if (cycle == null) continue;
      expected += state.potCents(group);
      collected += state.collectedForCycle(group, cycle.cycleNumber);
    }
    final int outstanding = expected > collected ? expected - collected : 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: <Widget>[
        _CycleOverview(
          expected: expected,
          collected: collected,
          outstanding: outstanding,
          active: active.length,
          members: memberCount,
        ),
        const SizedBox(height: 20),
        SectionHeader(
          title: 'Your Equbs',
          trailing: StatusPill(
            label: '${state.groups.length} total',
            tone: PillTone.neutral,
          ),
        ),
        if (state.groups.isEmpty)
          EmptyState(
            icon: Icons.savings_outlined,
            title: 'Start your first Equb',
            message:
                'Set the contribution, pick the members, and let Equb keep the '
                'ledger, reminders, and payout turns in order.',
            action: FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CreateEqubScreen(),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const LocalizedText('Create an Equb'),
            ),
          )
        else
          for (final EqubGroup group in state.groups)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GroupCard(group: group),
            ),
      ],
    );
  }
}

class _CycleOverview extends StatelessWidget {
  const _CycleOverview({
    required this.expected,
    required this.collected,
    required this.outstanding,
    required this.active,
    required this.members,
  });

  final int expected;
  final int collected;
  final int outstanding;
  final int active;
  final int members;

  @override
  Widget build(BuildContext context) {
    final double ratio = expected == 0 ? 0 : collected / expected;
    final int percent = (ratio * 100).round();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            AppTheme.forestDeep,
            AppTheme.forest,
            Color(0xFF1E6B48),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.forestDeep.withValues(alpha: 0.25),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const LocalizedText(
                'THIS CYCLE',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 10.5,
                  letterSpacing: 1.2,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Icon(
                Icons.account_balance_wallet_outlined,
                color: Colors.white.withValues(alpha: 0.75),
                size: 18,
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                MoneyText(cents: collected, size: 36, color: Colors.white),
                const SizedBox(width: 7),
                LocalizedText(
                  '/ ${formatMoney(expected)}',
                  style: TextStyle(
                    fontFamily: AppTheme.displayFont,
                    fontFamilyFallback: AppTheme.displayFallback,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ProgressLine(
            value: ratio,
            height: 9,
            color: const Color(0xFFEBCB84),
            background: Colors.white.withValues(alpha: 0.18),
          ),
          const SizedBox(height: 8),
          LocalizedText(
            expected == 0
                ? 'No active cycles yet'
                : '$percent% collected across $active active ${active == 1 ? 'Equb' : 'Equbs'}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.16), height: 1),
          const SizedBox(height: 14),
          Row(
            children: <Widget>[
              Expanded(
                child: HeroStat(
                  label: 'Outstanding',
                  value: formatMoney(outstanding),
                ),
              ),
              Expanded(
                child: HeroStat(label: 'Active Equbs', value: '$active'),
              ),
              Expanded(
                child: HeroStat(label: 'Members', value: '$members'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});

  final EqubGroup group;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<Membership> groupMembers = state.membershipsFor(group.id);
    final int pot = state.potCents(group);
    final EqubCycle? cycle = state.currentCycleFor(group);
    final int paid = cycle == null
        ? pot
        : state.collectedForCycle(group, cycle.cycleNumber);
    final double ratio = pot == 0 ? 0 : (paid / pot).clamp(0.0, 1.0).toDouble();
    final int unpaid = cycle == null
        ? 0
        : state.unpaidForCycle(group, cycle.cycleNumber).length;
    final bool overdue = cycle != null && unpaid > 0 && isPast(cycle.dueDate);

    final (String pill, PillTone tone, IconData? icon) = group.isCompleted
        ? ('Completed', PillTone.gold, Icons.emoji_events_outlined)
        : overdue
        ? ('Overdue', PillTone.late, Icons.schedule_rounded)
        : unpaid == 0
        ? ('Ready to draw', PillTone.paid, Icons.check_rounded)
        : ('Collecting', PillTone.pending, null);

    final int totalPayouts = state.payouts
        .where((Payout payout) => payout.equbId == group.id && payout.paid)
        .fold<int>(0, (int sum, Payout payout) => sum + payout.amountCents);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => EqubDetailScreen(groupId: group.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppTheme.goldSoft.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.savings_rounded,
                      color: AppTheme.forest,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        LocalizedText(
                          group.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        LocalizedText(
                          cycle == null
                              ? '${group.frequency.label} · finished'
                              : '${group.frequency.label} · due ${formatShortDate(cycle.dueDate)}',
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
                  const SizedBox(width: 8),
                  StatusPill(label: pill, tone: tone, icon: icon),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  LocalizedText(
                    cycle == null
                        ? '${group.totalCycles} cycles complete'
                        : 'Cycle ${cycle.cycleNumber} of ${group.totalCycles}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  LocalizedText(
                    group.isCompleted
                        ? '${formatMoney(totalPayouts)} paid out'
                        : '${formatMoney(paid)} / ${formatMoney(pot)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ProgressLine(
                value: ratio,
                color: group.isCompleted ? AppTheme.gold : null,
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Icon(
                    Icons.people_alt_outlined,
                    size: 15,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                  LocalizedText(
                    '${groupMembers.length} ${groupMembers.length == 1 ? 'member' : 'members'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (unpaid > 0) ...<Widget>[
                    const SizedBox(width: 14),
                    Icon(
                      Icons.pending_actions_outlined,
                      size: 15,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 5),
                    LocalizedText(
                      '$unpaid unpaid',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const Spacer(),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
