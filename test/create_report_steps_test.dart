import 'dart:async';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/controllers/location_picker_controller.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/models/location.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/features/citizen/screens/report_submitted_screen.dart';
import 'package:civic_voice/features/citizen/services/location_service.dart';
import 'package:civic_voice/features/citizen/services/places_service.dart';
import 'package:civic_voice/features/citizen/services/report_duplicates_service.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/models/report_category.dart';
import 'package:civic_voice/services/gideon_service.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Location extends LocationService {
  @override
  Future<LocationAccessResult> requestCurrentPosition() async =>
      LocationAccessResult(
        status: LocationAccessStatus.ready,
        position: Position(
          latitude: 5.556,
          longitude: -0.182,
          timestamp: DateTime(2026),
          accuracy: 7.4,
          altitude: 0,
          altitudeAccuracy: 0,
          heading: 0,
          headingAccuracy: 0,
          speed: 0,
          speedAccuracy: 0,
        ),
      );
  @override
  Future<Location> reverseGeocode(LatLng target) async => Location(
    formattedAddress: 'Test Street, Osu',
    latitude: target.latitude,
    longitude: target.longitude,
    locality: 'Osu',
    administrativeArea: 'Greater Accra Region',
    country: 'Ghana',
    assembly: 'Korle Klottey',
  );
}

class _Places extends PlacesService {
  @override
  Future<void> initialize() async {}
  @override
  bool get isConfigured => true;
}

const _photos = ReportDraft(
  title: '',
  description: '',
  category: '',
  location: '',
  community: '',
  photoPaths: ['one.jpg', 'two.jpg'],
  photoIsFromCamera: [true, false],
);

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'steps');
    MaintenanceStatusService.instance.intake.value = ReportIntakeStatus.open;
  });
  tearDown(
    () => MaintenanceStatusService.instance.intake.value =
        ReportIntakeStatus.open,
  );

  Future<void> open(
    WidgetTester tester, {
    ReportDraft? draft,
    ReportDraftStep? at,
    Size size = const Size(412, 915),
    List<ReportDraft>? checked,
    Future<CivicReport> Function(ReportDraft)? send,
    CategorySuggester? suggest,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    if (draft != null) await AppCacheService.instance.saveReportDraft(draft);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CreateReportScreen(
          resumeAt: at,
          createPicker: (initial) => LocationPickerController(
            locationService: _Location(),
            placesService: _Places(),
            initialLocation: initial,
            assemblyFor: (_) async => 'Korle Klottey',
          ),
          duplicates: ReportDuplicatesService(
            account: () => 'steps',
            token: () async => 'token',
            request: (_, issue) async {
              checked?.add(AppCacheService.instance.reportDraft!);
              return [];
            },
          ),
          suggestCategory: suggest,
          submitReport: (draft, {submissionLatitude, submissionLongitude}) =>
              send!(draft),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder edit(String row) => find.bySemanticsLabel('Edit $row');

  for (final size in [const Size(412, 915), const Size(1280, 900)]) {
    testWidgets('photo, place, details, review and send at ${size.width}', (
      tester,
    ) async {
      final sent = <ReportDraft>[];
      final answer = Completer<CivicReport>();
      await open(
        tester,
        draft: _photos,
        size: size,
        send: (draft) {
          sent.add(draft);
          return answer.future;
        },
      );
      expect(find.text('Report an issue'), findsOneWidget);
      expect(find.text('Step 1 of 4'), findsOneWidget);
      expect(find.text('2 of 5 added.'), findsOneWidget);
      await tap(tester, find.text('Continue'));

      expect(find.text('Step 2 of 4'), findsOneWidget);
      expect(find.text('Test Street, Osu'), findsOneWidget);
      expect(find.text('Osu · within 8 m'), findsOneWidget);
      await tap(tester, find.text('Continue'));

      expect(find.text('Step 3 of 4'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Blocked gutter');
      await tester.enterText(find.byType(TextField).last, 'Water on the road');
      await tester.pumpAndSettle();
      expect(find.text('17 / 2000'), findsOneWidget);
      await tap(tester, find.text('Continue'));

      expect(find.text('Step 4 of 4'), findsOneWidget);
      expect(find.text('2 photos'), findsOneWidget);
      expect(find.text('Blocked gutter'), findsOneWidget);
      expect(find.text('Assembly: Korle Klottey'), findsOneWidget);
      await tester.ensureVisible(find.text('Send report'));
      await tester.tap(find.text('Send report'));
      await tester.pump();
      // System back can't leave while it is being sent.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Check and send'), findsOneWidget);

      expect(sent.single.title, 'Blocked gutter');
      expect(sent.single.category, 'Infrastructure');
      expect(sent.single.region, Region.greaterAccra);
      expect(sent.single.assembly, 'Korle Klottey');
      expect(sent.single.photoPaths, ['one.jpg', 'two.jpg']);
      expect(sent.single.photoIsFromCamera, [true, false]);
      await tester.pumpWidget(const SizedBox());
      answer.completeError(StateError('closed'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  }

  final full = _photos.copyWith(
    title: 'Blocked gutter',
    category: 'Infrastructure',
    location: 'Test Street, Osu',
    community: 'Osu',
    latitude: 5.556,
    longitude: -0.182,
    region: Region.greaterAccra,
    assembly: 'Korle Klottey',
  );

  testWidgets('the category follows the words until the person picks one', (
    tester,
  ) async {
    await open(tester, draft: full, at: ReportDraftStep.details);
    expect(find.text('Sanitation'), findsOneWidget);
    expect(find.text('Auto-detected'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Pothole');
    await tester.pumpAndSettle();
    expect(find.text('Infrastructure'), findsOneWidget);
    await tap(tester, find.text('Change'));
    expect(find.text('Choose a category'), findsOneWidget);
    await tap(tester, find.text('Safety'));
    await tester.enterText(find.byType(TextField).first, 'Garbage and refuse');
    await tester.pumpAndSettle();
    expect(find.text('Safety'), findsOneWidget);
    expect(find.text('Your choice'), findsOneWidget);
    // The choice is part of the saved draft.
    await tester.pump(const Duration(milliseconds: 400));
    final saved = AppCacheService.instance.reportDraft!;
    expect(ReportDraft.fromMap(saved.toMap()).categoryChosen, isTrue);
    await tester.pumpWidget(const SizedBox());
    await open(tester, at: ReportDraftStep.details);
    expect(find.text('Safety'), findsOneWidget);
  });

  testWidgets('an empty form says the category fills itself in', (
    tester,
  ) async {
    await open(
      tester,
      draft: full.copyWith(title: '', category: ''),
      at: ReportDraftStep.details,
    );
    expect(find.text('Fills in as you type'), findsOneWidget);
  });

  testWidgets('Gideon is asked once for the same words, and the person can '
      'still change it on the last step', (tester) async {
    final asked = <String>[];
    final sent = <ReportDraft>[];
    Future<ReportCategory?> suggest(String title, String description) async {
      asked.add(title);
      return ReportCategory.safety;
    }

    await open(
      tester,
      draft: full,
      at: ReportDraftStep.details,
      suggest: suggest,
      send: (draft) {
        sent.add(draft);
        return Completer<CivicReport>().future;
      },
    );
    await tap(tester, find.text('Continue'));
    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(find.text('Safety'), findsOneWidget);
    expect(find.text('Suggested by Gideon'), findsOneWidget);

    // Back and forward, and after a restart, the answer is already there.
    await tap(tester, edit('details'));
    await tap(tester, find.text('Continue'));
    expect(asked, ['Blocked gutter']);
    await tester.pumpWidget(const SizedBox());
    await open(tester, at: ReportDraftStep.details, suggest: suggest);
    expect(find.text('Suggested by Gideon'), findsOneWidget);
    await tap(tester, find.text('Continue'));
    expect(asked, ['Blocked gutter']);

    // New words need a new answer.
    await tap(tester, edit('details'));
    await tester.enterText(find.byType(TextField).first, 'Loose cable');
    await tester.pumpAndSettle();
    expect(find.text('Auto-detected'), findsOneWidget);
    await tap(tester, find.text('Continue'));
    expect(asked, ['Blocked gutter', 'Loose cable']);

    await tap(tester, find.bySemanticsLabel('Change category'));
    await tap(tester, find.text('Other'));
    expect(find.text('Your choice'), findsOneWidget);
    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('no answer from Gideon leaves the automatic category', (
    tester,
  ) async {
    final sent = <ReportDraft>[];
    var asked = 0;
    await open(
      tester,
      draft: full,
      at: ReportDraftStep.details,
      suggest: (_, _) async {
        asked++;
        return null;
      },
      send: (draft) {
        sent.add(draft);
        return Completer<CivicReport>().future;
      },
    );
    await tap(tester, find.text('Continue'));
    expect(find.text('Auto-detected'), findsOneWidget);
    expect(find.text('Sanitation'), findsOneWidget);
    await tap(tester, edit('details'));
    await tap(tester, find.text('Continue'));
    expect(asked, 1);
    await tester.ensureVisible(find.text('Send report'));
    await tester.tap(find.text('Send report'));
    await tester.pump();
    expect(sent.single.categoryOrigin, CategoryOrigin.rules);
  });

  testWidgets('a category the person picked is never sent to Gideon', (
    tester,
  ) async {
    await open(
      tester,
      draft: full.copyWith(categoryOrigin: CategoryOrigin.picked),
      at: ReportDraftStep.details,
      suggest: (_, _) => throw StateError('asked'),
    );
    await tap(tester, find.text('Continue'));
    expect(find.text('Your choice'), findsOneWidget);
  });

  testWidgets('editing photos returns to the last step, place goes through '
      'the similar reports check again', (tester) async {
    final checked = <ReportDraft>[];
    await open(
      tester,
      draft: full,
      at: ReportDraftStep.review,
      checked: checked,
    );
    await tap(tester, edit('photos'));
    expect(find.text('Step 1 of 4'), findsOneWidget);
    await tap(tester, find.text('Continue'));
    expect(find.text('Step 4 of 4'), findsOneWidget);

    await tap(tester, edit('photos'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Step 4 of 4'), findsOneWidget);
    expect(checked, isEmpty);

    await tap(tester, edit('place'));
    expect(find.text('Step 2 of 4'), findsOneWidget);
    await tap(tester, find.text('Continue'));
    expect(find.text('Step 3 of 4'), findsOneWidget);
    await tap(tester, find.text('Continue'));
    expect(checked, hasLength(1));
    expect(find.text('Step 4 of 4'), findsOneWidget);
  });

  testWidgets('system back goes one step back and the draft stays', (
    tester,
  ) async {
    await open(tester, draft: full, at: ReportDraftStep.review);
    for (final step in [3, 2, 1]) {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Step $step of 4'), findsOneWidget);
      expect(
        AppCacheService.instance.activeReportStep,
        ReportDraftStep.values[step - 1],
      );
    }
    expect(AppCacheService.instance.reportDraft!.title, 'Blocked gutter');
    expect(AppCacheService.instance.reportDraft!.region, Region.greaterAccra);
  });

  testWidgets('paused intake lets a person reach the similar reports check '
      'without photos, but asks for them before review', (tester) async {
    MaintenanceStatusService.instance.intake.value = const ReportIntakeStatus(
      reportsPaused: true,
    );
    await open(tester);
    expect(find.text('New reports are paused'), findsOneWidget);
    await tap(tester, find.text('Continue'));
    await tap(tester, find.text('Continue'));
    await tester.enterText(find.byType(TextField).first, 'Blocked gutter');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Check for an existing report'));
    expect(find.textContaining('No open reports match'), findsOneWidget);
    expect(find.text('Step 3 of 4'), findsOneWidget);

    MaintenanceStatusService.instance.intake.value = ReportIntakeStatus.open;
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Continue'));
    expect(find.text('Step 1 of 4'), findsOneWidget);
    expect(find.text('0 of 5 added. 2 more needed.'), findsOneWidget);
  });

  testWidgets('Report sent only promises the authority when one covers it', (
    tester,
  ) async {
    Future<void> show(bool? covered) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ReportSubmittedScreen(
          referenceNumber: 'CV-1',
          reportId: 'r',
          hasMunicipalCoverage: covered,
          assembly: covered == null ? null : 'Ga West',
        ),
      ),
    );
    await show(true);
    expect(find.textContaining("It's with Ga West now"), findsOneWidget);
    for (final covered in [false, null]) {
      await show(covered);
      expect(find.textContaining("It's with Ga West now"), findsNothing);
      expect(find.text('Your report is saved.'), findsOneWidget);
      expect(
        find.textContaining(
          covered == null ? 'which assembly this place' : 'Ga West, which has',
        ),
        findsOneWidget,
      );
    }
  });
}
