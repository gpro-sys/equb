import 'package:equb/app.dart';
import 'package:equb/data/app_database.dart';
import 'package:equb/data/app_settings.dart';
import 'package:equb/data/models.dart';
import 'package:equb/services/native_bridge.dart';
import 'package:equb/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _FakeNative extends NativeBridge {
  bool fail = false;
  int sends = 0;

  @override
  bool get isAndroid => true;

  @override
  Future<bool> hasSmsPermission() async => true;

  @override
  Future<bool> requestSmsPermission() async => true;

  @override
  Future<void> sendSms({
    required String address,
    required String body,
    int subscriptionId = -1,
  }) async {
    sends++;
    if (fail) {
      throw const NativeFailure('send_failed', 'No service');
    }
  }
}

void main() {
  late AppDatabase database;
  late _FakeNative native;
  late AppState state;

  setUp(() async {
    sqfliteFfiInit();
    database = await AppDatabase.open(
      path: inMemoryDatabasePath,
      factory: databaseFactoryFfi,
    );
    native = _FakeNative();
    state = AppState(
      database: database,
      settings: AppSettings.defaults.copyWith(smsThrottleMs: 1000),
      native: native,
    );
    await state.load();
  });

  tearDown(() async {
    state.dispose();
    await database.close();
  });

  Future<EqubGroup> createGroup(String name) async {
    final int base = state.members.length;
    final int firstId = await state.addMember(
      fullName: 'Abebe $base',
      phone: '09123456${base.toString().padLeft(2, '0')}',
    );
    final int secondId = await state.addMember(
      fullName: 'Kebede $base',
      phone: '09123456${(base + 1).toString().padLeft(2, '0')}',
    );
    final int groupId = await state.createGroup(
      name: name,
      amountCents: 100000,
      frequency: EqubFrequency.weekly,
      startDate: DateTime(2026, 1, 5),
      entries: <MemberShareInput>[
        MemberShareInput(memberId: firstId, share: 1),
        MemberShareInput(memberId: secondId, share: 1),
      ],
    );
    return state.groupById(groupId)!;
  }

  test('logs Equb context and updates a retried message in place', () async {
    final EqubGroup group = await createGroup('Merkato');
    final int id = await state.logSms(
      memberId: state.members.first.id,
      equbId: group.id,
      equbName: group.name,
      phone: '0912345678',
      body: 'Hello',
      kind: 'reminder',
      status: 'failed',
      error: 'No service',
    );
    expect(state.smsLogs, hasLength(1));
    expect(state.smsLogs.single.equbId, group.id);
    expect(state.smsLogs.single.equbName, 'Merkato');

    await state.updateSmsLog(id: id, status: 'sent');
    expect(state.smsLogs, hasLength(1));
    expect(state.smsLogs.single.id, id);
    expect(state.smsLogs.single.status, 'sent');
    expect(state.smsLogs.single.error, isNull);
  });

  testWidgets('Recent groups messages by Equb and shows status and retry', (
    WidgetTester tester,
  ) async {
    late EqubGroup group;
    await tester.runAsync(() async {
      group = await createGroup('Merkato');
      await state.logSms(
        memberId: state.members.first.id,
        equbId: group.id,
        equbName: group.name,
        phone: '0912345678',
        body: 'Payment reminder',
        kind: 'reminder',
        status: 'failed',
        error: 'No service',
      );
    });

    await tester.pumpWidget(EqubApp(state: state));
    await tester.pump();
    await tester.tap(find.text('Messages').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Recent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Merkato'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('No service'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Retry all failed (1)'), findsOneWidget);
    expect(find.text('Retry failed (1)'), findsOneWidget);
  });

  testWidgets('retrying a failed message updates its status', (
    WidgetTester tester,
  ) async {
    late EqubGroup group;
    await tester.runAsync(() async {
      group = await createGroup('Merkato');
      await state.logSms(
        memberId: state.members.first.id,
        equbId: group.id,
        equbName: group.name,
        phone: '0912345678',
        body: 'Payment reminder',
        kind: 'reminder',
        status: 'failed',
        error: 'No service',
      );
    });

    await tester.pumpWidget(EqubApp(state: state));
    await tester.pump();
    await tester.tap(find.text('Messages').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Recent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    await tester.tap(find.text('Retry'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(native.sends, 1);
    expect(state.smsLogs, hasLength(1));
    expect(state.smsLogs.single.status, 'sent');
    expect(state.smsLogs.single.error, isNull);
    expect(find.text('Sent'), findsOneWidget);
  });

  testWidgets('retry all failed sends only failed messages', (
    WidgetTester tester,
  ) async {
    await tester.runAsync(() async {
      final EqubGroup first = await createGroup('Merkato');
      final EqubGroup second = await createGroup('Bole');
      await state.logSms(
        equbId: first.id,
        equbName: first.name,
        phone: '0911111111',
        body: 'Failed one',
        kind: 'reminder',
        status: 'failed',
        error: 'No service',
      );
      await state.logSms(
        equbId: first.id,
        equbName: first.name,
        phone: '0912222222',
        body: 'Failed two',
        kind: 'reminder',
        status: 'failed',
        error: 'No service',
      );
      await state.logSms(
        equbId: second.id,
        equbName: second.name,
        phone: '0913333333',
        body: 'Already sent',
        kind: 'reminder',
        status: 'sent',
      );
    });

    await tester.pumpWidget(EqubApp(state: state));
    await tester.pump();
    await tester.tap(find.text('Messages').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Recent'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Merkato'), findsOneWidget);
    expect(find.text('Bole'), findsOneWidget);

    await tester.tap(find.text('Retry all failed (2)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(FilledButton, 'Retry all'));
    await tester.pump();
    for (int i = 0; i < 4; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump(const Duration(milliseconds: 600));
    }
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(native.sends, 2);
    expect(state.smsLogs, hasLength(3));
    expect(
      state.smsLogs.where((SmsLog log) => log.status == 'failed'),
      isEmpty,
    );
  });
}
