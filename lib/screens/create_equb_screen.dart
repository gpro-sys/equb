/// Create a new Equb: contribution, schedule, members and shares.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/phone.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/ethiopian_date_picker.dart';
import '../widgets/finance_widgets.dart';
import '../widgets/member_form_sheet.dart';
import 'equb_detail_screen.dart';

class CreateEqubScreen extends StatefulWidget {
  const CreateEqubScreen({super.key});

  @override
  State<CreateEqubScreen> createState() => _CreateEqubScreenState();
}

class _CreateEqubScreenState extends State<CreateEqubScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _amount = TextEditingController();
  final TextEditingController _memberSearch = TextEditingController();
  final Map<int, double> _shares = <int, double>{};
  final GlobalKey _basicsKey = GlobalKey();
  final GlobalKey _membersKey = GlobalKey();
  EqubFrequency _frequency = EqubFrequency.weekly;
  DateTime _startDate = dateOnly(DateTime.now());
  bool _saving = false;
  String? _error;
  String? _nameError;
  String? _amountError;
  String? _membersError;

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    _memberSearch.dispose();
    super.dispose();
  }

  double get _totalShares =>
      _shares.values.fold<double>(0, (double sum, double share) => sum + share);

  int? get _amountCents => parseMoneyToCents(_amount.text);

  int get _cycleCount => _totalShares.round();

  bool get _sharesReady =>
      _totalShares >= 2 && (_totalShares - _cycleCount).abs() < 0.0001;

  int get _potCents => ((_amountCents ?? 0) * _totalShares).round();

  Future<void> _pickStartDate() async {
    final DateTime? picked = await showAppDatePicker(
      context,
      initialDate: _startDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      helpText: 'First contribution date',
    );
    if (picked != null) setState(() => _startDate = dateOnly(picked));
  }

  Future<void> _addMember() async {
    await showMemberForm(context);
    if (mounted) setState(() {});
  }

  void _toggleMember(int memberId) {
    setState(() {
      _membersError = null;
      if (_shares.containsKey(memberId)) {
        _shares.remove(memberId);
      } else {
        _shares[memberId] = 1;
      }
    });
  }

  void _toggleAllMembers(List<Member> visible) {
    if (visible.isEmpty) return;
    setState(() {
      _membersError = null;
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
    });
  }

  /// Scrolls the first invalid section into view after an error is set.
  void _revealFirstError({required bool basics}) {
    final GlobalKey target = basics ? _basicsKey : _membersKey;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BuildContext? targetContext = target.currentContext;
      if (targetContext == null) return;
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: 0.08,
      );
    });
  }

  Future<void> _create() async {
    final AppState state = AppScope.of(context);
    final String? nameError = _name.text.trim().isEmpty
        ? 'Give this Equb a name.'
        : null;
    final int? cents = _amountCents;
    final String? amountError = cents == null || cents <= 0
        ? 'Enter a valid contribution amount.'
        : null;
    final String? membersError = _shares.isEmpty
        ? 'Select the members who will join.'
        : !_sharesReady
        ? 'Half-share members must be added in pairs so every cycle forms a '
              'full pot.'
        : null;
    if (nameError != null || amountError != null || membersError != null) {
      setState(() {
        _nameError = nameError;
        _amountError = amountError;
        _membersError = membersError;
        _saving = false;
        _error = null;
      });
      _revealFirstError(basics: nameError != null || amountError != null);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
      _nameError = null;
      _amountError = null;
      _membersError = null;
    });
    try {
      final int groupId = await state.createGroup(
        name: _name.text,
        amountCents: cents!,
        frequency: _frequency,
        startDate: _startDate,
        entries: <MemberShareInput>[
          for (final MapEntry<int, double> entry in _shares.entries)
            MemberShareInput(memberId: entry.key, share: entry.value),
        ],
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(
          builder: (BuildContext context) => EqubDetailScreen(groupId: groupId),
        ),
      );
    } on EqubValidationException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _saving = false;
      });
      showAppSnack(context, LocalizedText(error.message));
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _saving = false;
      });
      showAppSnack(context, LocalizedText('$error'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final String query = _memberSearch.text.trim().toLowerCase();
    final List<Member> visible = state.members.where((Member member) {
      if (query.isEmpty) return true;
      return member.fullName.toLowerCase().contains(query) ||
          displayPhone(member.phone).contains(query);
    }).toList();
    final bool allVisibleSelected =
        visible.isNotEmpty &&
        visible.every((Member member) => _shares.containsKey(member.id));
    final int? cents = _amountCents;

    return Scaffold(
      appBar: AppBar(title: const LocalizedText('New Equb')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: <Widget>[
          const _StepLabel(number: '1', label: 'The basics'),
          Card(
            key: _basicsKey,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    onChanged: (_) {
                      if (_nameError != null) setState(() => _nameError = null);
                    },
                    decoration: InputDecoration(
                      labelText: context.tr('Equb name'),
                      hintText: context.tr('e.g. Merkato Weekly Equb'),
                      prefixIcon: const Icon(Icons.savings_outlined),
                      errorText: _nameError == null
                          ? null
                          : context.tr(_nameError!),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() => _amountError = null),
                    decoration: InputDecoration(
                      labelText: context.tr('Contribution per full share'),
                      hintText: '1,000',
                      prefixIcon: const Icon(Icons.payments_outlined),
                      suffixText: context.tr('ETB'),
                      helperText: context.tr(
                        'Charged every cycle for one full share.',
                      ),
                      errorText: _amountError == null
                          ? null
                          : context.tr(_amountError!),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LocalizedText(
                    'Frequency',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<EqubFrequency>(
                    segments: <ButtonSegment<EqubFrequency>>[
                      for (final EqubFrequency frequency
                          in EqubFrequency.values)
                        ButtonSegment<EqubFrequency>(
                          value: frequency,
                          label: LocalizedText(frequency.label),
                        ),
                    ],
                    selected: <EqubFrequency>{_frequency},
                    onSelectionChanged: (Set<EqubFrequency> value) =>
                        setState(() => _frequency = value.first),
                  ),
                  const SizedBox(height: 14),
                  InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: _pickStartDate,
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: context.tr('First contribution date'),
                        prefixIcon: const Icon(Icons.event_outlined),
                        suffixIcon: const Icon(Icons.chevron_right_rounded),
                      ),
                      child: LocalizedText(
                        formatDualDate(_startDate),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Row(
            key: _membersKey,
            children: <Widget>[
              const Expanded(
                child: _StepLabel(number: '2', label: 'Members'),
              ),
              TextButton.icon(
                onPressed: _addMember,
                icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                label: const LocalizedText('New member'),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (_membersError != null) ...<Widget>[
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.lateTintFor(context),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.error_outline_rounded,
                    size: 16,
                    color: AppTheme.clay,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: LocalizedText(
                      _membersError!,
                      style: const TextStyle(
                        color: AppTheme.clay,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (state.members.isEmpty)
            EmptyState(
              icon: Icons.people_outline_rounded,
              title: 'Add members first',
              message:
                  'Every Equb needs at least two full shares. Add people to '
                  'your directory, then pick them here.',
              action: FilledButton.icon(
                onPressed: _addMember,
                icon: const Icon(Icons.person_add_alt_1_rounded),
                label: const LocalizedText('Add a member'),
              ),
            )
          else ...<Widget>[
            TextField(
              controller: _memberSearch,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: context.tr('Search name or phone'),
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _memberSearch.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        tooltip: context.tr('Clear'),
                        onPressed: () => setState(_memberSearch.clear),
                      ),
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                TextButton.icon(
                  onPressed: visible.isEmpty
                      ? null
                      : () => _toggleAllMembers(visible),
                  icon: Icon(
                    allVisibleSelected
                        ? Icons.check_box_outlined
                        : Icons.check_box_outline_blank_rounded,
                    size: 18,
                  ),
                  label: LocalizedText(
                    allVisibleSelected ? 'Clear' : 'Select all',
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
            if (visible.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Center(
                  child: LocalizedText(
                    'No matches',
                    style: TextStyle(
                      fontSize: 13,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              )
            else
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < visible.length; i++) ...<Widget>[
                      if (i > 0) const Divider(height: 1),
                      _MemberShareRow(
                        member: visible[i],
                        share: _shares[visible[i].id],
                        onToggle: () => _toggleMember(visible[i].id),
                        onShareChanged: (double share) => setState(() {
                          _membersError = null;
                          _shares[visible[i].id] = share;
                        }),
                      ),
                    ],
                  ],
                ),
              ),
          ],
          const SizedBox(height: 10),
          LocalizedText(
            'A half share is paid by one person and paired with another half '
            'share. The pair shares one payout turn and splits the pot.',
            style: TextStyle(
              fontSize: 12,
              height: 1.4,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 22),
          _SummaryCard(
            selectedMembers: _shares.length,
            totalShares: _totalShares,
            cycles: _cycleCount,
            amountCents: cents ?? 0,
            potCents: _potCents,
            startDate: _startDate,
            frequency: _frequency,
          ),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.lateTintFor(context),
                borderRadius: BorderRadius.circular(12),
              ),
              child: LocalizedText(
                _error!,
                style: const TextStyle(
                  color: AppTheme.clay,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: FilledButton.icon(
            onPressed: _saving ? null : _create,
            icon: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.check_rounded),
            label: LocalizedText(_saving ? 'Creating…' : 'Create Equb'),
          ),
        ),
      ),
    );
  }
}

class _StepLabel extends StatelessWidget {
  const _StepLabel({required this.number, required this.label});

  final String number;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppTheme.forest,
            shape: BoxShape.circle,
          ),
          child: LocalizedText(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        LocalizedText(
          label,
          style: Theme.of(
            context,
          ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

class _MemberShareRow extends StatelessWidget {
  const _MemberShareRow({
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
        padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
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
                  if (selected)
                    LocalizedText(
                      'Share ${_shareLabel(share!)}',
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

  String _shareLabel(double value) => switch (value) {
    0.5 => 'half',
    2 => 'double',
    _ => 'full',
  };
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.selectedMembers,
    required this.totalShares,
    required this.cycles,
    required this.amountCents,
    required this.potCents,
    required this.startDate,
    required this.frequency,
  });

  final int selectedMembers;
  final double totalShares;
  final int cycles;
  final int amountCents;
  final int potCents;
  final DateTime startDate;
  final EqubFrequency frequency;

  @override
  Widget build(BuildContext context) {
    final DateTime end = frequency.addTo(
      startDate,
      cycles <= 0 ? 0 : cycles - 1,
    );
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[AppTheme.forestDeep, AppTheme.forest],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const LocalizedText(
            'YOUR PLAN',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: HeroStat(
                  label: 'Pot per cycle',
                  value: formatMoney(potCents),
                ),
              ),
              Expanded(
                child: HeroStat(label: 'Cycles', value: '$cycles'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(color: Colors.white.withValues(alpha: 0.16), height: 1),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: HeroStat(
                  label: 'Members / shares',
                  value: '$selectedMembers / ${_trim(totalShares)}',
                ),
              ),
              Expanded(
                child: HeroStat(
                  label: 'Finish',
                  value: cycles <= 0 ? '—' : formatShortDate(end),
                ),
              ),
            ],
          ),
          if (amountCents > 0 && selectedMembers > 0) ...<Widget>[
            const SizedBox(height: 12),
            LocalizedText(
              'Each full share pays ${formatMoney(amountCents)} per cycle. '
              'Half shares pay half that amount.',
              style: TextStyle(
                fontSize: 11.5,
                height: 1.4,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
        ],
      ),
    );
  }

  static String _trim(double value) =>
      value == value.roundToDouble() ? '${value.round()}' : '$value';
}
