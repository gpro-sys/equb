/// Shared SMS sending flows: confirmation, batch progress, and compose fallback.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../data/models.dart';
import '../l10n/localized_text.dart';
import '../services/sms_templates.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'app_snack.dart';
import 'finance_widgets.dart';

class BatchSendResult {
  const BatchSendResult({
    required this.sent,
    required this.failed,
    required this.cancelled,
    required this.errors,
  });

  final int sent;
  final int failed;
  final bool cancelled;
  final List<String> errors;
}

Future<void> showSmsFlow(
  BuildContext context,
  List<SmsDraft> drafts, {
  String? heading,
  String? confirmLabel,
  List<int>? existingLogIds,
}) async {
  if (drafts.isEmpty) return;
  assert(
    existingLogIds == null || existingLogIds.length == drafts.length,
    'existingLogIds must align with drafts.',
  );
  final AppState state = AppScope.of(context);
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final int? firstLogId = existingLogIds != null && existingLogIds.isNotEmpty
      ? existingLogIds.first
      : null;

  if (!state.native.isAndroid) {
    showAppSnackOn(
      messenger,
      LocalizedText('SMS sending is available in the Android app.'),
    );
    return;
  }

  if (!state.settings.useDirectSms) {
    if (drafts.length == 1) {
      await _composeOne(
        context,
        state,
        drafts.first,
        messenger,
        logId: firstLogId,
      );
      return;
    }
    final bool? open = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const LocalizedText('Direct SMS is off'),
        content: LocalizedText(
          '${drafts.length} messages are ready. Turn on direct SMS in Settings '
          'to send them all through your SIM, or open the first one in your '
          'SMS app.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText('Open first'),
          ),
        ],
      ),
    );
    if (open == true && context.mounted) {
      await _composeOne(
        context,
        state,
        drafts.first,
        messenger,
        logId: firstLogId,
      );
    }
    return;
  }

  bool granted = await state.native.hasSmsPermission();
  if (!granted) {
    granted = await state.native.requestSmsPermission();
  }
  if (!granted) {
    if (!context.mounted) return;
    final bool? compose = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const LocalizedText('SMS permission needed'),
        content: const LocalizedText(
          'Equb needs permission to send messages from your SIM. You can allow '
          'it in Android settings, or open the SMS app and send manually.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: LocalizedText(
              drafts.length == 1 ? 'Open SMS app' : 'Open first message',
            ),
          ),
        ],
      ),
    );
    if (compose == true && context.mounted) {
      await _composeOne(
        context,
        state,
        drafts.first,
        messenger,
        logId: firstLogId,
      );
    }
    return;
  }

  if (!context.mounted) return;
  final bool? confirm = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => _SendConfirmDialog(
      drafts: drafts,
      throttleMs: state.settings.smsThrottleMs,
      heading: heading,
      confirmLabel: confirmLabel,
    ),
  );
  if (confirm != true || !context.mounted) return;

  final BatchSendResult? result = await showDialog<BatchSendResult>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) => _BatchSendDialog(
      state: state,
      drafts: drafts,
      throttleMs: state.settings.smsThrottleMs,
      subscriptionId: state.settings.simSubscriptionId,
      existingLogIds: existingLogIds,
    ),
  );
  if (result == null) return;
  final String message = result.failed == 0
      ? '${result.sent} SMS ${result.sent == 1 ? 'message' : 'messages'} queued.'
      : '${result.sent} sent, ${result.failed} failed${result.cancelled ? ' (stopped)' : ''}.';
  showAppSnackOn(messenger, LocalizedText(message));
}

Future<void> _composeOne(
  BuildContext context,
  AppState state,
  SmsDraft draft,
  ScaffoldMessengerState messenger, {
  int? logId,
}) async {
  try {
    await state.native.composeSms(address: draft.phone, body: draft.body);
    await _recordSmsResult(state, draft, logId: logId, status: 'opened');
    showAppSnackOn(
      messenger,
      LocalizedText('SMS app opened for ${draft.recipientName}.'),
    );
  } catch (error) {
    if (logId != null) {
      await state.updateSmsLog(id: logId, status: 'failed', error: '$error');
    }
    showAppSnackOn(messenger, LocalizedText('$error'));
  }
}

Future<void> _recordSmsResult(
  AppState state,
  SmsDraft draft, {
  int? logId,
  required String status,
  String? error,
}) async {
  if (logId != null) {
    await state.updateSmsLog(id: logId, status: status, error: error);
    return;
  }
  await state.logSms(
    memberId: draft.memberId,
    equbId: draft.equbId,
    equbName: draft.equbName,
    phone: draft.phone,
    body: draft.body,
    kind: draft.kind,
    status: status,
    error: error,
  );
}

class _SendConfirmDialog extends StatelessWidget {
  const _SendConfirmDialog({
    required this.drafts,
    required this.throttleMs,
    this.heading,
    this.confirmLabel,
  });

  final List<SmsDraft> drafts;
  final int throttleMs;
  final String? heading;
  final String? confirmLabel;

  @override
  Widget build(BuildContext context) {
    final SmsDraft first = drafts.first;
    final double seconds = throttleMs / 1000;
    return AlertDialog(
      title: LocalizedText(heading ?? 'Send ${drafts.length} SMS?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            LocalizedText(
              drafts.length == 1
                  ? 'To ${first.recipientName} · ${first.phone}'
                  : 'To ${drafts.length} members · ${first.recipientName} first',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: LocalizedText(
                first.body,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, height: 1.4),
              ),
            ),
            const SizedBox(height: 10),
            LocalizedText(
              drafts.length == 1
                  ? 'Sent through your SIM card. Carrier charges may apply.'
                  : 'Sent through your SIM card with ${seconds.toStringAsFixed(1)}s '
                        'between messages. Carrier charges may apply.',
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const LocalizedText('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: LocalizedText(
            confirmLabel ??
                (drafts.length == 1
                    ? 'Send SMS'
                    : 'Send all (${drafts.length})'),
          ),
        ),
      ],
    );
  }
}

class _BatchSendDialog extends StatefulWidget {
  const _BatchSendDialog({
    required this.state,
    required this.drafts,
    required this.throttleMs,
    required this.subscriptionId,
    this.existingLogIds,
  });

  final AppState state;
  final List<SmsDraft> drafts;
  final int throttleMs;
  final int subscriptionId;
  final List<int>? existingLogIds;

  @override
  State<_BatchSendDialog> createState() => _BatchSendDialogState();
}

class _BatchSendDialogState extends State<_BatchSendDialog> {
  int _index = 0;
  int _sent = 0;
  int _failed = 0;
  bool _cancelRequested = false;
  bool _finished = false;
  final List<String> _errors = <String>[];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    for (int i = 0; i < widget.drafts.length; i++) {
      if (_cancelRequested || !mounted) break;
      setState(() => _index = i);
      final SmsDraft draft = widget.drafts[i];
      final int? logId = widget.existingLogIds?[i];
      try {
        await widget.state.native.sendSms(
          address: draft.phone,
          body: draft.body,
          subscriptionId: widget.subscriptionId,
        );
        _sent++;
        await _recordSmsResult(
          widget.state,
          draft,
          logId: logId,
          status: 'sent',
        );
      } catch (error) {
        _failed++;
        _errors.add('${draft.recipientName}: $error');
        await _recordSmsResult(
          widget.state,
          draft,
          logId: logId,
          status: 'failed',
          error: '$error',
        );
      }
      if (!mounted) return;
      setState(() {});
      if (i < widget.drafts.length - 1 &&
          !_cancelRequested &&
          widget.throttleMs > 0) {
        await Future<void>.delayed(Duration(milliseconds: widget.throttleMs));
      }
    }
    if (!mounted) return;
    setState(() => _finished = true);
    Navigator.of(context).pop(
      BatchSendResult(
        sent: _sent,
        failed: _failed,
        cancelled: _cancelRequested,
        errors: List<String>.unmodifiable(_errors),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int done = _sent + _failed;
    final int total = widget.drafts.length;
    final SmsDraft current = widget.drafts[_index.clamp(0, total - 1)];
    final double progress = total == 0 ? 0 : done / total;
    return PopScope(
      canPop: false,
      child: AlertDialog(
        title: LocalizedText(_finished ? 'Finished' : 'Sending SMS'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            ProgressLine(value: progress),
            const SizedBox(height: 14),
            LocalizedText(
              '$done of $total processed',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            LocalizedText(
              _cancelRequested
                  ? 'Stopping after the current message…'
                  : '${current.recipientName} · ${current.phone}',
              style: TextStyle(
                fontSize: 12.5,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            if (_failed > 0) ...<Widget>[
              const SizedBox(height: 10),
              LocalizedText(
                '$_failed failed',
                style: const TextStyle(
                  color: AppTheme.clay,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
              LocalizedText(
                _errors.last,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11.5),
              ),
            ],
            const SizedBox(height: 12),
            const LocalizedText(
              'Keep the app open until sending finishes.',
              style: TextStyle(fontSize: 11.5),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: _cancelRequested || _finished
                ? null
                : () => setState(() => _cancelRequested = true),
            child: LocalizedText(_cancelRequested ? 'Stopping…' : 'Stop'),
          ),
        ],
      ),
    );
  }
}

Future<void> showReceiptPrompt(
  BuildContext context,
  ContributionChange change,
) async {
  final AppState state = AppScope.of(context);
  if (!state.settings.autoReceipt) return;
  final SmsDraft? draft = buildDraft(
    group: change.group,
    cycle: change.cycle,
    membership: change.membership,
    amountCents: change.amountCents,
    kind: 'receipt',
    templates: state.templates,
  );
  if (draft == null) return;
  final bool? send = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (BuildContext context) =>
        _ReceiptSheet(change: change, draft: draft),
  );
  if (send == true && context.mounted) {
    await showSmsFlow(context, <SmsDraft>[draft], heading: 'Send receipt');
  }
}

class _ReceiptSheet extends StatelessWidget {
  const _ReceiptSheet({required this.change, required this.draft});

  final ContributionChange change;
  final SmsDraft draft;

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
            Row(
              children: <Widget>[
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: AppTheme.paidTintFor(context),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: AppTheme.forest,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const LocalizedText(
                        'Payment recorded',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      LocalizedText(
                        '${change.membership.memberName} · cycle ${change.cycle.cycleNumber}',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                MoneyText(cents: change.amountCents, size: 22),
              ],
            ),
            const SizedBox(height: 16),
            const LocalizedText(
              'Receipt preview',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(14),
              ),
              child: LocalizedText(
                draft.body,
                style: const TextStyle(fontSize: 13, height: 1.45),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const LocalizedText('Not now'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context, true),
                    icon: const Icon(Icons.sms_rounded, size: 18),
                    label: const LocalizedText('Send receipt'),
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

Future<void> sendReminderForMembership(
  BuildContext context, {
  required EqubGroup group,
  required EqubCycle cycle,
  required Membership membership,
}) async {
  final AppState state = AppScope.of(context);
  final SmsDraft? draft = buildDraft(
    group: group,
    cycle: cycle,
    membership: membership,
    amountCents: membership.expectedCents(group.amountCents),
    kind: 'reminder',
    templates: state.templates,
  );
  if (draft == null) {
    showAppSnack(context, LocalizedText('No reminder template is available.'));
    return;
  }
  if (!context.mounted) return;
  await showSmsFlow(context, <SmsDraft>[draft], heading: 'Send reminder');
}

Future<void> sendWinnerNotices(
  BuildContext context, {
  required EqubGroup group,
  required int cycleNumber,
  DrawOutcome? outcome,
}) async {
  final AppState state = AppScope.of(context);
  final List<Payout> payouts =
      outcome?.payouts ?? state.payoutsForCycle(group.id, cycleNumber);
  final List<SmsDraft> drafts = <SmsDraft>[];
  for (final Payout payout in payouts) {
    final Membership? membership = state.membershipById(payout.membershipId);
    if (membership == null) continue;
    final SmsDraft? draft = buildDraft(
      group: group,
      cycle: state
          .cyclesFor(group.id)
          .where((EqubCycle c) => c.cycleNumber == cycleNumber)
          .firstOrNull,
      membership: membership,
      amountCents: payout.amountCents,
      kind: 'winner',
      templates: state.templates,
    );
    if (draft != null) drafts.add(draft);
  }
  if (drafts.isEmpty) return;
  if (!context.mounted) return;
  await showSmsFlow(context, drafts, heading: 'Send winner notice');
}

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull {
    for (final T value in this) {
      return value;
    }
    return null;
  }
}
