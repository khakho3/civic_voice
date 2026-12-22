import 'dart:io';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/idle_session_timer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await AppCacheService.instance.initialize();
  });

  test('persists onboarding completion on the device', () async {
    expect(AppCacheService.instance.onboardingComplete, isFalse);

    await AppCacheService.instance.markOnboardingComplete();
    await AppCacheService.instance.initialize();

    expect(AppCacheService.instance.onboardingComplete, isTrue);
  });

  test(
    'only the active account resumes its bookmarked drafting step',
    () async {
      final cache = AppCacheService.instance;
      await cache.activateAccount('first-citizen');
      await cache.setActiveReportStep(ReportDraftStep.review);
      await cache.initialize(accountId: 'first-citizen');
      expect(cache.activeReportStep, ReportDraftStep.review);
      await cache.activateAccount('second-citizen');
      expect(cache.activeReportStep, isNull);
      await cache.activateAccount('first-citizen');
      expect(cache.activeReportStep, ReportDraftStep.review);
      cache.clearSession();
      await cache.activateAccount('first-citizen');
      expect(cache.activeReportStep, isNull);
      await cache.setActiveReportStep(ReportDraftStep.photos);
      await cache.clearReportDraft(expectedAccount: 'first-citizen');
      expect(cache.activeReportStep, isNull);
    },
  );

  test(
    'Guest UID continuity preserves its draft and photos without exposing them to another account',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'guest-draft-fixture-',
      );
      addTearDown(() => directory.delete(recursive: true));
      final photo = await File(
        '${directory.path}/fixture.png',
      ).writeAsBytes([1, 2, 3]);
      final cache = AppCacheService.instance;
      await cache.activateAccount('guest-fixture-uid');
      await cache.saveReportDraft(
        ReportDraft(
          title: 'Guest draft fixture',
          description: 'Retained during registration.',
          category: 'Roads & Transport',
          location: 'Synthetic junction',
          community: 'Synthetic community',
          photoPaths: [photo.path],
          photoIsFromCamera: const [true],
        ),
      );
      // Registration and session restoration activate the same Firebase UID.
      await cache.activateAccount('guest-fixture-uid');
      expect(cache.reportDraft?.title, 'Guest draft fixture');
      expect(cache.reportDraft?.photoPaths, [photo.path]);
      expect(cache.reportDraft?.photoIsFromCamera, [true]);
      cache.clearSession();
      expect(cache.reportDraft, isNull);
      await cache.activateAccount('different-fixture-uid');
      expect(cache.reportDraft, isNull);
      await cache.activateAccount('guest-fixture-uid');
      expect(cache.reportDraft?.title, 'Guest draft fixture');
      expect(cache.reportDraft?.photoPaths, [photo.path]);
    },
  );

  test('persists the keep-signed-in preference on the device', () async {
    expect(AppCacheService.instance.keepSignedIn, isFalse);

    await AppCacheService.instance.setKeepSignedIn(true);
    await AppCacheService.instance.initialize();
    expect(AppCacheService.instance.keepSignedIn, isTrue);

    await AppCacheService.instance.setKeepSignedIn(false);
    expect(AppCacheService.instance.keepSignedIn, isFalse);
  });

  test(
    'persists nearby-confirmation preference with a default of on',
    () async {
      expect(AppCacheService.instance.nearbySecondingEnabled, isTrue);

      await AppCacheService.instance.setNearbySecondingEnabled(false);
      await AppCacheService.instance.initialize();
      expect(AppCacheService.instance.nearbySecondingEnabled, isFalse);

      await AppCacheService.instance.setNearbySecondingEnabled(true);
      expect(AppCacheService.instance.nearbySecondingEnabled, isTrue);
    },
  );

  test(
    'persists biometric app-lock preference with a default of off',
    () async {
      expect(AppCacheService.instance.biometricLockEnabled, isFalse);

      await AppCacheService.instance.setBiometricLockEnabled(true);
      await AppCacheService.instance.initialize();
      expect(AppCacheService.instance.biometricLockEnabled, isTrue);

      await AppCacheService.instance.setBiometricLockEnabled(false);
      expect(AppCacheService.instance.biometricLockEnabled, isFalse);
    },
  );

  test('persists haptic preference with a default of on', () async {
    expect(AppCacheService.instance.hapticFeedbackEnabled, isTrue);

    await AppCacheService.instance.setHapticFeedbackEnabled(false);
    await AppCacheService.instance.initialize();
    expect(AppCacheService.instance.hapticFeedbackEnabled, isFalse);

    await AppCacheService.instance.setHapticFeedbackEnabled(true);
    expect(AppCacheService.instance.hapticFeedbackEnabled, isTrue);
  });

  test('persists report ids already seen for nearby confirmation', () async {
    expect(AppCacheService.instance.secondingSeenIds, isEmpty);

    await AppCacheService.instance.markSecondingSeen('report-b');
    await AppCacheService.instance.markSecondingSeen('report-a');
    await AppCacheService.instance.markSecondingSeen('report-a');
    await AppCacheService.instance.initialize();

    expect(AppCacheService.instance.secondingSeenIds, {'report-a', 'report-b'});
  });

  testWidgets('keep signed in prevents the idle timer from expiring', (
    tester,
  ) async {
    var expired = false;
    IdleSessionTimer.instance.onExpire = () => expired = true;
    addTearDown(() {
      IdleSessionTimer.instance.onExpire = null;
      IdleSessionTimer.instance.cancel();
    });

    await AppCacheService.instance.setKeepSignedIn(true);
    IdleSessionTimer.instance.registerActivity();
    await tester.pump(const Duration(hours: 1));

    expect(expired, isFalse);
  });

  test('restores an in-progress report draft after reinitialization', () async {
    const draft = ReportDraft(
      title: 'Broken drain',
      description: 'Flooding the roadside',
      category: 'Sanitation',
      location: 'Osu, Accra',
      community: 'Osu',
      latitude: 5.556,
      longitude: -0.182,
      region: Region.greaterAccra,
      assembly: 'Accra',
    );

    await AppCacheService.instance.saveReportDraft(draft);
    await AppCacheService.instance.initialize();

    final restored = AppCacheService.instance.reportDraft;
    expect(restored?.title, 'Broken drain');
    expect(restored?.description, 'Flooding the roadside');
    expect(restored?.latitude, 5.556);
    expect(restored?.region, Region.greaterAccra);
    expect(restored?.assembly, 'Accra');
  });

  test(
    'report draft preserves photo-source order and defaults legacy entries',
    () {
      final current = ReportDraft.fromMap({
        'title': 'Drain',
        'description': '',
        'category': 'Sanitation',
        'location': 'Accra',
        'community': 'Accra',
        'photoPaths': ['camera.jpg', 'gallery.jpg'],
        'photoIsFromCamera': [true, false],
      });
      final legacy = ReportDraft.fromMap({
        'photoPaths': ['legacy-a.jpg', 'legacy-b.jpg'],
      });

      expect(current.photoIsFromCamera, [true, false]);
      expect(current.toMap()['photoIsFromCamera'], [true, false]);
      expect(legacy.photoIsFromCamera, [false, false]);
    },
  );

  test('clears a submitted report draft', () async {
    await AppCacheService.instance.saveReportDraft(
      const ReportDraft(
        title: 'Pothole',
        description: '',
        category: 'Roads',
        location: 'Accra',
        community: 'Accra',
      ),
    );

    await AppCacheService.instance.clearReportDraft();
    await AppCacheService.instance.initialize();

    expect(AppCacheService.instance.reportDraft, isNull);
  });

  testWidgets('create report restores the cached form after navigation', (
    tester,
  ) async {
    await AppCacheService.instance.saveReportDraft(
      const ReportDraft(
        title: 'Broken traffic light',
        description: 'The junction is unsafe at night.',
        category: 'Roads & Transport',
        location: 'Independence Avenue, Accra',
        community: 'Accra',
        latitude: 5.56,
        longitude: -0.2,
        region: Region.greaterAccra,
        assembly: 'Accra',
        photoPaths: ['one.jpg', 'two.jpg'],
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const CreateReportScreen(resumeAt: ReportDraftStep.details),
      ),
    );
    await tester.pumpAndSettle();

    final values = tester
        .widgetList<TextField>(find.byType(TextField))
        .map((field) => field.controller?.text)
        .toList();
    expect(values, contains('Broken traffic light'));
    expect(values, contains('The junction is unsafe at night.'));
    await tester.ensureVisible(find.text('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Independence Avenue, Accra'), findsOneWidget);
  });

  testWidgets(
    'cancel keeps the draft and confirm discards it and closes the form',
    (tester) async {
      const draft = ReportDraft(
        title: 'Discard fixture',
        description: 'Only cleared after confirmation.',
        category: 'Other',
        location: 'Synthetic junction',
        community: 'Synthetic community',
        latitude: 5.56,
        longitude: -0.2,
      );
      final cache = AppCacheService.instance;
      await cache.saveReportDraft(draft);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        const CreateReportScreen(returnToReports: true),
                  ),
                ),
                child: const Text('Open draft fixture'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open draft fixture'));
      await tester.pumpAndSettle();
      final discard = find.text('Discard draft');
      await tester.ensureVisible(discard);
      await tester.pumpAndSettle();
      await tester.tap(discard);
      await tester.pumpAndSettle();
      expect(find.text('Discard this report draft?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(cache.reportDraft?.title, draft.title);
      await tester.tap(discard);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Discard'));
      await tester.pumpAndSettle();
      expect(find.text('Open draft fixture'), findsOneWidget);
      await cache.initialize();
      expect(cache.reportDraft, isNull);
    },
  );

  testWidgets(
    'completed report disposal does not resurrect the cleared draft',
    (tester) async {
      await AppCacheService.instance.saveReportDraft(
        ReportDraft.empty.copyWith(
          location: 'Pin',
          latitude: 5.8,
          longitude: -0.1,
          photoPaths: ['one.jpg', 'two.jpg'],
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const CreateReportScreen(resumeAt: ReportDraftStep.details),
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'Already submitted title');
      await tester.enterText(fields.at(1), 'Already submitted description');
      await tester.pump(const Duration(milliseconds: 400));
      expect(AppCacheService.instance.reportDraft?.title, isNotEmpty);

      await tester.runAsync(AppCacheService.instance.clearReportDraft);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();

      expect(AppCacheService.instance.reportDraft, isNull);

      await tester.pumpWidget(
        MaterialApp(theme: AppTheme.light, home: const CreateReportScreen()),
      );
      await tester.pump();

      expect(find.text('0 of 5 added. 2 more needed.'), findsOneWidget);
      expect(find.text('Discard draft'), findsNothing);
    },
  );
}
