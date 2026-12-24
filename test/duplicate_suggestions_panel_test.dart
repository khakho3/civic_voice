import 'package:civic_voice/features/municipal/widgets/duplicate_suggestions_panel.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/widgets/report_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
// Only the fake map in this file needs it; it comes with google_maps_flutter.
// ignore: depend_on_referenced_packages
import 'package:google_maps_flutter_platform_interface/google_maps_flutter_platform_interface.dart'
    hide Marker, MarkerId;

Map<String, dynamic> _row(
  String id,
  String ref,
  String title,
  String status, {
  int distance = 40,
  int days = 2,
  String? resolvedAt,
}) => {
  'id': id,
  'publicReference': ref,
  'title': title,
  'status': status,
  'distanceMeters': distance,
  'daysApart': days,
  'resolvedAt': ?resolvedAt,
  'latitude': 5.56,
  'longitude': -0.2,
  // Never shown, even if the API sent it by mistake.
  'citizen': {'fullName': 'Ama Mensah', 'phone': '+233200000001'},
};

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

class _Maps extends GoogleMapsFlutterPlatform {
  @override
  Widget buildViewWithConfiguration(
    int creationId,
    void Function(int) onPlatformViewCreated, {
    required MapWidgetConfiguration widgetConfiguration,
    MapConfiguration mapConfiguration = const MapConfiguration(),
    MapObjects mapObjects = const MapObjects(),
  }) => const SizedBox.expand();
}

void main() {
  setUpAll(() => GoogleMapsFlutterPlatform.instance = _Maps());

  final rows = [
    _row(
      'orig',
      'CV-ORIG',
      'Blocked drain',
      'UNDER_REVIEW',
      distance: 62,
      days: 3,
    ),
    _row(
      'fixd',
      'CV-FIXD',
      'Drain choked',
      'RESOLVED',
      distance: 110,
      days: 20,
      resolvedAt: '2026-12-12T09:00:00.000Z',
    ),
    _row('gone', 'CV-GONE', 'Rejected one', 'REJECTED'),
  ];

  testWidgets('the reviewer can dismiss one and combine into another', (
    tester,
  ) async {
    final calls = <String>[];
    var combined = false;
    await tester.pumpWidget(
      _host(
        DuplicateSuggestionsPanel(
          reportId: 'mine',
          canAct: true,
          loader: (_) async => rows,
          dismiss: (id, other) async => calls.add('dismiss $id $other'),
          combine: (id, other) async => calls.add('combine $id $other'),
          onCombined: () => combined = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('CV-ORIG · 62 m apart · 3 days apart · Under Review'),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'CV-FIXD · 110 m apart · 20 days apart · Fixed on 12 Dec',
      ),
      findsOneWidget,
    );
    expect(find.text('Rejected one'), findsNothing);
    expect(find.textContaining('Ama'), findsNothing);
    expect(find.textContaining('+233'), findsNothing);

    await tester.tap(find.text('Different issue').last);
    await tester.pumpAndSettle();
    expect(calls, ['dismiss mine fixd']);
    expect(find.text('Drain choked'), findsNothing);

    await tester.tap(find.text('Same issue: combine'));
    await tester.pumpAndSettle();
    expect(find.text('Combine with CV-ORIG?'), findsOneWidget);
    await tester.tap(find.text('Combine'));
    await tester.pumpAndSettle();
    expect(calls.last, 'combine mine orig');
    expect(combined, isTrue);
  });

  testWidgets(
    'other officers see the list but cannot act; empty shows nothing',
    (tester) async {
      await tester.pumpWidget(
        _host(
          DuplicateSuggestionsPanel(
            reportId: 'mine',
            canAct: false,
            loader: (_) async => rows,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Blocked drain'), findsOneWidget);
      expect(find.text('Same issue: combine'), findsNothing);
      expect(find.text('Different issue'), findsNothing);

      await tester.pumpWidget(
        _host(
          DuplicateSuggestionsPanel(
            key: const ValueKey('empty'),
            reportId: 'other',
            canAct: true,
            loader: (_) async => const [],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('duplicate-suggestions')), findsNothing);
    },
  );

  testWidgets('shows the other report\'s first photo when it has one', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        DuplicateSuggestionsPanel(
          reportId: 'mine',
          canAct: false,
          loader: (_) async => [
            // As a local API sends it.
            {
              ...rows.first,
              'firstPhotoUrl': 'http://localhost:4000/uploads/one.jpg',
            },
            rows[1],
          ],
        ),
      ),
    );
    await tester.pump();
    final photo = find.byType(ReportPhoto);
    expect(
      tester.widget<ReportPhoto>(photo).path,
      ApiClient.assetUrl('/uploads/one.jpg'),
    );
    expect(find.bySemanticsLabel('First photo of CV-ORIG'), findsOneWidget);
    expect(tester.getSize(photo).height, greaterThan(140));
    // Tests have no network: a photo that can't load leaves no empty box.
    await tester.runAsync(() => Future<void>.delayed(Durations.short4));
    await tester.pumpAndSettle();
    expect(tester.getSize(photo).height, 0);
    expect(find.bySemanticsLabel('First photo of CV-ORIG'), findsNothing);
  });

  testWidgets('any officer can open one map at a time', (tester) async {
    await tester.pumpWidget(
      _host(
        DuplicateSuggestionsPanel(
          reportId: 'mine',
          canAct: false,
          loader: (_) async => rows,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GoogleMap), findsNothing);
    await tester.tap(find.text('View on map').first);
    await tester.pump();
    final map = tester.widget<GoogleMap>(find.byType(GoogleMap));
    expect(map.markers.single.position, const LatLng(5.56, -0.2));
    expect(find.text('Hide map'), findsOneWidget);

    await tester.tap(find.text('View on map'));
    await tester.pump();
    expect(find.byType(GoogleMap), findsOneWidget);
    await tester.tap(find.text('Hide map'));
    await tester.pump();
    expect(find.byType(GoogleMap), findsNothing);
  });

  group('Combined notice', () {
    Future<void> show(
      WidgetTester tester, {
      required DateTime at,
      Future<void> Function(String)? undo,
      Future<void> Function()? onUndone,
    }) async {
      await tester.pumpWidget(
        _host(
          CombinedNotice(
            reportId: 'mine',
            combinedAt: at,
            loadReference: (_) async => 'CV-ORIG',
            undo: undo,
            onUndone: onUndone,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('names the original and undoes within 7 days', (tester) async {
      final calls = <String>[];
      await show(
        tester,
        at: DateTime.now().subtract(const Duration(days: 6)),
        undo: (id) async => calls.add('undo $id'),
        onUndone: () async => calls.add('reload'),
      );
      expect(find.textContaining('Combined with CV-ORIG on '), findsOneWidget);
      await tester.tap(find.text('Undo combine'));
      await tester.pumpAndSettle();
      expect(calls, ['undo mine', 'reload']);
    });

    testWidgets('has no undo after 7 days', (tester) async {
      await show(tester, at: DateTime.now().subtract(const Duration(days: 8)));
      expect(find.textContaining('Combined with CV-ORIG'), findsOneWidget);
      expect(find.text('Undo combine'), findsNothing);
    });

    testWidgets('says why the server refused', (tester) async {
      await show(
        tester,
        at: DateTime.now(),
        undo: (_) async => throw const ApiException(
          statusCode: 409,
          message: 'This report is not combined with another.',
        ),
        onUndone: () async => fail('nothing was undone'),
      );
      await tester.tap(find.text('Undo combine'));
      await tester.pumpAndSettle();
      expect(
        find.text('This report is not combined with another.'),
        findsOneWidget,
      );
      expect(find.text('Undo combine'), findsOneWidget);
    });
  });
}
