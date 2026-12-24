import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/authentication/screens/registration_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('paused sign-ups close the form, not the way to Login', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var login = 0;
    Widget screen(RegistrationViewState state) => MaterialApp(
      theme: AppTheme.light,
      home: RegistrationScreen(state: state, onLogin: () => login++),
    );
    await tester.pumpWidget(screen(RegistrationViewState.ready));
    await tester.pumpAndSettle();
    await tester.pumpWidget(screen(RegistrationViewState.paused));
    await tester.pumpAndSettle();
    // The notice is scrolled into view on its own.
    expect(find.text('Sign-ups Paused').hitTestable(), findsOneWidget);
    for (final field in tester.widgetList<TextFormField>(
      find.byType(TextFormField),
    )) {
      expect(field.enabled, isFalse);
    }
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Create Account'),
          )
          .onPressed,
      isNull,
    );
    await tester.ensureVisible(find.text('Login'));
    await tester.tap(find.text('Login'));
    expect(login, 1);
  });

  testWidgets('Home waits for the first reports before saying there are none', (
    tester,
  ) async {
    final service = ReportCrudService.instance;
    addTearDown(service.clearSession);
    service.load.value = ReportsLoad.loading;
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenDashboardScreen()),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Report a Community Issue'), findsNothing);
    service.load.value = ReportsLoad.idle;
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Report a Community Issue'), findsOneWidget);
  });
}
