import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_dashboard_screen.dart';
import 'package:civic_voice/features/citizen/services/location_service.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/features/citizen/widgets/near_you_section.dart';
import 'package:civic_voice/features/citizen/widgets/nearby_seconding_card.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Location extends LocationService {
  const _Location(this.status);
  final LocationAccessStatus status;

  @override
  Future<LocationAccessStatus> checkAccessStatus({
    required bool requestPermission,
  }) async => status;

  @override
  Future<LocationAccessResult> requestCurrentPosition() async =>
      LocationAccessResult(
        status: status,
        position: status == LocationAccessStatus.ready
            ? Position(
                longitude: -0.2,
                latitude: 5.6,
                timestamp: DateTime.now(),
                accuracy: 5,
                altitude: 0,
                altitudeAccuracy: 0,
                heading: 0,
                headingAccuracy: 0,
                speed: 0,
                speedAccuracy: 0,
              )
            : null,
      );
}

const _nearby = [
  NearbySecondingReport(
    id: 'near-1',
    reference: 'CV-2026-000101',
    title: 'Broken streetlight',
    category: 'Street Lighting',
    distanceMeters: 80,
    seconderCount: 2,
    latitude: 5.6006,
    longitude: -0.2002,
  ),
  NearbySecondingReport(
    id: 'near-2',
    reference: 'CV-2026-000102',
    title: 'Blocked drain',
    category: 'Drainage',
    distanceMeters: 210,
    seconderCount: 0,
    latitude: 5.5990,
    longitude: -0.1985,
  ),
];

const _ownReport = CivicReport(
  id: 'own-1',
  referenceNumber: 'CV-2026-OWN',
  title: 'Pothole on Ring Road',
  location: 'Ring Road',
  timeLabel: 'Today',
  status: ReportStatus.submitted,
);

Future<void> _pumpHome(
  WidgetTester tester, {
  required LocationAccessStatus status,
  required List<CivicReport> reports,
}) async {
  final crud = ReportCrudService.instance;
  final previous = crud.reports.value;
  addTearDown(() => crud.reports.value = previous);
  crud.reports.value = reports;
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: CitizenDashboardScreen(
        locationService: _Location(status),
        nearbySecondingLoader: (_, _) async => _nearby,
      ),
    ),
  );
  // The ring moves for as long as the map shows, so nothing settles.
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 120));
  }
}

void main() {
  testWidgets('Near you takes the big card for citizens with reports', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      status: LocationAccessStatus.ready,
      reports: const [_ownReport],
    );

    expect(find.text('Near you'), findsOneWidget);
    expect(find.text('Broken streetlight'), findsOneWidget);
    expect(find.text('Street Lighting · 80 m · 2 backing'), findsOneWidget);
    expect(find.text('See all'), findsOneWidget);
    expect(find.text('Report a Community Issue'), findsNothing);
    // The single confirm card would repeat what Near you lists.
    expect(find.byType(NearbySecondingCard), findsNothing);
  });

  testWidgets(
    'Switched off on another device, Home goes back to the big card',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final cache = AppCacheService.instance;
      await cache.initialize(accountId: 'near-you');
      addTearDown(() => cache.storeAccountNearbyReportsChoice(null));
      await _pumpHome(
        tester,
        status: LocationAccessStatus.ready,
        reports: const [_ownReport],
      );
      expect(find.text('Near you'), findsOneWidget);

      await cache.storeAccountNearbyReportsChoice(false);
      await tester.pump();
      expect(find.text('Near you'), findsNothing);
      expect(find.text('Report a Community Issue'), findsOneWidget);
      expect(find.byType(NearbySecondingCard), findsNothing);

      await cache.storeAccountNearbyReportsChoice(true);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Near you'), findsOneWidget);
      expect(find.text('Broken streetlight'), findsOneWidget);
    },
  );

  for (final still in [false, true]) {
    testWidgets(
      'The ring ${still ? 'stays away with reduced motion' : 'moves out'}',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: still),
              child: const Scaffold(body: NearYouMap(reports: _nearby)),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 450));
        expect(tester.binding.transientCallbackCount, still ? 0 : 1);
      },
    );
  }

  for (final reports in [_nearby, const <NearbySecondingReport>[]]) {
    testWidgets('The ring reaches 300 m, ${reports.length} around', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(body: NearYouMap(reports: reports)),
        ),
      );
      final map = find.descendant(
        of: find.byType(NearYouSweep),
        matching: find.byType(CustomPaint),
      );
      final radius = tester.getSize(map).height * 0.43;
      await tester.pump(const Duration(milliseconds: 3000));
      // 3 s of the 3.2 s the ring takes. The first circle is the You halo.
      final scale = 0.08 + 0.92 * 3 / 3.2;
      expect(
        tester.renderObject(map),
        paints
          ..circle()
          ..circle(radius: radius * scale)
          ..circle(radius: radius * scale - scale),
      );
    });
  }

  testWidgets('The ring rests while the map is scrolled away', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: ListView(
            children: const [
              SizedBox(width: 800, child: NearYouMap(reports: _nearby)),
              SizedBox(height: 3000),
            ],
          ),
        ),
      ),
    );
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.transientCallbackCount, 1);
    scroll.position.jumpTo(500);
    await tester.pump();
    expect(find.byType(NearYouSweep, skipOffstage: false), findsOneWidget);
    expect(tester.binding.transientCallbackCount, 0);
    scroll.position.jumpTo(0);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 1);
  });

  testWidgets('New citizens keep the big report card', (tester) async {
    await _pumpHome(
      tester,
      status: LocationAccessStatus.ready,
      reports: const [],
    );

    expect(find.text('Report a Community Issue'), findsOneWidget);
    expect(find.text('Near you'), findsNothing);
  });

  testWidgets('Blocked location shows in the card with Open settings', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      status: LocationAccessStatus.permissionDeniedForever,
      reports: const [_ownReport],
    );
    // The dashboard's own location dialog opens first; close it.
    await tester.tap(find.text('Not Now').last, warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(find.text('Location is blocked'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
    expect(find.text('Broken streetlight'), findsNothing);
  });

  Widget section(NearYouStatus status, VoidCallback onFix) => MaterialApp(
    theme: AppTheme.dark,
    home: Scaffold(
      body: SingleChildScrollView(
        child: NearYouSection(
          status: status,
          reports: _nearby,
          onOpen: (_) {},
          onSeeAll: () {},
          onFix: onFix,
        ),
      ),
    ),
  );

  for (final (status, title, action) in [
    (NearYouStatus.ask, 'Location is off', 'Allow location'),
    (NearYouStatus.gpsOff, 'Location is off', 'Turn on location'),
    (NearYouStatus.blocked, 'Location is blocked', 'Open settings'),
    (NearYouStatus.failed, "We couldn't find you", 'Try again'),
  ]) {
    testWidgets('Near you $status keeps the card and its one action', (
      tester,
    ) async {
      var fixed = 0;
      await tester.pumpWidget(section(status, () => fixed++));

      expect(find.text(title), findsOneWidget);
      expect(find.text('See all'), findsNothing);
      await tester.tap(find.text(action));
      expect(fixed, 1);
    });
  }

  testWidgets('Near you fits a small phone at large text', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 900),
          textScaler: TextScaler.linear(1.3),
        ),
        child: section(NearYouStatus.loaded, () {}),
      ),
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(320, 900),
          textScaler: TextScaler.linear(1.3),
        ),
        child: section(NearYouStatus.blocked, () {}),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Near you shows a long title in full on a small phone', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final title = 'Blocked drain by the market '.padRight(120, 'again ');
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: NearYouSection(
              status: NearYouStatus.loaded,
              reports: [
                NearbySecondingReport(
                  id: 'near-long',
                  reference: 'CV-2026-000103',
                  title: title,
                  category: 'Street Lighting',
                  distanceMeters: 120,
                  seconderCount: 2,
                ),
              ],
              onOpen: (_) {},
              onSeeAll: () {},
              onFix: () {},
            ),
          ),
        ),
      ),
    );
    final text = tester.renderObject<RenderParagraph>(find.text(title));
    expect(text.didExceedMaxLines, isFalse);
    expect(text.size.height, greaterThan(40));
    expect(tester.takeException(), isNull);
  });

  testWidgets('nothing nearby says so and offers Report an issue', (
    tester,
  ) async {
    var reported = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: NearYouSection(
              status: NearYouStatus.loaded,
              reports: const [],
              onOpen: (_) {},
              onSeeAll: () {},
              onFix: () {},
              onReport: () => reported++,
            ),
          ),
        ),
      ),
    );
    expect(find.text('Nothing reported near you'), findsOneWidget);
    expect(find.text('See all'), findsNothing);
    expect(find.byType(NearYouMap), findsOneWidget);
    await tester.ensureVisible(find.text('Report an issue'));
    await tester.tap(find.text('Report an issue'));
    expect(reported, 1);
  });

  /// The card on a page with something under it, in [status].
  Widget opening(
    NearYouStatus status, {
    List<NearbySecondingReport> reports = _nearby,
    bool still = false,
  }) => MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: still),
      child: Scaffold(
        body: SingleChildScrollView(
          child: Column(
            children: [
              NearYouSection(
                status: status,
                reports: reports,
                onOpen: (_) {},
                onSeeAll: () {},
                onFix: () {},
                onReport: () {},
              ),
              const Text('What is below'),
            ],
          ),
        ),
      ),
    ),
  );

  double below(WidgetTester tester) =>
      tester.getTopLeft(find.text('What is below')).dy;

  double seen(WidgetTester tester, String text) => tester
      .widget<FadeTransition>(
        find
            .ancestor(
              of: find.text(text),
              matching: find.byType(FadeTransition),
            )
            .first,
      )
      .opacity
      .value;

  // The ring never rests, so these step through time instead of settling.
  for (final (name, status, reports, text) in [
    ('reports', NearYouStatus.loaded, _nearby, 'Broken streetlight'),
    (
      'nothing nearby',
      NearYouStatus.loaded,
      const <NearbySecondingReport>[],
      'Report an issue',
    ),
    (
      'location off',
      NearYouStatus.ask,
      const <NearbySecondingReport>[],
      'Allow location',
    ),
    (
      'a failed check',
      NearYouStatus.failed,
      const <NearbySecondingReport>[],
      'Try again',
    ),
  ]) {
    testWidgets('The card opens softly to $name', (tester) async {
      await tester.pumpWidget(opening(NearYouStatus.loading));
      await tester.pump(const Duration(milliseconds: 400));
      final closed = below(tester);
      final map = tester.getTopLeft(find.byType(NearYouSweep)).dy;

      await tester.pumpWidget(opening(status, reports: reports));
      await tester.pump();
      expect(below(tester), closeTo(closed, 0.5));
      expect(seen(tester, text), closeTo(0, 0.01));
      if (status == NearYouStatus.loaded) {
        expect(tester.getTopLeft(find.byType(NearYouSweep)).dy, map);
      }

      var last = closed;
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 30));
        expect(below(tester), greaterThan(last));
        last = below(tester);
      }
      await tester.pump(const Duration(milliseconds: 200));
      final open = below(tester);
      expect(open, greaterThan(last));
      expect(seen(tester, text), 1);
      await tester.pump(const Duration(milliseconds: 300));
      expect(below(tester), open);
    });
  }

  testWidgets('The card turns from where it is when the answer changes', (
    tester,
  ) async {
    await tester.pumpWidget(opening(NearYouStatus.loading));
    final closed = below(tester);
    await tester.pumpWidget(opening(NearYouStatus.loaded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    final halfway = below(tester);
    expect(halfway, greaterThan(closed));

    await tester.pumpWidget(opening(NearYouStatus.loading));
    await tester.pump();
    expect(below(tester), closeTo(halfway, 0.5));
    await tester.pump(const Duration(milliseconds: 60));
    expect(below(tester), lessThan(halfway));
    await tester.pump(const Duration(milliseconds: 300));
    expect(below(tester), closed);
  });

  testWidgets('A refresh that finds the same moves nothing', (tester) async {
    await tester.pumpWidget(opening(NearYouStatus.loaded));
    final open = below(tester);
    await tester.pumpWidget(
      opening(NearYouStatus.loaded, reports: [..._nearby]),
    );
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(below(tester), open);
      expect(seen(tester, 'Broken streetlight'), 1);
    }
  });

  testWidgets('With reduced motion the card just appears', (tester) async {
    await tester.pumpWidget(opening(NearYouStatus.loading, still: true));
    final closed = below(tester);
    await tester.pumpWidget(opening(NearYouStatus.loaded, still: true));
    await tester.pump();
    final open = below(tester);
    expect(open, greaterThan(closed));
    expect(seen(tester, 'Broken streetlight'), 1);
    await tester.pump(const Duration(milliseconds: 300));
    expect(below(tester), open);
  });

  testWidgets('Coming back to the app keeps the list up while it checks', (
    tester,
  ) async {
    await _pumpHome(
      tester,
      status: LocationAccessStatus.ready,
      reports: const [_ownReport],
    );
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Checking near you…'), findsNothing);
      expect(find.text('Broken streetlight'), findsOneWidget);
    }
  });
}
