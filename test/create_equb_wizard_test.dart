import 'package:equb/app.dart';
import 'package:equb/data/app_database.dart';
import 'package:equb/data/app_settings.dart';
import 'package:equb/data/models.dart';
import 'package:equb/screens/create_equb_screen.dart';
import 'package:equb/screens/equb_detail_screen.dart';
import 'package:equb/services/native_bridge.dart';
import 'package:equb/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeContactsNative extends NativeBridge {
  _FakeContactsNative({this.contacts = const <ContactRecord>[]});

  final List<ContactRecord> contacts;

  @override
  bool get isAndroid => true;

  @override
  Future<bool> hasContactsPermission() async => true;

  @override
  Future<bool> requestContactsPermission() async => true;

  @override
  Future<List<ContactRecord>> listContacts() async => contacts;
}

void main() {
  late AppDatabase database;
  late AppState state;

  setUp(() async {
    sqfliteFfiInit();
    database = await AppDatabase.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    state = AppState(
      database: database,
      settings: AppSettings.defaults,
      native: _FakeContactsNative(
        contacts: const <ContactRecord>[
          ContactRecord(
            id: '1',
            name: 'Abebe Bikila',
            phones: <String>['0911223344'],
          ),
          ContactRecord(
            id: '2',
            name: 'Kebede Michael',
            phones: <String>['0922334455'],
          ),
        ],
      ),
    );
    await state.load();
  });

  tearDown(() async {
    state.dispose();
    await database.close();
  });

  Future<void> openWizard(WidgetTester tester) async {
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: const MaterialApp(home: CreateEqubScreen()),
      ),
    );
    await tester.pump();
  }

  testWidgets('validates step 1 before advancing to members', (
    WidgetTester tester,
  ) async {
    await openWizard(tester);

    expect(find.text('The basics'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pump();

    expect(find.text('Give this Equb a name.'), findsOneWidget);
    expect(find.text('Enter a valid contribution amount.'), findsOneWidget);
    expect(find.text('The basics'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Merkato Equb');
    await tester.enterText(find.byType(TextField).at(1), '1000');

    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Add members first'), findsOneWidget);
    expect(find.text('Import contacts'), findsOneWidget);
    expect(find.text('Add a member'), findsOneWidget);
  });

  testWidgets(
    'imports contacts when empty, auto-selects them, reviews, and creates Equb',
    (WidgetTester tester) async {
      await openWizard(tester);

      await tester.enterText(find.byType(TextField).at(0), 'Merkato Equb');
      await tester.enterText(find.byType(TextField).at(1), '1000');
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Empty state offers Import contacts.
      await tester.ensureVisible(find.text('Import contacts'));
      await tester.tap(find.text('Import contacts'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();

      expect(find.text('Abebe Bikila'), findsOneWidget);

      await tester.tap(find.text('Abebe Bikila'));
      await tester.tap(find.text('Kebede Michael'));
      await tester.pump();

      await tester.tap(find.text('Import 2 contacts'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pumpAndSettle();

      // Both imported members are saved and auto-selected.
      expect(state.members, hasLength(2));
      expect(find.text('2 selected'), findsOneWidget);
      expect(find.text('2 members · 2 shares'), findsOneWidget);

      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Step 3: Review.
      expect(find.text('YOUR PLAN'), findsOneWidget);
      expect(find.text('Merkato Equb'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Kebede Michael'),
        150,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Abebe Bikila'), findsOneWidget);
      expect(find.text('Kebede Michael'), findsOneWidget);
      expect(find.text('Create Equb'), findsOneWidget);

      // Going Back keeps selections.
      await tester.tap(find.text('Back'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('2 selected'), findsOneWidget);

      // Return to Review and create.
      await tester.tap(find.text('Next'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Create Equb'));
      await tester.pump();
      await tester.runAsync(() async {
        for (int i = 0; i < 20 && state.groups.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 25));
        }
      });
      await tester.pumpAndSettle();

      expect(state.groups, hasLength(1));
      expect(state.groups.single.name, 'Merkato Equb');
      expect(state.groups.single.totalCycles, 2);
      expect(state.membershipsFor(state.groups.single.id), hasLength(2));
      expect(find.byType(EqubDetailScreen), findsOneWidget);
    },
  );

  testWidgets('validates share count and half-share pairing in step 2', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      await state.addMember(fullName: 'Abebe', phone: '0911111111');
      await state.addMember(fullName: 'Kebede', phone: '0922222222');
      await state.addMember(fullName: 'Almaz', phone: '0933333333');
    });

    await openWizard(tester);

    await tester.enterText(find.byType(TextField).at(0), 'Bole Equb');
    await tester.enterText(find.byType(TextField).at(1), '500');
    await tester.tap(find.text('Next'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // None selected yet.
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('Select the members who will join.'), findsOneWidget);

    // Only one full share selected.
    await tester.tap(find.text('Abebe'));
    await tester.pump();
    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(find.text('Select at least two full shares.'), findsOneWidget);

    // Two full shares plus an unpaired half share -> pairing error.
    await tester.tap(find.text('Kebede'));
    await tester.tap(find.text('Almaz'));
    await tester.pump();
    await tester.tap(find.text('Full · 1').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Half · ½').last);
    await tester.pump();

    await tester.tap(find.text('Next'));
    await tester.pump();
    expect(
      find.text(
        'Half-share members must be added in pairs so every cycle forms a full pot.',
      ),
      findsOneWidget,
    );
  });
}
