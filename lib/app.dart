/// App shell and theme wiring.
library;

import 'package:flutter/material.dart';

import 'l10n/app_localizations.dart';
import 'screens/home_screen.dart';
import 'state/app_state.dart';
import 'theme/app_theme.dart';

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) {
    final AppScope? scope = context
        .dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope was not found above this context.');
    return scope!.notifier!;
  }
}

class EqubApp extends StatelessWidget {
  const EqubApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: state,
      child: _AppShell(state: state),
    );
  }
}

/// Rebuilds [MaterialApp] only when the theme mode or language changes.
///
/// Every other ledger update (payments, draws, members) reaches the widgets
/// through [AppScope], so the app shell — and the theme animation it owns —
/// stays untouched while the user is working.
class _AppShell extends StatefulWidget {
  const _AppShell({required this.state});

  final AppState state;

  @override
  State<_AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<_AppShell> {
  late String _themeMode;
  late String _language;

  @override
  void initState() {
    super.initState();
    _readSettings();
    widget.state.addListener(_handleStateChange);
  }

  @override
  void didUpdateWidget(_AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) {
      oldWidget.state.removeListener(_handleStateChange);
      widget.state.addListener(_handleStateChange);
      _readSettings();
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_handleStateChange);
    super.dispose();
  }

  void _readSettings() {
    _themeMode = widget.state.settings.themeMode;
    _language = widget.state.settings.appLanguage;
  }

  void _handleStateChange() {
    final settings = widget.state.settings;
    if (settings.themeMode == _themeMode && settings.appLanguage == _language) {
      return;
    }
    setState(_readSettings);
  }

  ThemeMode get _mode => switch (_themeMode) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      onGenerateTitle: (BuildContext context) => context.tr('Equb Ledger'),
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: _mode,
      // A short cross-fade; cached ThemeData keeps unrelated rebuilds from
      // restarting it.
      themeAnimationDuration: const Duration(milliseconds: 140),
      locale: Locale(_language),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        FallbackMaterialLocalizations(),
        FallbackWidgetsLocalizations(),
        FallbackCupertinoLocalizations(),
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: const HomeScreen(),
    );
  }
}
