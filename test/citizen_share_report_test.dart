import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/report_tracking_screen.dart';
import 'package:civic_voice/widgets/journey_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUp(() => ReportHistoryCard.debugLoader = (_) async => const []);
  tearDown(() => ReportHistoryCard.debugLoader = null);

  testWidgets('a citizen can share only when the server says so, and the text '
      'names the area, not the address', (tester) async {
    tester.view.physicalSize = const Size(800, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const channel = MethodChannel('dev.fluttercommunity.plus/share');
    final shared = <Object?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      shared.add(call.arguments);
      return 'com.example.target';
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    Future<void> show(ReportStatus status, bool canShare) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: ReportTrackingDetails(
              report: CivicReport(
                id: 'r1',
                referenceNumber: 'CV-1',
                title: 'Loose drain cover',
                location: '12 Private Lane',
                community: 'Madina',
                assembly: 'La Nkwantanang Madina',
                timeLabel: 'Today',
                status: status,
                canShare: canShare,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await show(ReportStatus.submitted, false);
    expect(find.text('Share this report'), findsNothing);
    expect(find.byKey(const ValueKey('citizen-share-top')), findsNothing);
    expect(find.text('Change this report'), findsOneWidget);

    await show(ReportStatus.underReview, true);
    expect(find.text('Change this report'), findsNothing);
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(find.text('Summary shared.'), findsOneWidget);
    expect(
      '$shared',
      contains('Loose drain cover in Madina is being reviewed'),
    );
    expect('$shared', isNot(contains('Private Lane')));
    expect('$shared', contains('https://civicvoice.eraaxis.com/case/CV-1'));
    // The same share from the top right of the report.
    await tester.tap(find.byKey(const ValueKey('citizen-share-top')));
    await tester.pumpAndSettle();
    expect(shared, hasLength(2));
  });

  test('the server answer survives a kept copy and defaults to no', () {
    const base = {'id': 'r', 'status': 'underReview'};
    expect(CivicReport.fromMap(base).canShare, isFalse);
    final report = CivicReport.fromMap({...base, 'canShare': true});
    expect(CivicReport.fromMap(report.toMap()).canShare, isTrue);
  });
}
