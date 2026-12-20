/// Equb Ledger entry point.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_database.dart';
import 'data/app_settings.dart';
import 'l10n/app_localizations.dart';
import 'l10n/localized_text.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final AppDatabase database = await AppDatabase.open();
    final AppSettings settings = await SettingsService.load();
    final AppState state = AppState(database: database, settings: settings);
    await state.load();
    runApp(EqubApp(state: state));
    if (state.native.isAndroid && !settings.permissionsRequested) {
      unawaited(_requestInitialPermissions(state));
    }
  } catch (error) {
    String language = AppSettings.defaults.appLanguage;
    try {
      language = (await SettingsService.load()).appLanguage;
    } catch (_) {
      // Settings may be what failed; fall back to the default language.
    }
    runApp(_StartupFailure(message: '$error', language: language));
  }
}

/// Asks for the Android permissions the app can use once, on first launch.
/// The result is remembered so later launches do not nag the organiser.
Future<void> _requestInitialPermissions(AppState state) async {
  try {
    await state.native.requestInitialPermissions();
    await state.updateSettings(
      state.settings.copyWith(permissionsRequested: true),
    );
  } catch (error) {
    debugPrint('Could not request Android permissions: $error');
  }
}

class _StartupFailure extends StatelessWidget {
  const _StartupFailure({required this.message, required this.language});

  final String message;
  final String language;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: Locale(language),
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        FallbackMaterialLocalizations(),
        FallbackWidgetsLocalizations(),
        FallbackCupertinoLocalizations(),
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.error_outline_rounded, size: 48),
                const SizedBox(height: 16),
                const LocalizedText(
                  'Equb could not open its local ledger.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                LocalizedText(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
