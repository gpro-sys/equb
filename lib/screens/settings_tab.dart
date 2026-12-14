/// Settings: ledger appearance, SMS sending, backups, and local data.
library;

import 'package:flutter/material.dart';

import '../app.dart';
import '../core/dates.dart';
import '../data/app_settings.dart';
import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../l10n/localized_text.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/app_snack.dart';
import '../widgets/finance_widgets.dart';

class SettingsTab extends StatefulWidget {
  const SettingsTab({super.key});

  @override
  State<SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<SettingsTab> {
  List<SimCard> _sims = <SimCard>[];
  bool _loadingSims = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadSims());
  }

  Future<void> _loadSims() async {
    final AppState state = AppScope.of(context);
    if (!state.native.isAndroid) return;
    setState(() => _loadingSims = true);
    try {
      final bool granted = await state.native.hasSmsPermission();
      final List<SimCard> sims = granted
          ? await state.native.listSims()
          : <SimCard>[];
      if (!mounted) return;
      setState(() {
        _sims = sims;
        _loadingSims = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sims = <SimCard>[];
        _loadingSims = false;
      });
    }
  }

  void _toast(String message) {
    showAppSnack(context, LocalizedText(message));
  }

  Future<void> _setDirectSms(AppState state, bool value) async {
    if (!value) {
      await state.updateSettings(state.settings.copyWith(useDirectSms: false));
      return;
    }
    if (!state.native.isAndroid) {
      _toast('Direct SMS is available in the Android app.');
      return;
    }
    final bool granted = await state.native.requestSmsPermission();
    if (!granted) {
      _toast('SMS permission was not granted. You can still use the SMS app.');
      return;
    }
    await state.updateSettings(state.settings.copyWith(useDirectSms: true));
    await _loadSims();
  }

  Future<void> _requestPermissions(AppState state) async {
    if (!state.native.isAndroid) {
      _toast('Android permissions are managed by the system.');
      return;
    }
    final bool granted = await state.native.requestInitialPermissions();
    await state.updateSettings(
      state.settings.copyWith(permissionsRequested: true),
    );
    if (!mounted) return;
    _toast(
      granted
          ? 'Permissions updated.'
          : 'Some permissions were not granted. You can still use the SMS '
                'composer and import contacts manually.',
    );
  }

  Future<void> _exportBackup(AppState state) async {
    if (!state.native.isAndroid) {
      _toast('Backups use the Android file picker.');
      return;
    }
    try {
      final String json = await state.exportBackupJson();
      final String date = DateTime.now()
          .toIso8601String()
          .substring(0, 10)
          .replaceAll('-', '');
      final String? uri = await state.native.exportTextFile(
        fileName: 'equb-backup-$date.json',
        mimeType: 'application/json',
        content: json,
      );
      if (!mounted || uri == null) return;
      _toast('Backup saved to your chosen folder.');
    } catch (error) {
      if (!mounted) return;
      _toast('Could not export backup: $error');
    }
  }

  Future<void> _restoreBackup(AppState state) async {
    if (!state.native.isAndroid) {
      _toast('Restoring a backup uses the Android file picker.');
      return;
    }
    try {
      final String? text = await state.native.importTextFile();
      if (text == null || !mounted) return;
      final bool? confirm = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => AlertDialog(
          title: const LocalizedText('Replace this ledger?'),
          content: const LocalizedText(
            'Restoring a backup replaces every Equb, member, payment, payout '
            'and template on this device with the contents of the file. Your '
            'current ledger cannot be recovered afterwards.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const LocalizedText('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppTheme.clay),
              onPressed: () => Navigator.pop(context, true),
              child: const LocalizedText('Restore backup'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      await state.restoreBackup(text);
      if (!mounted) return;
      _toast(
        'Backup restored · ${state.groups.length} '
        '${state.groups.length == 1 ? 'Equb' : 'Equbs'}, '
        '${state.members.length} members.',
      );
    } on BackupException catch (error) {
      if (!mounted) return;
      _toast(error.message);
    } catch (error) {
      if (!mounted) return;
      _toast('Could not restore backup: $error');
    }
  }

  Future<void> _exportCsv(AppState state) async {
    if (!state.native.isAndroid) {
      _toast('CSV statements use the Android file picker.');
      return;
    }
    if (state.groups.isEmpty) {
      _toast('Create an Equb first.');
      return;
    }
    final EqubGroup? group = await showDialog<EqubGroup>(
      context: context,
      builder: (BuildContext context) => SimpleDialog(
        title: const LocalizedText('Export which Equb?'),
        children: <Widget>[
          for (final EqubGroup group in state.groups)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, group),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: <Widget>[
                    const Icon(Icons.savings_outlined, size: 18),
                    const SizedBox(width: 10),
                    Expanded(
                      child: LocalizedText(
                        group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (group == null || !mounted) return;
    try {
      final String safeName = group.name
          .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      final String? uri = await state.native.exportTextFile(
        fileName:
            'equb-${safeName.isEmpty ? 'statement' : safeName}-'
            '${DateTime.now().millisecondsSinceEpoch}.csv',
        mimeType: 'text/csv',
        content: state.buildGroupCsv(group),
      );
      if (!mounted || uri == null) return;
      _toast('Statement saved.');
    } catch (error) {
      if (!mounted) return;
      _toast('Could not export statement: $error');
    }
  }

  Future<void> _erase(AppState state) async {
    final bool? confirm = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const LocalizedText('Erase this ledger?'),
        content: const LocalizedText(
          'All Equbs, members, payments, payouts and message history will be '
          'permanently deleted from this device. Export a backup first if you '
          'may need the records.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const LocalizedText('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.clay),
            onPressed: () => Navigator.pop(context, true),
            child: const LocalizedText('Erase everything'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    await state.eraseLedger();
    if (!mounted) return;
    _toast('Ledger erased. Default SMS templates were kept.');
  }

  @override
  Widget build(BuildContext context) {
    final AppState state = AppScope.of(context);
    final AppSettings settings = state.settings;
    final int simValue =
        _sims.any(
          (SimCard sim) => sim.subscriptionId == settings.simSubscriptionId,
        )
        ? settings.simSubscriptionId
        : -1;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
      children: <Widget>[
        SectionHeader(title: 'Appearance'),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const LocalizedText(
                  'Theme',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    segments: const <ButtonSegment<String>>[
                      ButtonSegment<String>(
                        value: 'system',
                        label: LocalizedText('System'),
                        icon: Icon(Icons.brightness_auto_outlined, size: 16),
                      ),
                      ButtonSegment<String>(
                        value: 'light',
                        label: LocalizedText('Light'),
                        icon: Icon(Icons.light_mode_outlined, size: 16),
                      ),
                      ButtonSegment<String>(
                        value: 'dark',
                        label: LocalizedText('Dark'),
                        icon: Icon(Icons.dark_mode_outlined, size: 16),
                      ),
                    ],
                    selected: <String>{settings.themeMode},
                    onSelectionChanged: (Set<String> value) =>
                        state.updateSettings(
                          settings.copyWith(themeMode: value.first),
                        ),
                  ),
                ),
                const SizedBox(height: 14),
                DropdownButtonFormField<String>(
                  initialValue: settings.appLanguage,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.tr('App language'),
                    isDense: true,
                    prefixIcon: const Icon(Icons.translate_rounded, size: 20),
                  ),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(
                      value: 'en',
                      child: LocalizedText('English'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'am',
                      child: LocalizedText('አማርኛ · Amharic'),
                    ),
                    DropdownMenuItem<String>(
                      value: 'ti',
                      child: LocalizedText('ትግርኛ · Tigrinya'),
                    ),
                  ],
                  onChanged: (String? value) {
                    if (value == null) return;
                    state.updateSettings(settings.copyWith(appLanguage: value));
                  },
                ),
                const SizedBox(height: 16),
                const LocalizedText(
                  'Calendar',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<String>(
                    segments: const <ButtonSegment<String>>[
                      ButtonSegment<String>(
                        value: 'ethiopian',
                        label: LocalizedText('Ethiopian'),
                      ),
                      ButtonSegment<String>(
                        value: 'gregorian',
                        label: LocalizedText('Gregorian'),
                      ),
                    ],
                    selected: <String>{settings.calendar},
                    onSelectionChanged: (Set<String> value) =>
                        state.updateSettings(
                          settings.copyWith(calendar: value.first),
                        ),
                  ),
                ),
                const SizedBox(height: 8),
                LocalizedText(
                  'Dates appear as ${formatDualDate(DateTime.now())}.',
                  style: TextStyle(
                    fontSize: 11.5,
                    height: 1.4,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        SectionHeader(title: 'Messages'),
        Card(
          child: Column(
            children: <Widget>[
              SwitchListTile(
                value: settings.useDirectSms,
                onChanged: (bool value) => _setDirectSms(state, value),
                secondary: const Icon(Icons.send_rounded),
                title: const LocalizedText('Send directly from the app'),
                subtitle: const LocalizedText(
                  'Uses your SIM in the background with a short pause between '
                  'messages. Carrier charges may apply. Turn off to open each '
                  'message in your SMS app instead.',
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                value: settings.autoReceipt,
                onChanged: (bool value) =>
                    state.updateSettings(settings.copyWith(autoReceipt: value)),
                secondary: const Icon(Icons.receipt_long_outlined),
                title: const LocalizedText('Receipt prompt after payment'),
                subtitle: const LocalizedText(
                  'Offer to send a receipt whenever you mark a contribution '
                  'as paid. Off by default.',
                ),
              ),
              const Divider(height: 1),
              SwitchListTile(
                value: settings.autoMarkPayout,
                onChanged: (bool value) => state.updateSettings(
                  settings.copyWith(autoMarkPayout: value),
                ),
                secondary: const Icon(Icons.price_check_rounded),
                title: const LocalizedText('Mark payout paid on draw'),
                subtitle: const LocalizedText(
                  'When off, a drawn payout stays pending until you confirm the '
                  'hand-over on the cycle screen.',
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: DropdownButtonFormField<int>(
                  initialValue: settings.smsThrottleMs,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.tr('Pause between SMS'),
                    isDense: true,
                  ),
                  items: const <DropdownMenuItem<int>>[
                    DropdownMenuItem<int>(
                      value: 1000,
                      child: LocalizedText('1 second'),
                    ),
                    DropdownMenuItem<int>(
                      value: 2000,
                      child: LocalizedText('2 seconds'),
                    ),
                    DropdownMenuItem<int>(
                      value: 3000,
                      child: LocalizedText('3 seconds'),
                    ),
                    DropdownMenuItem<int>(
                      value: 5000,
                      child: LocalizedText('5 seconds'),
                    ),
                  ],
                  onChanged: (int? value) {
                    if (value == null) return;
                    state.updateSettings(
                      settings.copyWith(smsThrottleMs: value),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _sims.isEmpty
                          ? LocalizedText(
                              _loadingSims
                                  ? 'Looking for SIM cards…'
                                  : 'SIM cards appear after SMS permission is '
                                        'granted.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            )
                          : DropdownButtonFormField<int>(
                              initialValue: simValue,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: context.tr('Sending SIM'),
                                isDense: true,
                              ),
                              items: <DropdownMenuItem<int>>[
                                const DropdownMenuItem<int>(
                                  value: -1,
                                  child: LocalizedText('Default SIM'),
                                ),
                                for (final SimCard sim in _sims)
                                  DropdownMenuItem<int>(
                                    value: sim.subscriptionId,
                                    child: LocalizedText(
                                      '${sim.label}'
                                      '${sim.number.isEmpty ? '' : ' · ${sim.number}'}',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                              ],
                              onChanged: (int? value) {
                                if (value == null) return;
                                state.updateSettings(
                                  settings.copyWith(simSubscriptionId: value),
                                );
                              },
                            ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: context.tr('Refresh SIM cards'),
                      onPressed: _loadingSims ? null : _loadSims,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionHeader(title: 'App permissions'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.verified_user_outlined),
            title: const LocalizedText('SMS, phone and contacts access'),
            subtitle: const LocalizedText(
              'Equb asks on first launch. Review the permissions here if you '
              'skipped or denied them.',
            ),
            trailing: TextButton(
              onPressed: () => _requestPermissions(state),
              child: const LocalizedText('Review'),
            ),
            onTap: () => _requestPermissions(state),
          ),
        ),
        const SizedBox(height: 18),
        SectionHeader(title: 'Backup & export'),
        Card(
          child: Column(
            children: <Widget>[
              ListTile(
                leading: const Icon(Icons.cloud_download_outlined),
                title: const LocalizedText('Export a backup'),
                subtitle: const LocalizedText(
                  'One JSON file with every Equb, payment, payout and template.',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _exportBackup(state),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.settings_backup_restore_rounded),
                title: const LocalizedText('Restore a backup'),
                subtitle: const LocalizedText(
                  'Replaces the local ledger with a previously exported file.',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _restoreBackup(state),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.table_view_outlined),
                title: const LocalizedText('Export an Equb statement'),
                subtitle: const LocalizedText(
                  'A CSV sheet with contributions, payouts and balances.',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _exportCsv(state),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        SectionHeader(title: 'Privacy & data'),
        InfoBanner(
          icon: Icons.lock_outline_rounded,
          title: 'Everything stays on this phone',
          message:
              'Equb has no account and no server. Members, payments and '
              'messages live in the local database until you export or erase '
              'them.',
          tone: PillTone.paid,
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(
              Icons.delete_forever_outlined,
              color: AppTheme.clay,
            ),
            title: const LocalizedText(
              'Erase this ledger',
              style: TextStyle(color: AppTheme.clay),
            ),
            subtitle: const LocalizedText(
              'Delete local records but keep the app and its templates.',
            ),
            onTap: () => _erase(state),
          ),
        ),
        const SizedBox(height: 18),
        SectionHeader(title: 'About this app'),
        Card(
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(
                        'assets/images/equb_app_icon_256.png',
                        width: 56,
                        height: 56,
                        filterQuality: FilterQuality.medium,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const LocalizedText(
                            'Equb Ledger',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 3),
                          LocalizedText(
                            'Version 1.0.0 · ETB',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          LocalizedText(
                            'Equb ledger for Ethiopian savings groups.',
                            style: TextStyle(
                              fontSize: 11.5,
                              height: 1.4,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 14),
                          LocalizedText(
                            'Developed by CHURA LABS',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: Theme.of(
                                context,
                              ).colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
