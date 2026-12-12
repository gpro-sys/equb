import 'package:equb/app.dart';
import 'package:equb/data/app_database.dart';
import 'package:equb/data/app_settings.dart';
import 'package:equb/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppDatabase database;
  late AppState state;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    sqfliteFfiInit();
    database = await AppDatabase.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    state = AppState(database: database, settings: AppSettings.defaults);
    await state.load();
  });

  tearDown(() async {
    await database.close();
  });

  testWidgets('language switch repaints immediately', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(EqubApp(state: state));
    await tester.pump();

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('English').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('አማርኛ · Amharic').last);

    // One frame is enough: settings are applied before the disk write.
    await tester.pump();
    expect(state.settings.appLanguage, 'am');
    expect(find.text('ቅንብሮች', findRichText: true), findsWidgets);
    expect(find.text('እቁቦች', findRichText: true), findsWidgets);
  });

  testWidgets('theme switch applies after the short cross-fade', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(EqubApp(state: state));
    await tester.pump();

    await tester.tap(find.text('Settings').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));

    await tester.pump();
    expect(state.settings.themeMode, 'dark');
    await tester.pump(const Duration(milliseconds: 200));

    final BuildContext context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).brightness, Brightness.dark);
  });
}
