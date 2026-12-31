/// SMS templates, group broadcasts, and the local send log.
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
import '../widgets/button_label.dart';
import '../widgets/finance_widgets.dart';
import '../widgets/sms_flow.dart';
import 'template_edit_screen.dart';

class MessagesTab extends StatelessWidget {
  const MessagesTab({super.key});

  Future<void> _broadcast(BuildContext context, EqubGroup group) async {
    final AppState state = AppScope.of(context);
    final List<Membership> members = state.membershipsFor(group.id);
    if (members.isEmpty) return;
    final EqubCycle? cycle = state.currentCycleFor(group);
    final String? body = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => _BroadcastSheet(
        group: group,
        memberCount: members.length,
        templates: state.templates,
        cycle: cycle,
      ),
    );
    if (body == null || body.trim().isEmpty || !context.mounted) return;
    final List<SmsDraft> drafts = <SmsDraft>[
      for (final Membership membership in members)
        SmsDraft(
          recipientName: membership.memberName,
          phone: membership.memberPhone,
          body: renderSms(
            body.trim(),
            smsValues(
              group: group,
              cycle: cycle,
              membership: membership,
              amountCents: membership.expectedCents(group.amountCents),
            ),
          ),
          kind: 'custom',
          memberId: membership.memberId,
          equbId: group.id,
          equbName: group.name,
        ),
    ];
    await showSmsFlow(context, drafts, heading: 'Broadcast to ${group.name}');
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: <Widget>[
          Material(
            color: Theme.of(context).colorScheme.surface,
            child: TabBar(
              dividerColor: Colors.transparent,
              labelColor: AppTheme.forest,
              unselectedLabelColor: Theme.of(
                context,
              ).colorScheme.onSurfaceVariant,
              indicatorColor: AppTheme.forest,
              indicatorSize: TabBarIndicatorSize.tab,
              tabs: <Widget>[
                Tab(text: context.tr('Messaging')),
                Tab(text: context.tr('Templates')),
                Tab(text: context.tr('Recent')),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              children: <Widget>[
                _MessagingTab(onBroadcast: _broadcast),
                const _TemplatesTab(),
                const _RecentTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MessagingTab extends StatelessWidget {
  const _MessagingTab({required this.onBroadcast});

  final Future<void> Function(BuildContext context, EqubGroup group)
  onBroadcast;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<EqubGroup> active = state.groups
        .where((EqubGroup group) => group.isActive)
        .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: <Widget>[
        const InfoBanner(
          icon: Icons.sms_outlined,
          title: 'Messages from your SIM',
          message:
              'Send a message to everyone in an Equb. You can start from a '
              'template or write your own, then send in the background or open '
              'your SMS app.',
          tone: PillTone.gold,
        ),
        const SizedBox(height: 18),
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
                onBroadcast: () => onBroadcast(context, group),
              ),
            ),
      ],
    );
  }
}

class _TemplatesTab extends StatelessWidget {
  const _TemplatesTab();

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<SmsTemplate> templates = state.templates;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: <Widget>[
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
        const SizedBox(height: 4),
        LocalizedText(
          'Reusable receipt, reminder and winner messages. Tap one to edit it.',
          style: TextStyle(
            fontSize: 12.5,
            height: 1.4,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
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
      ],
    );
  }
}

class _RecentTab extends StatelessWidget {
  const _RecentTab();

  Future<void> _retry(BuildContext context, List<SmsLog> logs) async {
    if (logs.isEmpty) return;
    final AppState state = AppScope.of(context);
    final List<SmsDraft> drafts = <SmsDraft>[
      for (final SmsLog log in logs)
        SmsDraft(
          recipientName: _recipientName(state, log),
          phone: log.phone,
          body: log.body,
          kind: log.kind,
          memberId: log.memberId,
          equbId: log.equbId,
          equbName: _groupName(state, log),
        ),
    ];
    await showSmsFlow(
      context,
      drafts,
      heading: 'Retry failed',
      confirmLabel: logs.length == 1 ? 'Retry' : 'Retry all',
      existingLogIds: <int>[for (final SmsLog log in logs) log.id],
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final List<SmsLog> logs = state.smsLogs;
    final List<SmsLog> failed = logs
        .where((SmsLog log) => log.status == 'failed')
        .toList();
    final Map<String, List<SmsLog>> groups = <String, List<SmsLog>>{};
    for (final SmsLog log in logs) {
      final String key = '${log.equbId ?? 'none'}|${_groupName(state, log)}';
      groups.putIfAbsent(key, () => <SmsLog>[]).add(log);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
      children: <Widget>[
        SectionHeader(
          title: 'Recent messages',
          trailing: failed.isEmpty
              ? null
              : TextButton.icon(
                  onPressed: () => _retry(context, failed),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: LocalizedText('Retry all failed (${failed.length})'),
                ),
        ),
        const SizedBox(height: 4),
        if (logs.isEmpty)
          LocalizedText(
            'No messages sent from this device yet.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 13,
            ),
          )
        else
          for (final MapEntry<String, List<SmsLog>> entry in groups.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: _LogGroup(
                title: _groupName(state, entry.value.first),
                logs: entry.value,
                onRetry: (List<SmsLog> items) => _retry(context, items),
              ),
            ),
      ],
    );
  }
}

String _groupName(AppState state, SmsLog log) {
  if (log.equbId != null) {
    final EqubGroup? group = state.groupById(log.equbId!);
    if (group != null) return group.name;
  }
  final String? stored = log.equbName?.trim();
  if (stored != null && stored.isNotEmpty) return stored;
  return 'Unknown Equb';
}

String _recipientName(AppState state, SmsLog log) {
  if (log.memberId != null) {
    final Member? member = state.memberById(log.memberId!);
    if (member != null) return member.fullName;
  }
  return log.phone;
}

class _LogGroup extends StatelessWidget {
  const _LogGroup({
    required this.title,
    required this.logs,
    required this.onRetry,
  });

  final String title;
  final List<SmsLog> logs;
  final ValueChanged<List<SmsLog>> onRetry;

  @override
  Widget build(BuildContext context) {
    final List<SmsLog> failed = logs
        .where((SmsLog log) => log.status == 'failed')
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 0, 2, 8),
          child: Row(
            children: <Widget>[
              Expanded(
                child: LocalizedText(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
              ),
              if (failed.isNotEmpty)
                StatusPill(
                  label: '${failed.length} failed',
                  tone: PillTone.late,
                ),
            ],
          ),
        ),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: <Widget>[
              for (int i = 0; i < logs.length; i++) ...<Widget>[
                if (i > 0) const Divider(height: 1),
                _LogTile(
                  log: logs[i],
                  onRetry: () => onRetry(<SmsLog>[logs[i]]),
                ),
              ],
            ],
          ),
        ),
        if (failed.isNotEmpty)
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () => onRetry(failed),
              icon: const Icon(Icons.refresh_rounded, size: 17),
              label: LocalizedText('Retry failed (${failed.length})'),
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
          StatusPill(label: template.kindLabel, tone: PillTone.gold),
          const SizedBox(height: 4),
          LocalizedText(
            formatShortDate(template.updatedAt),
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
  const _GroupMessageCard({required this.group, required this.onBroadcast});

  final EqubGroup group;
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
            SizedBox(
              width: double.infinity,
              child: FilledButton.tonalIcon(
                onPressed: onBroadcast,
                icon: const Icon(Icons.campaign_outlined, size: 17),
                label: const ButtonLabel('Broadcast'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LogTile extends StatelessWidget {
  const _LogTile({required this.log, required this.onRetry});

  final SmsLog log;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final bool failed = log.status == 'failed';
    final String statusLabel = switch (log.status) {
      'failed' => 'Failed',
      'opened' => 'Opened in SMS app',
      _ => 'Sent',
    };
    final PillTone tone = switch (log.status) {
      'failed' => PillTone.late,
      'opened' => PillTone.gold,
      _ => PillTone.paid,
    };
    final IconData icon = switch (log.status) {
      'failed' => Icons.error_outline_rounded,
      'opened' => Icons.open_in_new_rounded,
      _ => Icons.check_circle_outline_rounded,
    };
    final String recipient = _recipientName(state, log);
    final String? detail = recipient == log.phone ? null : log.phone;
    final Color muted = Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(
                  icon,
                  color: failed ? AppTheme.clay : AppTheme.forest,
                  size: 18,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    LocalizedText(
                      detail == null ? recipient : '$recipient · $detail',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    LocalizedText(
                      log.body,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, height: 1.35),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(label: statusLabel, tone: tone),
            ],
          ),
          if (failed && (log.error?.trim().isNotEmpty ?? false))
            Padding(
              padding: const EdgeInsets.only(left: 26, top: 6),
              child: LocalizedText(
                log.error!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5, color: AppTheme.clay),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 26, top: 6),
            child: Row(
              children: <Widget>[
                LocalizedText(
                  formatShortDate(log.createdAt),
                  style: TextStyle(fontSize: 10.5, color: muted),
                ),
                const Spacer(),
                if (failed)
                  TextButton.icon(
                    onPressed: onRetry,
                    style: TextButton.styleFrom(
                      minimumSize: const Size(0, 30),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: const LocalizedText('Retry'),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BroadcastSheet extends StatefulWidget {
  const _BroadcastSheet({
    required this.group,
    required this.memberCount,
    required this.templates,
    required this.cycle,
  });

  final EqubGroup group;
  final int memberCount;
  final List<SmsTemplate> templates;
  final EqubCycle? cycle;

  @override
  State<_BroadcastSheet> createState() => _BroadcastSheetState();
}

class _BroadcastSheetState extends State<_BroadcastSheet> {
  final TextEditingController _body = TextEditingController();
  String? _selectedTemplateId;

  @override
  void dispose() {
    _body.dispose();
    super.dispose();
  }

  Map<String, String> get _groupValues => <String, String>{
    'equb_name': widget.group.name,
    'cycle': '${widget.cycle?.cycleNumber ?? '-'}',
    'due_date': widget.cycle == null ? '-' : formatDate(widget.cycle!.dueDate),
    'date': formatDate(DateTime.now()),
    'frequency': widget.group.frequency.label,
  };

  void _applyTemplate(SmsTemplate template) {
    setState(() {
      _selectedTemplateId = '${template.id}';
      _body.text = renderSms(template.body, _groupValues);
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool hasTemplates = widget.templates.isNotEmpty;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              LocalizedText(
                'Broadcast to ${widget.group.name}',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              LocalizedText(
                'The same message goes to ${widget.memberCount} members.',
                style: TextStyle(
                  fontSize: 12.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (hasTemplates) ...<Widget>[
                const SizedBox(height: 14),
                const LocalizedText(
                  'Start from a template',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: <Widget>[
                      for (final SmsTemplate template in widget.templates)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: LocalizedText(template.name),
                            selected: _selectedTemplateId == '${template.id}',
                            onSelected: (_) => _applyTemplate(template),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _body,
                autofocus: !hasTemplates,
                maxLines: 5,
                maxLength: 480,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  labelText: context.tr('Message'),
                  hintText: context.tr(
                    'e.g. Meeting moved to 4 PM at the usual place. Please arrive on time.',
                  ),
                  alignLabelWithHint: true,
                ),
              ),
              const SizedBox(height: 4),
              LocalizedText(
                'Use {name} and {amount} to personalize each message.',
                style: TextStyle(
                  fontSize: 11.5,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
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
                      onPressed: _body.text.trim().isEmpty
                          ? null
                          : () => Navigator.pop(context, _body.text.trim()),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: const LocalizedText('Continue'),
                    ),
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
