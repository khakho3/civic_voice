import 'dart:async';
import 'dart:io';

import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/services/notification_directory.dart';
import 'package:civic_voice/services/session_actions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _draft = ReportDraft(
  title: 'Draft fixture',
  description: 'Not sent yet.',
  category: 'Roads & Transport',
  location: 'Synthetic junction',
  community: 'Synthetic community',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppCacheService.instance.initialize(accountId: 'first-citizen');
  });

  test('removes every draft, its photos and its bookmark', () async {
    final support = await Directory.systemTemp.createTemp('drafts-fixture-');
    addTearDown(() => support.delete(recursive: true));
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (_) async => support.path);
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    final photo = await File('${support.path}/picked.png').writeAsBytes([1]);
    final cache = AppCacheService.instance;
    await cache.activateAccount('second-citizen');
    await cache.saveReportDraft(_draft);
    await cache.activateAccount('first-citizen');
    final saved = await cache.saveReportPhotos(_draft, [photo.path]);
    await cache.setActiveReportStep(ReportDraftStep.review);
    final kept = File(saved.photoPaths.single);
    expect(await kept.exists(), isTrue);
    final clearGeneration = cache.reportDraftClearGeneration;

    await cache.removeAllReportDrafts();

    expect(cache.reportDraft, isNull);
    expect(cache.reportDraftClearGeneration, isNot(clearGeneration));
    expect(await kept.exists(), isFalse);
    expect(cache.activeReportStep, isNull);
    for (final account in ['first-citizen', 'second-citizen']) {
      await cache.activateAccount(account);
      expect(cache.reportDraft, isNull);
    }
  });

  testWidgets('signing out removes the draft; ending a session keeps it', (
    tester,
  ) async {
    await NotificationDirectory.instance.initialize();
    await MockAuthService().initialize();
    final original = ApiClient.baseUrl;
    ApiClient.baseUrl = 'http://127.0.0.1:1';
    addTearDown(() => ApiClient.baseUrl = original);
    final cache = AppCacheService.instance;

    await MockAuthService().selectRole(AppRole.citizen);
    await cache.activateAccount('first-citizen');
    await cache.saveReportDraft(_draft);
    await tester.runAsync(endSession);
    await cache.activateAccount('first-citizen');
    expect(cache.reportDraft?.title, 'Draft fixture');

    await MockAuthService().selectRole(AppRole.citizen);
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => signOut(context),
            child: const Text('Log Out'),
          ),
        ),
        routes: {'/login': (_) => const Scaffold(body: Text('Login page'))},
      ),
    );
    await tester.tap(find.text('Log Out'));
    await tester.pumpAndSettle();

    expect(find.text('Login page'), findsOneWidget);
    await cache.activateAccount('first-citizen');
    expect(cache.reportDraft, isNull);
  });

  testWidgets('a sign-out nobody asked for keeps the draft', (tester) async {
    await NotificationDirectory.instance.initialize();
    await MockAuthService().initialize();
    final original = ApiClient.baseUrl;
    ApiClient.baseUrl = 'http://127.0.0.1:1';
    addTearDown(() => ApiClient.baseUrl = original);
    final cache = AppCacheService.instance;
    await MockAuthService().selectRole(AppRole.citizen);
    await cache.activateAccount('first-citizen');
    await cache.saveReportDraft(_draft);

    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: const Scaffold(body: Text('Report form')),
        routes: {'/login': (_) => const Scaffold(body: Text('Login page'))},
      ),
    );
    unawaited(signOutFrom(navigator.currentState!, keepDrafts: true));
    await tester.pumpAndSettle();

    expect(find.text('Login page'), findsOneWidget);
    await cache.activateAccount('second-citizen');
    expect(cache.reportDraft, isNull);
    await cache.activateAccount('first-citizen');
    expect(cache.reportDraft?.title, 'Draft fixture');
  });

  test('tells the app when the server asks for a new sign-in', () async {
    // A real request to the loopback server below.
    final overrides = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = overrides);
    var asked = 0;
    ApiClient.onSignInAgain = () => asked++;
    addTearDown(() => ApiClient.onSignInAgain = null);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final bodies = [
      '{"error":"Sign in again to continue.","code":"SIGN_IN_AGAIN"}',
      '{"error":"Invalid or expired token"}',
    ];
    server.listen((request) {
      request.response
        ..statusCode = 401
        ..headers.contentType = ContentType.json
        ..write(bodies.removeAt(0))
        ..close();
    });
    final original = ApiClient.baseUrl;
    ApiClient.baseUrl = 'http://127.0.0.1:${server.port}';
    addTearDown(() => ApiClient.baseUrl = original);

    Future<ApiException> refused() async {
      try {
        await ApiClient.instance.syncUser(idToken: 'fixture');
      } on ApiException catch (error) {
        return error;
      }
      throw StateError('Expected a refusal');
    }

    expect((await refused()).code, 'SIGN_IN_AGAIN');
    expect(asked, 1);
    expect((await refused()).code, isNull);
    expect(asked, 1);
  });

  test('app data stays on this phone', () async {
    final manifest = await File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsString();
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:fullBackupContent="false"'));
    expect(
      manifest,
      contains('android:dataExtractionRules="@xml/data_extraction_rules"'),
    );
    final rules = await File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsString();
    for (final section in ['cloud-backup', 'device-transfer']) {
      final body = rules.split('<$section>')[1].split('</$section>')[0];
      for (final domain in ['root', 'file', 'database', 'sharedpref']) {
        expect(body, contains('<exclude domain="$domain" path="." />'));
      }
    }
  });
}
