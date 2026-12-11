/// Equb Ledger entry point.
library;

import 'package:flutter/material.dart';

import 'app.dart';
import 'data/app_database.dart';
import 'data/app_settings.dart';
import 'state/app_state.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final AppDatabase database = await AppDatabase.open();
    final AppSettings settings = await SettingsService.load();
    final AppState state = AppState(database: database, settings: settings);
    await state.load();
    runApp(EqubApp(state: state));
  } catch (error) {
    runApp(_StartupFailure(message: '$error'));
  }
}

class _StartupFailure extends StatelessWidget {
  const _StartupFailure({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Icon(Icons.error_outline_rounded, size: 48),
                const SizedBox(height: 16),
                const Text(
                  'Equb could not open its local ledger.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Text(message, textAlign: TextAlign.center),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
