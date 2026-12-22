import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/sign_out_other_devices_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _pump(WidgetTester tester, Future<bool> Function() onSignOut) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: [SignOutOtherDevicesSection(onSignOut: onSignOut)],
          ),
        ),
      ),
    );

void main() {
  testWidgets('plain confirmation, then only this device stays signed in', (
    tester,
  ) async {
    var calls = 0;
    await _pump(tester, () async {
      calls++;
      return true;
    });
    expect(find.text('Security'), findsOneWidget);
    expect(
      find.text('Signs you out everywhere except this device.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Sign out other devices'));
    await tester.pumpAndSettle();
    expect(find.text('Sign out other devices?'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(
      find.text('Done. Only this device is signed in now.'),
      findsOneWidget,
    );
  });

  testWidgets('Cancel does nothing; a failure says to try again', (
    tester,
  ) async {
    var calls = 0;
    await _pump(tester, () async {
      calls++;
      throw StateError('offline');
    });
    await tester.tap(find.text('Sign out other devices'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    await tester.tap(find.text('Sign out other devices'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sign out'));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(
      find.text('Other devices could not be signed out. Try again.'),
      findsOneWidget,
    );
  });
}
