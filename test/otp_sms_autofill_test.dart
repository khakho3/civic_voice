import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/screens/otp_verification_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host({
  required Future<String?> Function() listener,
  required Future<bool> Function(String) onVerify,
}) => MaterialApp(
  theme: AppTheme.light,
  home: OtpVerificationScreen(
    phoneNumber: '0240000000',
    purpose: OtpPurpose.values.first,
    expiresAt: DateTime.now().add(const Duration(minutes: 10)),
    onVerify: onVerify,
    smsCodeListener: listener,
    stopSmsCodeListener: () async {},
  ),
);

void main() {
  testWidgets('a code read from the SMS is filled in and verified', (
    tester,
  ) async {
    final verified = <String>[];
    await tester.pumpWidget(
      _host(
        listener: () async => '654321',
        onVerify: (code) async {
          verified.add(code);
          return true;
        },
      ),
    );
    await tester.pump();
    await tester.pump();
    expect(verified, ['654321']);
    expect(find.text('654321'), findsOneWidget);
  });

  testWidgets('typing still works; four digits are not enough', (tester) async {
    final verified = <String>[];
    await tester.pumpWidget(
      _host(
        listener: () async => null,
        onVerify: (code) async {
          verified.add(code);
          return true;
        },
      ),
    );
    await tester.pump();
    await tester.enterText(find.byType(TextField), '1234');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(verified, isEmpty);
    await tester.enterText(find.byType(TextField), '12345678');
    expect(find.text('123456'), findsOneWidget);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.autofillHints, contains(AutofillHints.oneTimeCode));
  });
}
