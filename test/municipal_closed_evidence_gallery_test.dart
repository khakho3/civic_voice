import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:civic_voice/features/municipal/screens/municipal_report_progress_screen.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/models/resolved_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_resolution_details_screen.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/widgets/evidence_image_viewer.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final pending in [false, true]) {
    testWidgets(
      'Report Progress opens original evidence separately from completion photos pending=$pending',
      (tester) async {
        tester.view.physicalSize = const Size(390, 1400);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final directory = MunicipalReportDirectory.instance;
        final previous = directory.reports.value;
        addTearDown(() => directory.reports.value = previous);
        const originals = [
          'https://example.invalid/report-a.jpg',
          'https://example.invalid/report-b.jpg',
        ];
        const completion = 'https://example.invalid/completion.jpg';
        directory.reports.value = [
          IncomingReportItem.fromApi({
            'id': 'report-progress-fixture',
            'publicReference': 'CV-PROGRESS',
            'title': 'Drain repair',
            'status': pending ? 'PENDING_APPROVAL' : 'IN_PROGRESS',
            'photoUrls': originals,
            if (pending) 'resolutionPhotoUrls': [completion],
            if (pending) 'resolutionNotes': 'Work completed.',
          }),
        ];
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: const MunicipalReportProgressScreen(
              referenceId: 'CV-PROGRESS',
            ),
          ),
        );
        await tester.pumpAndSettle();
        Finder photo(String label) => find.bySemanticsLabel(RegExp(label));
        expect(find.text('Photos (2)'), findsOneWidget);
        expect(photo('^Report photo 1 of 2'), findsOneWidget);
        expect(
          photo('^Completion photo 2 of 2, after'),
          pending ? findsOneWidget : findsNothing,
        );
        await tester.ensureVisible(photo('^Report photo 2 of 2'));
        await tester.tap(photo('^Report photo 2 of 2'));
        await tester.pumpAndSettle();
        final viewer = tester.widget<EvidenceImageViewer>(
          find.byType(EvidenceImageViewer),
        );
        expect(viewer.initialIndex, 1);
        expect(viewer.imagePaths, originals);
        expect(tester.takeException(), isNull);
      },
    );
  }
  for (final rejected in [false, true]) {
    for (final dark in [false, true]) {
      testWidgets(
        'municipal closed evidence opens at selected photo and swipes rejected=$rejected dark=$dark',
        (tester) async {
          tester.view.physicalSize = const Size(390, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final data = ResolvedReportItem(
            referenceId: 'CV-TEST',
            title: 'Drain repair',
            locationLabel: 'Test location',
            resolvedDate: DateTime(2026, 10, 23),
            resolvedTimeLabel: '12:00',
            durationDays: 1,
            slaPercent: 100,
            evidencePhotoCount: 3,
            resolutionNote: 'Recorded outcome.',
            status: rejected ? ReportStatus.rejected : ReportStatus.resolved,
            evidencePhotoUrls: const [
              'https://example.invalid/a.jpg',
              'https://example.invalid/b.jpg',
              'https://example.invalid/c.jpg',
            ],
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.dark : AppTheme.light,
              home: MunicipalResolutionDetailsScreen(data: data),
            ),
          );
          await tester.pumpAndSettle();
          final selected = find.bySemanticsLabel(
            RegExp(
              rejected ? 'Report photo 2 of 3' : 'Completion photo 2 of 3',
            ),
          );
          await tester.ensureVisible(selected);
          await tester.tap(selected);
          await tester.pumpAndSettle();
          expect(find.byType(EvidenceImageViewer), findsOneWidget);
          expect(find.text('2 / 3'), findsOneWidget);
          await tester.drag(find.byType(PageView), const Offset(-500, 0));
          await tester.pumpAndSettle();
          expect(find.text('3 / 3'), findsOneWidget);
          await tester.tap(find.byTooltip('Close'));
          await tester.pumpAndSettle();
          expect(find.byType(EvidenceImageViewer), findsNothing);
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
}
