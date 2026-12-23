import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/compact_records.dart';
import 'package:civic_voice/widgets/motion_feedback.dart';
import 'package:civic_voice/widgets/profile_status_banner.dart';
import 'package:civic_voice/widgets/report_detail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> show(WidgetTester tester, Widget child, {bool still = false}) =>
      tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Scaffold(body: Center(child: child)),
          ),
        ),
      );
  double opacity(WidgetTester tester) => tester
      .widget<Opacity>(
        find.descendant(
          of: find.byType(SuccessCheck),
          matching: find.byType(Opacity),
        ),
      )
      .opacity;

  testWidgets('fades in once and then stays', (tester) async {
    await show(tester, const SuccessCheck.large());
    expect(opacity(tester), 0);
    await tester.pump(const Duration(milliseconds: 100));
    expect(opacity(tester), inExclusiveRange(0, 1));
    await tester.pumpAndSettle();
    expect(opacity(tester), 1);
    expect(tester.getSize(find.byType(SuccessCheck)), const Size.square(72));
  });

  testWidgets('shows the finished mark at once under reduced motion', (
    tester,
  ) async {
    await show(tester, const SuccessCheck(), still: true);
    await tester.pump();
    expect(opacity(tester), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a finished step shows it; sent back and failed do not', (
    tester,
  ) async {
    await show(tester, const ReportDone(title: 'Team assigned', actions: []));
    expect(find.byType(SuccessCheck), findsOneWidget);
    await show(
      tester,
      const ReportDone(
        icon: AppIcons.statusSentBack,
        title: 'Sent back',
        actions: [],
      ),
    );
    expect(find.byType(SuccessCheck), findsNothing);
    expect(find.byIcon(AppIcons.statusSentBack), findsOneWidget);
  });

  testWidgets('saved banners and cards use the same check', (tester) async {
    await show(
      tester,
      const Column(
        children: [
          ProfileStatusBanner(tone: ProfileBannerTone.success, title: 'Saved'),
          ProfileStatusBanner(tone: ProfileBannerTone.error, title: 'Failed'),
          CompactAlertCard(tone: CompactTone.success, title: 'Alert resolved'),
          CompactAlertCard(title: 'Not saved'),
        ],
      ),
    );
    expect(find.byType(SuccessCheck), findsNWidgets(2));
  });
}
