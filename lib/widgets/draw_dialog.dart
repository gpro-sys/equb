/// Winner draw dialog: random pick or a recorded manual override.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/money.dart';
import '../data/models.dart';
import '../l10n/localized_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

Future<DrawOutcome?> showDrawWinnerDialog(
  BuildContext context,
  EqubGroup group,
) {
  return showDialog<DrawOutcome>(
    context: context,
    barrierDismissible: false,
    builder: (BuildContext context) => _DrawWinnerDialog(group: group),
  );
}

class _DrawWinnerDialog extends StatefulWidget {
  const _DrawWinnerDialog({required this.group});

  final EqubGroup group;

  @override
  State<_DrawWinnerDialog> createState() => _DrawWinnerDialogState();
}

class _DrawWinnerDialogState extends State<_DrawWinnerDialog> {
  bool _drawing = false;
  bool _manual = false;
  String? _error;
  DrawOutcome? _outcome;
  int? _selectedCandidate;

  AppState get _state => AppScope.of(context);

  List<DrawCandidate> get _candidates =>
      _state.eligibleCandidates(widget.group);

  /// Manual list without duplicate rows for double-share tickets.
  List<DrawCandidate> get _manualCandidates {
    final Set<String> seen = <String>{};
    final List<DrawCandidate> unique = <DrawCandidate>[];
    for (final DrawCandidate candidate in _candidates) {
      final String key = candidate.winners
          .map((Membership membership) => membership.id)
          .join('-');
      if (seen.add(key)) unique.add(candidate);
    }
    return unique;
  }

  Future<void> _draw({int? manualMembershipId}) async {
    setState(() {
      _drawing = true;
      _error = null;
    });
    try {
      final DrawOutcome outcome = await _state.drawWinner(
        group: widget.group,
        manualMembershipId: manualMembershipId,
      );
      if (!mounted) return;
      setState(() {
        _outcome = outcome;
        _drawing = false;
      });
    } on EqubValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _drawing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _drawing = false;
      });
    }
  }

  void _drawRandom() => _draw();

  void _drawManual() {
    final List<DrawCandidate> candidates = _manualCandidates;
    if (_selectedCandidate == null ||
        _selectedCandidate! >= candidates.length) {
      setState(
        () => _error = 'Choose the member who should receive this cycle.',
      );
      return;
    }
    _draw(manualMembershipId: candidates[_selectedCandidate!].winners.first.id);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: LocalizedText(
        _outcome == null ? 'Draw cycle winner' : 'Cycle drawn',
      ),
      content: SingleChildScrollView(
        child: _outcome != null ? _result(context) : _picker(context),
      ),
      actions: _outcome != null
          ? <Widget>[
              FilledButton(
                onPressed: () => Navigator.pop(context, _outcome),
                child: const LocalizedText('Done'),
              ),
            ]
          : <Widget>[
              TextButton(
                onPressed: _drawing ? null : () => Navigator.pop(context, null),
                child: const LocalizedText('Cancel'),
              ),
              if (_manual)
                FilledButton(
                  onPressed: _drawing ? null : _drawManual,
                  child: const LocalizedText('Draw manually'),
                )
              else
                FilledButton(
                  onPressed: _drawing ? null : _drawRandom,
                  child: const LocalizedText('Draw at random'),
                ),
            ],
    );
  }

  Widget _picker(BuildContext context) {
    final EqubCycle? cycle = _state.currentCycleFor(widget.group);
    final List<DrawCandidate> candidates = _manualCandidates;
    final int pot = _state.potCents(widget.group);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.goldSoft.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              LocalizedText(
                cycle == null ? 'No open cycle' : 'Cycle ${cycle.cycleNumber}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 4),
              LocalizedText(
                'Pot ${formatMoney(pot)} · ${candidates.length} '
                '${candidates.length == 1 ? 'ticket' : 'tickets'} in the draw',
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LocalizedText(
          'Only members with unused payout turns are included. A half-share '
          'pair shares one turn and splits the pot.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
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
        const SizedBox(height: 14),
        SegmentedButton<bool>(
          segments: const <ButtonSegment<bool>>[
            ButtonSegment<bool>(
              value: false,
              label: LocalizedText('Random'),
              icon: Icon(Icons.shuffle_rounded, size: 16),
            ),
            ButtonSegment<bool>(
              value: true,
              label: LocalizedText('Manual'),
              icon: Icon(Icons.touch_app_outlined, size: 16),
            ),
          ],
          selected: <bool>{_manual},
          onSelectionChanged: _drawing
              ? null
              : (Set<bool> value) => setState(() {
                  _manual = value.first;
                  _error = null;
                }),
        ),
        if (_manual) ...<Widget>[
          const SizedBox(height: 10),
          Container(
            constraints: const BoxConstraints(maxHeight: 250),
            decoration: BoxDecoration(
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: RadioGroup<int>(
              groupValue: _selectedCandidate,
              onChanged: (int? value) {
                if (_drawing) return;
                setState(() => _selectedCandidate = value);
              },
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: candidates.length,
                itemBuilder: (BuildContext context, int index) {
                  final DrawCandidate candidate = candidates[index];
                  return RadioListTile<int>(
                    value: index,
                    dense: true,
                    title: LocalizedText(
                      candidate.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: LocalizedText(
                      candidate.isHalf ? 'Half-share pair' : 'Full payout turn',
                      style: const TextStyle(fontSize: 11),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          LocalizedText(
            'Manual draws are recorded with method “manual” in the ledger.',
            style: TextStyle(
              fontSize: 11.5,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (_drawing) ...<Widget>[
          const SizedBox(height: 16),
          const Center(
            child: SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ),
        ],
      ],
    );
  }

  Widget _result(BuildContext context) {
    final DrawOutcome outcome = _outcome!;
    final String names = outcome.winners
        .map((Membership membership) => membership.memberName)
        .join(' + ');
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 48,
              height: 48,
              decoration: const BoxDecoration(
                color: AppTheme.goldSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.emoji_events_rounded,
                color: AppTheme.gold,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  LocalizedText(
                    names,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  LocalizedText(
                    'Cycle ${outcome.cycleNumber} · '
                    '${outcome.isManual ? 'manual draw' : 'random draw'}',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[AppTheme.forestDeep, AppTheme.forest],
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              const LocalizedText(
                'PAYOUT',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              LocalizedText(
                formatMoney(outcome.totalCents),
                style: const TextStyle(
                  fontFamily: AppTheme.displayFont,
                  fontFamilyFallback: AppTheme.displayFallback,
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
        if (outcome.payouts.length > 1) ...<Widget>[
          const SizedBox(height: 12),
          for (final Payout payout in outcome.payouts)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: LocalizedText(
                      _state.membershipById(payout.membershipId)?.memberName ??
                          'Member',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
                  LocalizedText(
                    formatMoney(payout.amountCents),
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 12),
        LocalizedText(
          'The cycle is now marked as drawn. You can send the winner notice '
          'from the Equb screen.',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
