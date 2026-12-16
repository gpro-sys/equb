import 'package:equb/widgets/app_snack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host() {
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (BuildContext context) => TextButton(
          onPressed: () => showAppSnack(
            context,
            const Text('Saved'),
            action: SnackBarAction(label: 'Undo', onPressed: () {}),
          ),
          child: const Text('show'),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('snackbars with an action still dismiss on their own', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(_host());

    await tester.tap(find.text('show'));
    // Let the entrance animation finish so the dismiss timer is scheduled.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Saved'), findsOneWidget);

    // The default toast duration is 2.6s; the timer only starts once the
    // snackbar has fully animated in.
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
  });
}
