import 'dart:convert';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/screens/admin_system_settings_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/features/authentication/screens/change_password_screen.dart';
import 'package:civic_voice/features/authentication/screens/forgot_password_screen.dart';
import 'package:civic_voice/features/authentication/screens/otp_verification_screen.dart';
import 'package:civic_voice/features/authentication/screens/registration_screen.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/auth_failure_message.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _settings = {
  'sessionTimeout': '30 minutes',
  'auditLogging': true,
  'allowNewAccountCreation': true,
  'maintenanceMode': false,
  'maintenanceMessage': null,
};
const _numberLimit =
    'This number has had its 5 codes for today. Try again after midnight.';
const _limited = ApiException(
  statusCode: 429,
  code: 'SMS_NUMBER_LIMIT',
  message: _numberLimit,
);

Widget _app(Widget child) => MaterialApp(theme: AppTheme.light, home: child);

void main() {
  late MaintenanceStatusService original;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    original = MaintenanceStatusService.instance;
    MaintenanceStatusService.instance = MaintenanceStatusService(
      readStatus: () async => {'maintenanceMode': false},
    );
  });
  tearDown(() => MaintenanceStatusService.instance = original);

  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  group('why no code was sent', () {
    for (final (status, code, title, message) in [
      (429, 'SMS_NUMBER_LIMIT', 'Daily Limit Reached', _numberLimit),
      (
        429,
        'SMS_DAY_LIMIT',
        'Daily Limit Reached',
        'No more codes can be sent today. Try again after midnight.',
      ),
      (
        429,
        'SMS_NETWORK_LIMIT',
        'Please Wait',
        'Too many codes were requested from your network. Try again in an hour.',
      ),
      (
        503,
        'SMS_CODES_OFF',
        'Codes Paused',
        'SMS codes are paused for now. Try again later.',
      ),
    ]) {
      test('$code keeps the words the API sent', () async {
        Object? caught;
        await http.runWithClient(
          () async {
            try {
              await ApiClient.instance.sendForgotPasswordOtp('0240000001');
            } catch (error) {
              caught = error;
            }
          },
          () => MockClient(
            (_) async => http.Response(
              jsonEncode({'error': message, 'code': code}),
              status,
            ),
          ),
        );
        const tone = AuthFailureTone.warning;
        final notice = (title: title, message: message, tone: tone);
        expect(codeRefusal(caught!), notice);
        expect(codeRequestFailure(caught!), notice);
        expect(authFailureMessage(caught!), message);
      });
    }

    test('another 429 keeps the general words', () {
      const error = ApiException(statusCode: 429, message: 'Slow down');
      expect(codeRefusal(error), isNull);
      expect(codeRequestFailure(error).title, 'Please Wait');
    });

    testWidgets('sign-up and forgot password show it as a warning', (
      tester,
    ) async {
      phone(tester);
      for (final screen in [
        RegistrationScreen(
          state: RegistrationViewState.error,
          codeNotice: codeRefusal(_limited),
        ),
        ForgotPasswordScreen(
          state: ForgotPasswordViewState.recoveryError,
          codeNotice: codeRefusal(_limited),
        ),
      ]) {
        await tester.pumpWidget(_app(screen));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Daily Limit Reached'), findsOneWidget);
        expect(find.text(_numberLimit), findsOneWidget);
      }
    });

    testWidgets('a refused resend shows it on the code page', (tester) async {
      phone(tester);
      await tester.pumpWidget(
        _app(
          OtpVerificationScreen(
            phoneNumber: '0240000001',
            purpose: OtpPurpose.registration,
            expiresAt: null,
            resendCooldownDuration: Duration.zero,
            smsCodeListener: () async => null,
            stopSmsCodeListener: () async {},
            onVerify: (_) async => true,
            onResend: () async => throw _limited,
          ),
        ),
      );
      await tester.tap(find.text('Resend Code'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Daily Limit Reached'), findsOneWidget);
      expect(find.text('Could Not Resend'), findsNothing);
      expect(find.text(_numberLimit), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('the daily limit behind the icon', () {
    test('comes from the status read', () async {
      Map<String, dynamic> body = {'maintenanceMode': false};
      final service = MaintenanceStatusService(readStatus: () async => body);
      await service.refresh();
      expect(service.codesPerDay.value, isNull);
      body = {
        'maintenanceMode': false,
        'smsCodes': {'perNumberPerDay': 4},
      };
      await service.refresh();
      expect(service.codesPerDay.value, 4);
    });

    testWidgets('sits beside each button that sends a code', (tester) async {
      phone(tester);
      MaintenanceStatusService.instance.codesPerDay.value = 4;
      for (final screen in [
        const ForgotPasswordScreen(),
        ChangePasswordScreen(onSaved: () async {}),
        OtpVerificationScreen(
          phoneNumber: '0240000001',
          purpose: OtpPurpose.registration,
          expiresAt: null,
          smsCodeListener: () async => null,
          stopSmsCodeListener: () async {},
          onVerify: (_) async => true,
          onResend: () async => null,
        ),
      ]) {
        await tester.pumpWidget(_app(screen));
        await tester.pump();
        expect(find.textContaining('codes a day'), findsNothing);
        await tester.tap(find.byTooltip('About Verification codes'));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(
          find.text(
            'Each phone number can get 4 codes a day. The count starts again at midnight.',
          ),
          findsOneWidget,
        );
        await tester.pumpWidget(const SizedBox());
      }
    });
  });

  group('System Settings', () {
    test('parse, stay hidden on an older API, and are sent back', () async {
      expect(SystemSettingsData.fromApi(_settings).smsSupported, isFalse);
      expect(
        () => SystemSettingsData.fromApi({
          ..._settings,
          'smsCodesEnabled': true,
          'smsDailyLimit': '2000',
        }),
        throwsFormatException,
      );
      var stored = <String, dynamic>{
        ..._settings,
        'smsCodesEnabled': true,
        'smsDailyLimit': 2000,
        'smsCodesToday': 312,
      };
      Map<String, dynamic>? sent;
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => stored,
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent = fields;
          return stored = {...stored, ...fields, 'smsCodesToday': 313};
        },
      );
      await directory.refresh();
      expect(directory.smsCodesToday.value, 312);
      final before = directory.settings.value;
      stored = {...stored, 'smsCodesToday': 320};
      await directory.refresh();
      expect(directory.smsCodesToday.value, 320);
      expect(directory.settings.value, before);
      await directory.save(
        before.copyWith(smsCodesEnabled: false, smsDailyLimit: 3000),
      );
      expect(sent, containsPair('smsCodesEnabled', false));
      expect(sent, containsPair('smsDailyLimit', 3000));
      expect(sent!.containsKey('smsCodesToday'), isFalse);
      expect(directory.smsCodesToday.value, 313);
      directory.invalidateAndClear();
      expect(directory.smsCodesToday.value, isNull);
    });

    testWidgets('turning codes off says what stops first', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final directory = AdminSystemSettingsDirectory.instance;
      directory.settings.value = SystemSettingsData.fromApi({
        ..._settings,
        'smsCodesEnabled': true,
        'smsDailyLimit': 2500,
      });
      directory.smsCodesToday.value = 1312;
      directory.hasLiveSnapshot = true;
      directory.state.value = AdminSystemSettingsDirectoryState.loaded;
      addTearDown(directory.invalidateAndClear);
      await tester.pumpWidget(_app(const AdminSystemSettingsScreen()));
      await tester.pump();
      expect(find.text('1,312 of 2,500 sent today'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('settings-section-codes')));
      await tester.pump();
      expect(find.text('1,312 sent today.'), findsOneWidget);
      expect(find.text('2,500'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('sms-codes-switch')));
      await tester.pump();
      await tester.tap(find.text('Save Changes'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Turn off SMS codes?'), findsOneWidget);
      expect(
        find.textContaining(
          'Nobody can create an account, or reset or change a password',
        ),
        findsOneWidget,
      );
      expect(find.text('Turn off codes'), findsOneWidget);
    });
  });
}
