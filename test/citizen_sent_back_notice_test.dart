import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/report_tracking_screen.dart';
import 'package:civic_voice/widgets/journey_history.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(CivicReport report) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(body: ReportTrackingDetails(report: report)),
);

void main() {
  setUp(() => ReportHistoryCard.debugLoader = (_) async => const []);
  tearDown(() => ReportHistoryCard.debugLoader = null);

  testWidgets(
    'a completion sent back tells the reporter why it is in progress again',
    (tester) async {
      await tester.pumpWidget(
        _host(
          const CivicReport(
            id: 'r1',
            referenceNumber: 'CV-1',
            title: 'Loose drain cover',
            location: 'Madina',
            timeLabel: 'Today',
            status: ReportStatus.inProgress,
            sendBackReason: 'The cover is still loose.',
          ),
        ),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey('citizen-sent-back-notice')),
        findsOneWidget,
      );
      expect(find.text('Sent back to the team'), findsOneWidget);
      expect(find.text('Reason: The cover is still loose.'), findsOneWidget);
    },
  );

  testWidgets('no notice once the work is resubmitted or without a send-back', (
    tester,
  ) async {
    for (final report in const [
      CivicReport(
        id: 'r2',
        referenceNumber: 'CV-2',
        title: 'Loose drain cover',
        location: 'Madina',
        timeLabel: 'Today',
        status: ReportStatus.pendingApproval,
        sendBackReason: 'The cover is still loose.',
      ),
      CivicReport(
        id: 'r3',
        referenceNumber: 'CV-3',
        title: 'Pothole',
        location: 'Madina',
        timeLabel: 'Today',
        status: ReportStatus.inProgress,
      ),
    ]) {
      await tester.pumpWidget(_host(report));
      await tester.pump();
      expect(
        find.byKey(const ValueKey('citizen-sent-back-notice')),
        findsNothing,
      );
    }
  });
}
