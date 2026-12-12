/// SMS templates, group reminders, broadcasts, and the local send log.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/dates.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../services/sms_templates.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/button_label.dart';
import '../widgets/finance_widgets.dart';
import '../widgets/sms_flow.dart';
import 'template_edit_screen.dart';

class MessagesTab extends StatelessWidget {
  const MessagesTab({super.key});

  Future<void> _remindUnpaid(BuildContext context, EqubGroup group) async {
    final AppState state = AppScope.of(context);
    final EqubCycle? cycle = state.currentCycleFor(group);
    if (cycle == null) {
      showAppSnack(context, LocalizedText('This Equb has no open cycle.'));
      return;
    }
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
        language: state.settings.templateLanguage,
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
    if (!context.mounted) return;
    await showSmsFlow(
      context,
      drafts,
      heading: 'Remind ${drafts.length} unpaid',
    );
  }

  Future<void> _broadcast(BuildContext context, EqubGroup group) async {
    final AppState state = AppScope.of(context);
    final List<Membership> members = state.membershipsFor(group.id);
    if (members.isEmpty) return;
    final String? body = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) =>
          _BroadcastSheet(group: group, memberCount: members.length),
    );
    if (body == null || body.trim().isEmpty || !context.mounted) return;
    final List<SmsDraft> drafts = <SmsDraft>[
      for (final Membership membership in members)
        SmsDraft(
          recipientName: membership.memberName,
          phone: membership.memberPhone,
          body: body.trim(),
          kind: 'custom',
          memberId: membership.memberId,
        ),
    ];
    await showSmsFlow(context, drafts, heading: 'Broadcast to ${group.name}');
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<EqubGroup> active = state.groups
        .where((EqubGroup group) => group.isActive)
        .toList();
    final List<SmsTemplate> templates = state.templates;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
      children: <Widget>[
        InfoBanner(
          icon: Icons.sms_outlined,
          title: 'Messages from your SIM',
          message:
              'Receipts, reminders and winner notices use the templates below. '
              'You can send directly in the background or open your SMS app.',
          tone: PillTone.gold,
        ),
        const SizedBox(height: 18),
        SectionHeader(
          title: 'Templates',
          trailing: TextButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const TemplateEditScreen(),
              ),
            ),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const LocalizedText('New'),
          ),
        ),
        if (templates.isEmpty)
          const EmptyState(
            icon: Icons.text_snippet_outlined,
            title: 'No templates',
            message: 'Create a receipt, reminder, or custom SMS template.',
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (int i = 0; i < templates.length; i++) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  _TemplateTile(template: templates[i]),
                ],
              ],
            ),
          ),
        const SizedBox(height: 20),
        const SectionHeader(title: 'Send to a group'),
        if (active.isEmpty)
          LocalizedText(
            'No active Equbs yet.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          )
        else
          for (final EqubGroup group in active)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _GroupMessageCard(
                group: group,
                onRemind: () => _remindUnpaid(context, group),
                onBroadcast: () => _broadcast(context, group),
              ),
            ),
        const SizedBox(height: 10),
        const SectionHeader(title: 'Recent messages'),
        if (state.smsLogs.isEmpty)
          LocalizedText(
            'No messages sent from this device yet.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          )
        else
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: <Widget>[
                for (
                  int i = 0;
                  i < state.smsLogs.take(12).length;
                  i++
                ) ...<Widget>[
                  if (i > 0) const Divider(height: 1),
                  _LogTile(log: state.smsLogs[i]),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _TemplateTile extends StatelessWidget {
  const _TemplateTile({required this.template});

  final SmsTemplate template;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TemplateEditScreen(template: template),
        ),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppTheme.goldSoft.withValues(alpha: 0.45),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          switch (template.kind) {
            'receipt' => Icons.receipt_long_outlined,
            'reminder' => Icons.notifications_active_outlined,
            'winner' => Icons.emoji_events_outlined,
            _ => Icons.chat_bubble_outline_rounded,
          },
          size: 20,
          color: AppTheme.forest,
        ),
      ),
      title: LocalizedText(
        template.name,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: LocalizedText(
        template.body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: <Widget>[
          StatusPill(label: template.languageLabel, tone: PillTone.gold),
          const SizedBox(height: 4),
          LocalizedText(
            template.kindLabel,
            style: TextStyle(
              fontSize: 10.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupMessageCard extends StatelessWidget {
  const _GroupMessageCard({
    required this.group,
    required this.onRemind,
    required this.onBroadcast,
  });

  final EqubGroup group;
  final VoidCallback onRemind;
  final VoidCallback onBroadcast;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final EqubCycle? cycle = state.currentCycleFor(group);
    final int unpaid = cycle == null
        ? 0
        : state.unpaidForCycle(group, cycle.cycleNumber).length;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Icon(
                  Icons.savings_outlined,
                  size: 18,
                  color: AppTheme.gold,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: LocalizedText(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
                LocalizedText(
                  cycle == null
                      ? 'Complete'
                      : 'Cycle ${cycle.cycleNumber} · $unpaid unpaid',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: cycle == null || unpaid == 0 ? null : onRemind,
                    icon: const Icon(
                      Icons.notifications_active_outlined,
                      size: 17,
                    ),
                    label: ButtonLabel(
                      unpaid == 0 ? 'All paid' : 'Remind $unpaid',
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: onBroadcast,
                    icon: const Icon(Icons.campaign_outlined, size: 17),
                    label: const ButtonLabel('Broadcast'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log});

  final SmsLog log;

  @override
  Widget build(BuildContext context) {
    final (Color color, IconData icon) = switch (log.status) {
      'failed' => (AppTheme.clay, Icons.error_outline_rounded),
      'opened' => (AppTheme.gold, Icons.open_in_new_rounded),
      _ => (AppTheme.forest, Icons.check_circle_outline_rounded),
    };
    return ListTile(
      dense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      leading: Icon(icon, color: color, size: 20),
      title: LocalizedText(
        log.phone,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      subtitle: LocalizedText(
        log.body,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5),
      ),
      trailing: LocalizedText(
        formatShortDate(log.createdAt),
        style: TextStyle(
          fontSize: 10.5,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _BroadcastSheet extends StatefulWidget {
  const _BroadcastSheet({required this.group, required this.memberCount});

  final EqubGroup group;
  final int memberCount;

  @override
  State<_BroadcastSheet> createState() => _BroadcastSheetState();
}

class _BroadcastSheetState extends State<_BroadcastSheet> {
  final TextEditingController _body = TextEditingController();

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            LocalizedText(
              'Broadcast to ${widget.group.name}',
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            LocalizedText(
              'The same message goes to ${widget.memberCount} members.',
              style: TextStyle(
                fontSize: 12.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _body,
              autofocus: true,
              maxLines: 5,
              maxLength: 480,
              decoration: InputDecoration(
                hintText: context.tr(
                  'e.g. Meeting moved to 4 PM at the usual place. Please arrive on time.',
                ),
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            Row(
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
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, _body.text.trim()),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    label: const LocalizedText('Continue'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
