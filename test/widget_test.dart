import 'package:equb/app.dart';
import 'package:equb/data/app_database.dart';
import 'package:equb/data/app_settings.dart';
import 'package:equb/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  late AppDatabase database;
  late AppState state;

  setUp(() async {
    sqfliteFfiInit();
    database = await AppDatabase.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    state = AppState(database: database, settings: AppSettings.defaults);
    await state.load();
  });

  tearDown(() async {
    state.dispose();
    await database.close();
  });

  testWidgets('opens the empty ledger and switches tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(EqubApp(state: state));
    await tester.pump();

    expect(find.text('Equb Ledger'), findsOneWidget);
    expect(find.text('Your Equbs'), findsOneWidget);
    expect(find.text('Start your first Equb'), findsOneWidget);
    expect(find.text('New Equb'), findsOneWidget);

    await tester.tap(find.text('Members').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('0 members'), findsOneWidget);
    expect(find.text('Add member'), findsOneWidget);

    await tester.tap(find.text('Settings').last);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Appearance'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Erase this ledger'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Erase this ledger'), findsOneWidget);
  });
}
