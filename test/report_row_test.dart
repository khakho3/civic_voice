import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/ministry/models/ministry_reports_data.dart';
import 'package:civic_voice/features/ministry/screens/ministry_reports_screen.dart';
import 'package:civic_voice/models/region.dart';
import 'package:civic_voice/widgets/report_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Real widths matter here, and the test font is twice as wide.
  setUpAll(() async {
    final fonts = FontLoader(AppTypography.fontFamily);
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      fonts.addFont(rootBundle.load('assets/fonts/Inter-$weight.ttf'));
    }
    await fonts.load();
  });

  for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
    testWidgets('row keeps its status and date at width $width and '
        'scale $scale', (WidgetTester tester) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const title =
          'Long drainage obstruction report requiring confirmation from the assembly';
      const date = 'Yesterday';

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const MinistryReportsScreen(
            data: MinistryReportsData(
              reports: [
                ReportSummaryItem(
                  title: title,
                  municipality: 'Accra Metropolitan',
                  region: Region.greaterAccra,
                  category: 'Sanitation',
                  status: ReportStatus.pendingApproval,
                  dateLabel: date,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final row = tester.getRect(find.byType(ReportRow));
      final statusFinder = find.text('Awaiting Confirmation');
      final heading = tester.getRect(find.text(title));
      final when = tester.getRect(find.text(date));
      expect(heading.overlaps(tester.getRect(statusFinder)), isFalse);
      expect(when.top, greaterThanOrEqualTo(heading.bottom));
      expect(when.right, lessThan(row.right));
      expect(
        tester.renderObject<RenderParagraph>(find.text(date)).didExceedMaxLines,
        isFalse,
      );
      expect(
        tester.renderObject<RenderParagraph>(statusFinder).didExceedMaxLines,
        isFalse,
      );
      expect(tester.takeException(), isNull);
    });
  }
}
