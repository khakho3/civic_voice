import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/steady_keyboard.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/features/admin/screens/admin_dashboard_screen.dart';
import 'package:civic_voice/features/authentication/screens/forgot_password_screen.dart';
import 'package:civic_voice/features/authentication/screens/change_password_screen.dart';
import 'package:civic_voice/features/authentication/screens/bio_lock_screen.dart';
import 'package:civic_voice/features/authentication/screens/login_screen.dart';
import 'package:civic_voice/features/authentication/screens/otp_verification_screen.dart';
import 'package:civic_voice/features/authentication/screens/registration_screen.dart';
import 'package:civic_voice/features/authentication/screens/set_new_password_screen.dart';
import 'package:civic_voice/features/authentication/screens/test_role_selector_screen.dart';
import 'package:civic_voice/features/authentication/screens/welcome_screen.dart';
import 'package:civic_voice/features/authentication/widgets/auth_presentation.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/features/citizen/screens/location_picker_screen.dart';
import 'package:civic_voice/features/citizen/widgets/report_details_step.dart';
import 'package:civic_voice/features/citizen/screens/photo_upload_screen.dart';
import 'package:civic_voice/features/citizen/screens/review_report_screen.dart';
import 'package:civic_voice/main.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/models/ghana_assemblies_data.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/auth_transitions.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/widgets/busy_indicator.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize();
    await MockAuthService().initialize();
    await MockAuthService().clearUser();
    // Widget tests must never hit the real dev backend — point at an
    // address nothing listens on so the real network calls main.dart's
    // auth routes now make fail fast and deterministically, rather than
    // depending on whether civic_voice_api happens to be running on
    // whatever machine runs this test suite (it usually is).
    ApiClient.baseUrl = 'http://127.0.0.1:1';
  });

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
  }

  Future<void> openWelcomeScreen(WidgetTester tester) async {
    await tester.pumpWidget(
      const CivicVoiceApp(initialRoute: AppRoutes.welcome),
    );
    await tester.pump();

    expect(find.byType(WelcomeScreen), findsOneWidget);
  }

  Future<void> reachFinalSlide(WidgetTester tester) async {
    await openWelcomeScreen(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Skip'));
    await tester.pumpAndSettle();
    expect(find.text('Resolve.'), findsOneWidget);
  }

  testWidgets('cold start gates a signed-in user when app lock is enabled', (
    tester,
  ) async {
    await MockAuthService().selectRole(AppRole.citizen);
    await AppCacheService.instance.setBiometricLockEnabled(true);

    await tester.pumpWidget(const CivicVoiceApp());
    await tester.pump();

    expect(find.byType(BioLockScreen), findsOneWidget);
    expect(find.byType(CitizenDashboardScreen), findsNothing);
  });

  testWidgets('cold start skips app lock when the preference is disabled', (
    tester,
  ) async {
    await MockAuthService().selectRole(AppRole.citizen);
    await AppCacheService.instance.setBiometricLockEnabled(false);

    await tester.pumpWidget(const CivicVoiceApp());
    await tester.pump();

    expect(find.byType(BioLockScreen), findsNothing);
    expect(find.byType(CitizenDashboardScreen), findsOneWidget);
  });

  testWidgets(
    'fast startup releases directly to the first route before push setup finishes',
    (tester) async {
      await AppCacheService.instance.markOnboardingComplete();
      final restore = Completer<void>();
      final notifications = Completer<void>();
      var releases = 0;
      var notificationsStarted = false;
      await tester.pumpWidget(
        CivicVoiceApp.startup(
          restoreSession: (_) => restore.future,
          releaseLaunchFrame: () => releases++,
          configureNotifications: () {
            notificationsStarted = true;
            return notifications.future;
          },
        ),
      );
      expect(releases, 0);
      expect(notificationsStarted, isFalse);
      expect(find.byType(LoginScreen), findsNothing);

      restore.complete();
      await tester.pump();
      expect(releases, 1);
      expect(find.byType(LoginScreen), findsOneWidget);
      // The opening animation plays over the first route, then goes.
      await tester.pump(const Duration(milliseconds: 1));
      for (var i = 0; i < 70; i++) {
        await tester.pump(const Duration(milliseconds: 10));
      }
      expect(find.image(const AssetImage(AppAssets.splashIcon)), findsNothing);
      expect(notificationsStarted, isTrue);
      expect(notifications.isCompleted, isFalse);
      notifications.complete();
      await tester.pump(const Duration(seconds: 1));
      expect(releases, 1);
    },
  );

  testWidgets(
    'slow startup releases the launch mark while restore still gates app lock',
    (tester) async {
      await MockAuthService().selectRole(AppRole.citizen);
      await AppCacheService.instance.setBiometricLockEnabled(true);
      final restore = Completer<void>();
      var releases = 0;
      await tester.pumpWidget(
        CivicVoiceApp.startup(
          restoreSession: (_) => restore.future,
          releaseLaunchFrame: () => releases++,
          configureNotifications: () async {},
        ),
      );
      await tester.pump(const Duration(milliseconds: 599));
      expect(releases, 0);
      await tester.pump(const Duration(milliseconds: 1));
      expect(releases, 1);
      expect(
        find.image(const AssetImage(AppAssets.splashIcon)),
        findsOneWidget,
      );
      expect(find.text('Restoring your session…'), findsNothing);
      expect(find.byType(BioLockScreen), findsNothing);
      expect(find.byType(CitizenDashboardScreen), findsNothing);

      restore.complete();
      await tester.pumpAndSettle();
      expect(releases, 1);
      expect(find.byType(BioLockScreen), findsOneWidget);
      expect(find.byType(CitizenDashboardScreen), findsNothing);
    },
  );

  for (final photoCount in [1, 2]) {
    testWidgets(
      'cold launch restores active review with $photoCount saved photos',
      (tester) async {
        final directory = Directory.systemTemp.createTempSync(
          'citizen-resume-',
        );
        addTearDown(() => directory.deleteSync(recursive: true));
        final paths = <String>[];
        for (var index = 0; index < photoCount; index++) {
          final photo = File('${directory.path}/photo-$index.jpg');
          photo.writeAsBytesSync([0, 1]);
          paths.add(photo.path);
        }
        final cache = AppCacheService.instance;
        await cache.saveReportDraft(
          ReportDraft(
            title: 'Saved road issue',
            description: 'Evidence remains attached after a restart.',
            category: 'Roads & Transport',
            location: 'Synthetic location',
            community: 'Synthetic community',
            latitude: 5.61,
            longitude: -0.25,
            photoPaths: paths,
          ),
        );
        await cache.setActiveReportStep(ReportDraftStep.review);
        final restore = Completer<void>();
        await tester.pumpWidget(
          CivicVoiceApp.startup(
            restoreSession: (_) => restore.future,
            releaseLaunchFrame: () {},
            configureNotifications: () async {},
          ),
        );
        expect(find.byType(CreateReportScreen), findsNothing);

        await MockAuthService().selectRole(AppRole.citizen);
        restore.complete();
        await tester.pumpAndSettle();
        if (photoCount == 2) {
          final review = tester.widget<ReviewReportScreen>(
            find.byType(ReviewReportScreen),
          );
          expect(review.reportTitle, 'Saved road issue');
          expect(review.photos, hasLength(2));
          expect(cache.activeReportStep, ReportDraftStep.review);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        if (photoCount == 2) {
          expect(find.byType(ReportDetailsStep), findsOneWidget);
          expect(cache.activeReportStep, ReportDraftStep.details);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
          expect(find.byType(LocationPickerScreen), findsOneWidget);
          expect(cache.activeReportStep, ReportDraftStep.place);
          await tester.binding.handlePopRoute();
          await tester.pumpAndSettle();
        }
        expect(find.byType(PhotoUploadScreen), findsOneWidget);
        expect(cache.activeReportStep, ReportDraftStep.photos);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(CitizenDashboardScreen), findsOneWidget);
        expect(cache.activeReportStep, isNull);
        expect(cache.reportDraft?.title, 'Saved road issue');
      },
    );
  }

  testWidgets('Mock auth selector chooses Admin dashboard', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 2600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const CivicVoiceApp(initialRoute: AppRoutes.testRoleSelector),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TestRoleSelectorScreen), findsOneWidget);

    await tester.tap(find.text('Admin'));
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Continue'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(MockAuthService().getCurrentRole(), AppRole.systemAdministrator);
    expect(find.byType(AdminDashboardScreen), findsOneWidget);
  });

  testWidgets('Test Role Selector resets Admin Tier to Super Admin when System '
      'Administrator is freshly reselected after a different role', (
    WidgetTester tester,
  ) async {
    // Simulate a prior session that tested Admin tier for Kumasi — the
    // exact sticky-state scenario that silently hid Super-Admin-only
    // content (e.g. the health stats) the next time "Admin" was picked.
    await MockAuthService().selectRole(
      AppRole.systemAdministrator,
      adminTier: AdminTier.admin,
      region: Region.ashanti,
      assembly: assemblyNamed(Region.ashanti, 'Kumasi'),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: TestRoleSelectorScreen(onRoleSelected: (_) {}, onSkip: () {}),
      ),
    );
    await tester.pump();

    // Switch away to a different role, then back to Admin — a fresh
    // reselection, not a resumed session.
    await tester.tap(find.text('Citizen'));
    await tester.pump();
    await tester.tap(find.text('Admin'));
    await tester.pump();

    final tierGroup = tester.widget<RadioGroup<AdminTier>>(
      find.byType(RadioGroup<AdminTier>),
    );
    expect(tierGroup.groupValue, AdminTier.superAdmin);
  });

  testWidgets('Welcome Login link opens real Login screen', (
    WidgetTester tester,
  ) async {
    await reachFinalSlide(tester);

    await tapVisible(tester, find.text('Already have an account? Log in'));
    await tester.pumpAndSettle();

    expect(find.byType(LoginScreen), findsOneWidget);
    // find.byTooltip resolves to Flutter's internal tooltip widget, not
    // IconButton itself, so casting it directly can throw a bad-cast error
    // depending on the SDK's tooltip implementation — find the IconButton
    // by its icon instead, which is stable regardless of that internal.
    final backButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(AppIcons.back),
        matching: find.byType(IconButton),
      ),
    );
    expect(backButton.onPressed, isNotNull);
    await tester.tap(find.byTooltip('Go back'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Resolve.'), findsOneWidget);
  });

  testWidgets('Welcome to Registration flow', (WidgetTester tester) async {
    await reachFinalSlide(tester);

    await tapVisible(tester, find.widgetWithText(FilledButton, 'Get Started'));
    await tester.pumpAndSettle();

    expect(find.byType(RegistrationScreen), findsOneWidget);
    // find.byTooltip resolves to Flutter's internal tooltip widget, not
    // IconButton itself, so casting it directly can throw a bad-cast error
    // depending on the SDK's tooltip implementation — find the IconButton
    // by its icon instead, which is stable regardless of that internal.
    final backButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byIcon(AppIcons.back),
        matching: find.byType(IconButton),
      ),
    );
    expect(backButton.onPressed, isNotNull);
    await tester.tap(find.byTooltip('Go back'));
    await tester.pumpAndSettle();
    expect(find.byType(WelcomeScreen), findsOneWidget);
    expect(find.text('Resolve.'), findsOneWidget);
  });

  testWidgets('root Login and Registration routes omit the back button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();

    try {
      for (final route in [AppRoutes.login, AppRoutes.registration]) {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        await tester.pumpWidget(CivicVoiceApp(initialRoute: route));
        await tester.pump();

        // Verify every affordance is absent, including the control itself.
        final backButton = find.ancestor(
          of: find.byIcon(AppIcons.back),
          matching: find.byType(IconButton),
        );
        expect(
          route == AppRoutes.login
              ? find.byType(LoginScreen)
              : find.byType(RegistrationScreen),
          findsOneWidget,
        );
        expect(find.byTooltip('Go back'), findsNothing);
        expect(find.bySemanticsLabel('Go back'), findsNothing);
        expect(find.byIcon(AppIcons.back), findsNothing);
        expect(backButton, findsNothing);
        expect(tester.takeException(), isNull);
      }
    } finally {
      semantics.dispose();
    }
  });

  testWidgets(
    'root Login and Registration switching keeps back navigation absent',
    (tester) async {
      await tester.pumpWidget(
        const CivicVoiceApp(initialRoute: AppRoutes.login),
      );
      await tester.pump();

      await tapVisible(tester, find.widgetWithText(TextButton, 'Register'));
      await tester.pumpAndSettle();
      expect(find.byType(RegistrationScreen), findsOneWidget);
      expect(find.byTooltip('Go back'), findsNothing);

      await tapVisible(tester, find.widgetWithText(TextButton, 'Login'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byTooltip('Go back'), findsNothing);
    },
  );

  testWidgets(
    'Welcome-backed Login and Registration switching preserves active back',
    (tester) async {
      await reachFinalSlide(tester);
      await tapVisible(tester, find.text('Already have an account? Log in'));
      await tester.pumpAndSettle();

      await tapVisible(tester, find.widgetWithText(TextButton, 'Register'));
      await tester.pumpAndSettle();
      expect(find.byType(RegistrationScreen), findsOneWidget);
      expect(find.byTooltip('Go back'), findsOneWidget);

      await tapVisible(tester, find.widgetWithText(TextButton, 'Login'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byTooltip('Go back'), findsOneWidget);

      await tester.tap(find.byTooltip('Go back'));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomeScreen), findsOneWidget);
      expect(find.text('Resolve.'), findsOneWidget);
    },
  );

  testWidgets('Welcome guest flow attempts a real anonymous session and fails '
      'gracefully without a reachable backend/Firebase', (
    WidgetTester tester,
  ) async {
    // Continue as Guest now signs in with real Firebase Anonymous Auth
    // and syncs against the real backend (see main.dart's
    // _continueAsGuest) instead of a bare local navigation — reaching
    // the real Citizen Dashboard requires both, neither of which is
    // available in this widget test sandbox. What's verifiable here is
    // that a failure is handled cleanly (an error SnackBar, no crash,
    // no stuck loading state) rather than the flow silently breaking.
    await reachFinalSlide(tester);

    await tapVisible(
      tester,
      find.widgetWithText(TextButton, 'Continue as Guest'),
    );
    await tester.pumpAndSettle();

    expect(find.byType(CitizenDashboardScreen), findsNothing);
    expect(
      find.text('Could not continue as guest. Please try again.'),
      findsOneWidget,
    );
  });

  testWidgets('Guest cannot overtake an existing session transition', (
    tester,
  ) async {
    await reachFinalSlide(tester);
    final release = Completer<void>();
    final running = AuthTransitions.instance.run((_) => release.future);
    await tapVisible(
      tester,
      find.widgetWithText(TextButton, 'Continue as Guest'),
    );
    await tester.pump();
    expect(
      find.text('A session change is in progress. Please wait.'),
      findsOneWidget,
    );
    expect(find.byType(CitizenDashboardScreen), findsNothing);
    expect(AuthTransitions.instance.isBusy, isTrue);
    release.complete();
    await running;
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Continue as Guest says the session is starting until it is', (
    tester,
  ) async {
    final started = Completer<void>();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WelcomeScreen(
          initialPage: 2,
          onGetStarted: () {},
          onContinueAsGuest: () {
            taps++;
            return started.future;
          },
          onLogin: () {},
        ),
      ),
    );
    await tester.pump();
    await tapVisible(tester, find.text('Continue as Guest'));
    await tester.pump();
    final busy = find.widgetWithText(TextButton, 'Starting guest session…');
    expect(busy, findsOneWidget);
    expect(find.text('Continue as Guest'), findsNothing);
    await tester.tap(busy, warnIfMissed: false);
    expect(taps, 1);
    started.complete();
    await tester.pumpAndSettle();
    expect(find.text('Continue as Guest'), findsOneWidget);
  });

  testWidgets('completed onboarding opens directly on the action slide', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WelcomeScreen(
          initialPage: 2,
          onGetStarted: () {},
          onContinueAsGuest: () {},
          onLogin: () {},
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Resolve.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Get Started'), findsOneWidget);
  });

  testWidgets('onboarding has no Previous button on any slide', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WelcomeScreen(
          onGetStarted: () {},
          onContinueAsGuest: () {},
          onLogin: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Previous'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();

    expect(find.text('Track.'), findsOneWidget);
    expect(find.text('Previous'), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();

    expect(find.text('Resolve.'), findsOneWidget);
    expect(find.text('Previous'), findsNothing);
  });

  testWidgets('Login to Forgot Password flow', (WidgetTester tester) async {
    await tester.pumpWidget(const CivicVoiceApp(initialRoute: AppRoutes.login));
    await tester.pump();

    expect(find.byType(LoginScreen), findsOneWidget);

    final forgotPasswordButton = find.widgetWithText(
      TextButton,
      'Forgot Password?',
    );

    await tester.ensureVisible(forgotPasswordButton);
    await tester.tap(forgotPasswordButton);
    await tester.pumpAndSettle();

    expect(find.byType(ForgotPasswordScreen), findsOneWidget);
  });

  testWidgets('Login submits the keep-signed-in selection', (tester) async {
    String? submittedPhone;
    String? submittedPassword;
    bool? submittedKeepSignedIn;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: LoginScreen(
          onSignIn: (phone, password, keepSignedIn) {
            submittedPhone = phone;
            submittedPassword = password;
            submittedKeepSignedIn = keepSignedIn;
          },
        ),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '0551234567');
    await tester.enterText(fields.at(1), 'secret-password');
    await tester.tap(find.byType(Checkbox));
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));

    expect(submittedPhone, '0551234567');
    expect(submittedPassword, 'secret-password');
    expect(submittedKeepSignedIn, isTrue);
    expect(find.byTooltip('Paste password'), findsNothing);
  });

  testWidgets(
    'rejected valid login uses one global authentication error only',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const LoginScreen(state: LoginViewState.invalidCredentials),
        ),
      );
      await tester.pump();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '0551234567');
      await tester.enterText(fields.at(1), 'valid-password');
      await tester.pump();

      expect(find.text('Authentication Error'), findsOneWidget);
      expect(find.text('Invalid phone number or password.'), findsOneWidget);
      expect(find.text('Please check this field.'), findsNothing);
      expect(find.text('Please enter your phone number.'), findsNothing);
      expect(find.text('Please enter your password.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'local login validation suppresses a stale authentication error panel',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const LoginScreen(state: LoginViewState.invalidCredentials),
        ),
      );
      await tester.pump();

      expect(find.text('Authentication Error'), findsOneWidget);

      final signIn = find.widgetWithText(FilledButton, 'Sign In');
      await tester.ensureVisible(signIn);
      await tester.tap(signIn);
      await tester.pump();

      expect(find.text('Please enter your phone number.'), findsOneWidget);
      expect(find.text('Please enter your password.'), findsOneWidget);
      expect(find.text('Please check this field.'), findsNothing);
      expect(find.text('Authentication Error'), findsNothing);
      expect(find.text('Invalid phone number or password.'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Login Sign In submits to the real auth flow and recovers from a '
      'failed request', (WidgetTester tester) async {
    // Sign-in now calls the real backend + Firebase Auth (see
    // main.dart's _LoginRouteState) instead of the old MockAuthService
    // shortcut, so a widget test can no longer assert it lands on the
    // real Citizen Dashboard without a live backend and Firebase — that
    // path is covered by manual device testing instead. What's still
    // verifiable here, against the deliberately-unreachable baseUrl set
    // in setUp(): a failed request is handled cleanly — no crash, no
    // hang, no accidental navigation — rather than the flow silently
    // breaking. (Not asserting on the loading spinner mid-flight: the
    // flutter_test HTTP fake resolves fast enough that it can come and
    // go within a single pump, making that assertion racy.)
    await tester.pumpWidget(const CivicVoiceApp(initialRoute: AppRoutes.login));
    await tester.pump();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '0245550198');
    await tester.enterText(fields.at(1), 'password');

    final signIn = find.widgetWithText(FilledButton, 'Sign In');
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pumpAndSettle();

    expect(find.byType(BusyIndicator), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Registration Create Account submits to the real auth flow and '
      'recovers from a failed request', (WidgetTester tester) async {
    // Same reasoning as the Login test above — account creation now
    // requires a real SMS OTP round trip through the backend before the
    // OTP screen even appears (see main.dart's _RegistrationRouteState),
    // so the full flow through to the Citizen Dashboard is covered by
    // manual device testing, not this widget test suite. Not asserting
    // on the loading spinner mid-flight for the same racy-timing reason
    // as the Login test above.
    await tester.pumpWidget(
      const CivicVoiceApp(initialRoute: AppRoutes.registration),
    );
    await tester.pump();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Amina Mensah');
    await tester.enterText(fields.at(1), '0245550100');
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'password123');

    final policy = find.byType(Checkbox);
    await tester.ensureVisible(policy);
    await tester.tap(policy);
    await tester.pump();

    final createAccount = find.widgetWithText(FilledButton, 'Create Account');
    await tester.ensureVisible(createAccount);
    await tester.pumpAndSettle();
    await tester.tap(createAccount);
    await tester.pumpAndSettle();

    expect(find.byType(BusyIndicator), findsNothing);
    expect(find.byType(RegistrationScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Onboarding pages do not overflow on a narrow phone', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await openWelcomeScreen(tester);
    expect(tester.takeException(), isNull);

    final firstNextButton = find.widgetWithText(FilledButton, 'Next');
    final anchoredCtaY = tester.getTopLeft(firstNextButton).dy;

    await tapVisible(tester, firstNextButton);
    await tester.pumpAndSettle();
    expect(find.text('Track.'), findsOneWidget);
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, 'Next')).dy,
      anchoredCtaY,
    );
    expect(tester.takeException(), isNull);

    await tapVisible(tester, find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();
    expect(find.text('Resolve.'), findsOneWidget);
    expect(
      tester.getTopLeft(find.widgetWithText(FilledButton, 'Get Started')).dy,
      anchoredCtaY,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Onboarding illustrations integrate in dark mode', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: WelcomeScreen(
          onGetStarted: () {},
          onContinueAsGuest: () {},
          onLogin: () {},
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(Image), findsWidgets);
    expect(tester.takeException(), isNull);

    await tapVisible(tester, find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tapVisible(tester, find.widgetWithText(FilledButton, 'Next'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Authentication forms are scroll-safe on a narrow phone', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final cases = <({Widget screen, Finder finalAction})>[
      (
        screen: const LoginScreen(),
        finalAction: find.widgetWithText(FilledButton, 'Sign In'),
      ),
      (
        screen: const RegistrationScreen(),
        finalAction: find.widgetWithText(FilledButton, 'Create Account'),
      ),
      (
        screen: const ForgotPasswordScreen(),
        finalAction: find.widgetWithText(FilledButton, 'Send Code'),
      ),
    ];

    for (final testCase in cases) {
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: testCase.screen),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byType(SingleChildScrollView), findsOneWidget);
      await tester.ensureVisible(testCase.finalAction);
      await tester.pump();
      expect(testCase.finalAction, findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const RegistrationScreen()),
    );
    await tester.pump();
    final scrollView = find.byType(SingleChildScrollView);
    final fullHeight = tester.getSize(scrollView).height;
    final heroSheet = find.byKey(const ValueKey('auth-hero-sheet'));
    // The space the keyboard covers, kept free at the end of the scroll view.
    double spaceUnderForm() => tester
        .widget<Padding>(
          find
              .descendant(
                of: find.byType(KeyboardFill),
                matching: find.byType(Padding),
              )
              .first,
        )
        .padding
        .resolve(TextDirection.ltr)
        .bottom;
    final restingSheetTop = tester
        .widget<Padding>(heroSheet)
        .padding
        .resolve(TextDirection.ltr)
        .top;
    tester.view.viewInsets = const FakeViewPadding(bottom: 340);
    addTearDown(tester.view.resetViewInsets);
    await tester.pump();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.resizeToAvoidBottomInset, isFalse);
    final raisedSheetTop = tester
        .widget<Padding>(heroSheet)
        .padding
        .resolve(TextDirection.ltr)
        .top;
    expect(raisedSheetTop, lessThan(restingSheetTop));
    expect(tester.getSize(scrollView).height, greaterThan(fullHeight));
    expect(spaceUnderForm(), 340);

    final finalField = find.byType(TextFormField).last;
    await tester.ensureVisible(finalField);
    await tester.pumpAndSettle();
    await tester.tap(finalField);
    await tester.pump();
    final createAccount = find.widgetWithText(FilledButton, 'Create Account');
    await tester.ensureVisible(createAccount);
    await tester.pump();
    expect(createAccount, findsOneWidget);

    FocusManager.instance.primaryFocus?.unfocus();
    tester.view.resetViewInsets();
    await tester.pump();
    expect(spaceUnderForm(), 0);
    expect(
      tester.widget<Padding>(heroSheet).padding.resolve(TextDirection.ltr).top,
      restingSheetTop,
    );
    expect(tester.getSize(scrollView).height, fullHeight);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'new Registration server error scrolls into view on a small phone',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);

      var registrationState = RegistrationViewState.ready;
      var errorMessage = 'Could not create account.';
      late StateSetter updateHost;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: StatefulBuilder(
            builder: (context, setState) {
              updateHost = setState;
              return RegistrationScreen(
                state: registrationState,
                errorMessage: errorMessage,
              );
            },
          ),
        ),
      );
      await tester.pump();

      final scrollView = find.byType(SingleChildScrollView);
      final scrollable = find.byWidgetPredicate(
        (widget) =>
            widget is Scrollable && widget.axisDirection == AxisDirection.down,
      );
      expect(scrollable, findsOneWidget);
      final scrollPosition = tester.state<ScrollableState>(scrollable).position;
      expect(scrollPosition.pixels, 0);
      expect(find.byType(AuthStatusAlert), findsNothing);

      updateHost(() {
        registrationState = RegistrationViewState.error;
      });
      await tester.pump();
      await tester.pumpAndSettle();

      expect(find.text('Registration Error'), findsOneWidget);
      expect(find.text(errorMessage), findsOneWidget);
      expect(scrollPosition.pixels, greaterThan(0));
      final alertRect = tester.getRect(find.byType(AuthStatusAlert));
      final scrollViewRect = tester.getRect(scrollView);
      final keyboardTop =
          tester.view.physicalSize.height / tester.view.devicePixelRatio -
          tester.view.viewInsets.bottom;
      expect(alertRect.top, greaterThanOrEqualTo(scrollViewRect.top));
      expect(alertRect.bottom, lessThanOrEqualTo(keyboardTop));

      scrollPosition.jumpTo(0);
      await tester.pump();
      updateHost(() {});
      await tester.pumpAndSettle();
      expect(scrollPosition.pixels, 0);

      updateHost(() {
        errorMessage = 'The server rejected this registration.';
      });
      await tester.pump();
      await tester.pumpAndSettle();
      expect(scrollPosition.pixels, greaterThan(0));
      expect(find.text(errorMessage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Registration policy acknowledgement is a small plain line', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const RegistrationScreen()),
    );
    await tester.pump();

    // Plain line under the form: no bordered box (Franz, Dec 20).
    final policy = find.byKey(
      const ValueKey('registration-policy-acknowledgement'),
    );
    expect(tester.widget(policy), isA<SizedBox>());
    final agree = tester.widget<Text>(
      find.text('I am 18 or older and agree to the'),
    );
    expect(
      agree.style?.fontSize,
      Theme.of(tester.element(policy)).textTheme.labelSmall?.fontSize,
    );
    expect(find.text('Privacy & Data Use Policy'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Privacy overview is short labelled points with the full notice link',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const RegistrationScreen()),
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Privacy & Data Use Policy'));
      await tester.tap(find.text('Privacy & Data Use Policy'));
      await tester.pumpAndSettle();
      for (final label in [
        'Your account',
        'Your reports',
        'Your location',
        'Photo details',
        'Duplicate check',
        'AI helper',
      ]) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Read the full Privacy Notice'), findsOneWidget);
      expect(privacyNoticeUrl, 'https://civicvoice.eraaxis.com/privacy');
      expect(find.text('Close'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Only Login and Registration use the illustration hero', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(428, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Finder imageUsing(String assetName) => find.byWidgetPredicate(
      (widget) =>
          widget is Image &&
          widget.image is AssetImage &&
          (widget.image as AssetImage).assetName == assetName,
    );

    final cases = [
      (screen: LoginScreen(onBack: () {}), theme: AppTheme.light),
      (screen: RegistrationScreen(onBack: () {}), theme: AppTheme.dark),
    ];

    for (final testCase in cases) {
      await tester.pumpWidget(
        MaterialApp(theme: testCase.theme, home: testCase.screen),
      );
      await tester.pump();

      expect(find.byType(AuthIllustrationHero), findsOneWidget);
      expect(imageUsing(AppAssets.authHero), findsOneWidget);
      expect(imageUsing(AppAssets.logoApp), findsNothing);
      expect(
        tester.getSize(imageUsing(AppAssets.authHero)),
        tester.getSize(find.byType(Scaffold)),
      );
      final heroImage = tester.widget<Image>(imageUsing(AppAssets.authHero));
      expect(heroImage.fit, BoxFit.cover);
      expect(heroImage.alignment, AuthIllustrationHero.focalAlignment);
      // Photo dimmed 24% like web's hero (light and dark).
      final dim = tester.widget<ColoredBox>(
        find.byKey(const ValueKey('auth-hero-dim')),
      );
      expect(dim.color, AppColors.scrimStrong.withValues(alpha: 0.24));
      expect(find.byType(BackdropFilter), findsNWidgets(2));
      expect(find.byType(AuthFormSurface), findsNothing);
      final resolvedSemantic = Theme.of(
        tester.element(find.byType(AuthIllustrationHero)),
      ).extension<AppSemanticColors>()!;
      final glassSheet = find.byWidgetPredicate(
        (widget) =>
            widget is ColoredBox &&
            widget.color == resolvedSemantic.glassCardSurface,
      );
      expect(glassSheet, findsOneWidget);
      // Back button over the photo: round, dark glass, like web's.
      final glassBackSurface = find.byWidgetPredicate(
        (widget) =>
            widget is DecoratedBox &&
            widget.decoration is BoxDecoration &&
            (widget.decoration as BoxDecoration).shape == BoxShape.circle &&
            (widget.decoration as BoxDecoration).color ==
                AppColors.scrimStrong.withValues(alpha: 0.28),
      );
      expect(glassBackSurface, findsOneWidget);
      expect(tester.takeException(), isNull);
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: ForgotPasswordScreen(onBack: () {}),
      ),
    );
    await tester.pump();

    expect(find.byType(AuthIllustrationHero), findsNothing);
    expect(imageUsing(AppAssets.authHero), findsNothing);
    expect(imageUsing(AppAssets.logoApp), findsOneWidget);
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(find.byType(AuthBackButton), findsOneWidget);
    expect(find.byType(RecoveryAuthFormSurface), findsOneWidget);
    expect(find.byType(AuthFormSurface), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('illustration focal framing is stable across phone widths', (
    WidgetTester tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Finder heroImage() => find.descendant(
      of: find.byType(AuthIllustrationHero),
      matching: find.byType(Image),
    );

    for (final size in const [Size(320, 800), Size(428, 1200)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const LoginScreen()),
      );
      await tester.pump();

      final image = tester.widget<Image>(heroImage());
      expect(image.fit, BoxFit.cover);
      expect(image.alignment, AuthIllustrationHero.focalAlignment);
      expect(
        tester.getSize(heroImage()),
        tester.getSize(find.byType(Scaffold)),
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets(
    'Forgot Password and OTP alone use the compact recovery glass treatment',
    (WidgetTester tester) async {
      var backTapCount = 0;
      final recoveryCases = <({Widget screen, ThemeData theme})>[
        (
          screen: ForgotPasswordScreen(onBack: () => backTapCount++),
          theme: AppTheme.light,
        ),
        (
          screen: OtpVerificationScreen(
            phoneNumber: '+233 24 555 0100',
            purpose: OtpPurpose.forgotPassword,
            expiresAt: DateTime.now().add(const Duration(minutes: 10)),
            onBack: () => backTapCount++,
            onVerify: (_) async => true,
          ),
          theme: AppTheme.dark,
        ),
      ];

      for (final testCase in recoveryCases) {
        await tester.pumpWidget(
          MaterialApp(theme: testCase.theme, home: testCase.screen),
        );
        await tester.pump();

        final semantic = Theme.of(
          tester.element(find.byType(RecoveryAuthFormSurface)),
        ).extension<AppSemanticColors>()!;
        // The recovery form and the circular Back control can legitimately
        // share a glass alpha. Scope this assertion to the form surface
        // rather than treating a colour token as a unique widget identity.
        final denseGlass = find.descendant(
          of: find.byType(RecoveryAuthFormSurface),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).color ==
                    semantic.glassCardSurface,
          ),
        );

        expect(find.byType(AuthIllustrationHero), findsNothing);
        expect(find.byType(AuthBackButton), findsOneWidget);
        expect(find.byType(RecoveryAuthFormSurface), findsOneWidget);
        expect(find.byType(AuthFormSurface), findsNothing);
        expect(find.byType(BackdropFilter), findsOneWidget);
        expect(denseGlass, findsOneWidget);
        expect(
          find.byKey(const ValueKey('recovery-auth-back-ambient')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey('recovery-auth-form-ambient')),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Go back'));
        await tester.pump();
      }
      expect(backTapCount, recoveryCases.length);

      final unchangedCases = <Widget>[
        SetNewPasswordScreen(
          purpose: SetNewPasswordPurpose.forgotPassword,
          onSaved: (_) async => true,
        ),
        ChangePasswordScreen(onSaved: () async {}),
      ];

      for (final screen in unchangedCases) {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: screen),
        );
        await tester.pump();

        // No onBack here, so no Back control at all.
        expect(find.byType(AuthBackButton), findsNothing);
        expect(find.byType(RecoveryAuthFormSurface), findsNothing);
        expect(find.byType(AuthFormSurface), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);
        expect(
          find.byKey(const ValueKey('recovery-auth-back-ambient')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey('recovery-auth-form-ambient')),
          findsNothing,
        );
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'auth screens without onBack render no Back control, never a disabled one',
    (WidgetTester tester) async {
      for (final screen in <Widget>[
        const ForgotPasswordScreen(),
        SetNewPasswordScreen(
          purpose: SetNewPasswordPurpose.firstLogin,
          onBack: () {},
          onSaved: (_) async => true,
        ),
      ]) {
        await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: screen),
        );
        await tester.pump();

        // The forced first-login step drops its Back even when one is
        // supplied; a screen with nothing to go back to shows none.
        expect(find.byType(AuthBackButton), findsNothing);
        expect(find.byTooltip('Go back'), findsNothing);
        expect(tester.takeException(), isNull);
      }
    },
  );

  testWidgets('standard password screens share the plain 48px Back', (
    WidgetTester tester,
  ) async {
    var backTaps = 0;
    for (final screen in <Widget>[
      SetNewPasswordScreen(
        purpose: SetNewPasswordPurpose.forgotPassword,
        onBack: () => backTaps++,
        onSaved: (_) async => true,
      ),
      ChangePasswordScreen(onBack: () => backTaps++, onSaved: () async {}),
    ]) {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
      await tester.pump();

      final back = find.byType(AuthBackButton);
      expect(back, findsOneWidget);
      final size = tester.getSize(back);
      expect(size.width, AppDimensions.controlHeightStandard);
      expect(size.height, AppDimensions.controlHeightStandard);
      expect(
        find.descendant(of: back, matching: find.byType(BackdropFilter)),
        findsNothing,
      );
      await tester.tap(find.byTooltip('Go back'));
      await tester.pump();
    }
    expect(backTaps, 2);
  });

  testWidgets('Login and Register field labels are 12px medium', (
    WidgetTester tester,
  ) async {
    for (final screen in <Widget>[
      LoginScreen(onBack: () {}),
      RegistrationScreen(onBack: () {}),
    ]) {
      await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: screen));
      await tester.pump();

      final label = tester.widget<Text>(
        find.descendant(
          of: find.byType(AuthFieldLabel),
          matching: find.text('Phone Number'),
        ),
      );
      expect(label.style?.fontSize, AppFontSize.caption);
      expect(label.style?.fontWeight, AppFontWeight.medium);
    }
  });

  testWidgets('OTP code expiry disables verify action', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: OtpVerificationScreen(
          phoneNumber: '+233 24 555 0100',
          purpose: OtpPurpose.registration,
          expiresAt: DateTime.now().add(const Duration(seconds: 1)),
          resendCooldownDuration: const Duration(seconds: 3),
          onVerify: (_) async => true,
        ),
      ),
    );

    expect(find.text('Paste Code'), findsNothing);
    expect(find.text('Codes expire after 15 minutes.'), findsNothing);
    expect(find.text('SMS delayed? Dial *920*331#'), findsOneWidget);
    expect(find.byKey(const ValueKey('otp-ussd-fallback')), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1234');
    await tester.pump();
    expect(find.widgetWithText(FilledButton, 'Verify Code'), findsOneWidget);

    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Code Expired'), findsOneWidget);
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Verify Code'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('Change Password asks for a phone before sending an OTP', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ChangePasswordScreen(onSaved: () async {}),
      ),
    );

    expect(
      find.text(
        'Enter your account phone number and we will send a verification code.',
      ),
      findsOneWidget,
    );
    expect(find.text('Send Code'), findsOneWidget);
    expect(find.byType(OtpVerificationScreen), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Send Code'));
    await tester.pump();
    expect(find.text('Please enter your phone number.'), findsOneWidget);
  });

  testWidgets('OTP resend cooldown elapses independently', (
    WidgetTester tester,
  ) async {
    var resendCount = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: OtpVerificationScreen(
          phoneNumber: '+233 24 555 0100',
          purpose: OtpPurpose.forgotPassword,
          expiresAt: DateTime.now().add(const Duration(seconds: 10)),
          resendCooldownDuration: const Duration(seconds: 1),
          onVerify: (_) async => true,
          onResend: () async {
            resendCount++;
            return DateTime.now().add(const Duration(seconds: 10));
          },
        ),
      ),
    );

    expect(find.textContaining('Resend code in'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    final resendButton = find.widgetWithText(TextButton, 'Resend Code');
    await tester.ensureVisible(resendButton);
    await tester.tap(resendButton);
    await tester.pump();
    expect(resendCount, 1);
    expect(find.text('Code Resent'), findsOneWidget);
  });

  testWidgets('OTP resend surfaces a provider rate-limit message', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: OtpVerificationScreen(
          phoneNumber: '+233 24 555 0100',
          purpose: OtpPurpose.forgotPassword,
          expiresAt: DateTime.now().add(const Duration(minutes: 10)),
          resendCooldownDuration: const Duration(seconds: 1),
          onVerify: (_) async => true,
          onResend: () async {
            throw const ApiException(
              statusCode: 429,
              message: 'Please wait before requesting another OTP.',
            );
          },
        ),
      ),
    );

    await tester.pump(const Duration(seconds: 2));
    final resendButton = find.widgetWithText(TextButton, 'Resend Code');
    await tester.ensureVisible(resendButton);
    await tester.tap(resendButton);
    await tester.pump();

    expect(find.text('Could Not Resend'), findsOneWidget);
    expect(
      find.text('Too many attempts. Please wait before trying again.'),
      findsOneWidget,
    );
  });

  testWidgets('invalid OTP remains on verification and shows an error', (
    WidgetTester tester,
  ) async {
    var verificationAttempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: OtpVerificationScreen(
          phoneNumber: '+233 24 555 0100',
          purpose: OtpPurpose.forgotPassword,
          expiresAt: DateTime.now().add(const Duration(minutes: 10)),
          onVerify: (_) async {
            verificationAttempts++;
            return false;
          },
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), '000000');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Verify Code'));
    await tester.pump();

    expect(verificationAttempts, 1);
    expect(find.byType(OtpVerificationScreen), findsOneWidget);
    expect(find.text('Incorrect Code'), findsOneWidget);
    expect(
      find.text('That code is wrong or has expired. Try again.'),
      findsOneWidget,
    );
  });

  testWidgets('Set new password validates both fields', (
    WidgetTester tester,
  ) async {
    var saved = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: SetNewPasswordScreen(
          purpose: SetNewPasswordPurpose.forgotPassword,
          onSaved: (_) async {
            saved = true;
            return true;
          },
        ),
      ),
    );

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save New Password'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save New Password'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter a new password.'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'password123');
    await tester.enterText(fields.at(1), 'password456');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save New Password'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save New Password'));
    await tester.pumpAndSettle();
    expect(find.text('Passwords do not match.'), findsOneWidget);

    await tester.enterText(fields.at(1), 'password123');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save New Password'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save New Password'));
    await tester.pump(const Duration(seconds: 1));
    expect(saved, isTrue);
  });
}
