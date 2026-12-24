import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../widgets/pending_coverage_notice.dart';
import '../../../widgets/role_sidebar.dart';
import '../widgets/civic_app_chrome.dart';
import '../../../widgets/motion_feedback.dart';
import 'citizen_tab_routes.dart';
import 'report_tracking_screen.dart';

/// Shown once the API confirms a report (Figma 53:240).
class ReportSubmittedScreen extends StatelessWidget {
  const ReportSubmittedScreen({
    super.key,
    this.referenceNumber,
    this.reportId,
    this.hasMunicipalCoverage,
    this.assembly,
  });

  static const String routeName = '/citizen/report-submitted';

  final String? referenceNumber;
  final String? reportId;
  final bool? hasMunicipalCoverage;
  final String? assembly;

  void _go(BuildContext context, int index) {
    final route = switch (index) {
      0 => citizenDashboardTabRoute(context),
      1 => citizenReportsTabRoute(context),
      2 => citizenCreateReportTabRoute(context),
      3 => citizenAlertsTabRoute(context),
      _ => citizenProfileTabRoute(context),
    };
    if (index == 2) {
      Navigator.of(context).pushReplacement(route);
      return;
    }
    Navigator.of(
      context,
    ).pushAndRemoveUntil(route, (route) => index != 0 && route.isFirst);
  }

  void _track(BuildContext context) => Navigator.of(context).pushReplacement(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: ReportTrackingScreen.routeName),
      builder: (_) => ReportTrackingScreen(reportId: reportId!),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final wide = RoleSidebar.showsFor(context);
    final reference = referenceNumber?.trim() ?? '';
    final confirmed =
        reference.isNotEmpty && (reportId?.trim().isNotEmpty ?? false);
    final covered = hasMunicipalCoverage ?? false;

    final message = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (confirmed)
          const SuccessCheck.large()
        else
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerLow,
              shape: BoxShape.circle,
            ),
            child: Icon(
              AppIcons.info,
              color: semantic.actionText,
              size: AppIconSize.xl,
            ),
          ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            confirmed ? 'Report sent' : 'Submission confirmation unavailable',
            textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          !confirmed
              ? 'Check My Reports to see if your report was saved.'
              : covered
              ? "It's with ${assembly ?? 'the right authority'} now. We'll update you as it moves."
              : 'Your report is saved.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (reference.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: AppRadius.allXl,
            ),
            child: Text.rich(
              TextSpan(
                text: 'Reference  ',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                children: [
                  TextSpan(text: reference, style: theme.textTheme.titleSmall),
                ],
              ),
            ),
          ),
        ],
        if (confirmed && !covered) ...[
          const SizedBox(height: AppSpacing.md),
          PendingCoverageNotice(assembly: assembly),
        ],
      ],
    );

    // The main action is last, at the bottom of the stack.
    final home = PressScale(
      child: OutlinedButton(
        onPressed: () => _go(context, 0),
        child: const Text('Back to home'),
      ),
    );
    final next = PressScale(
      child: FilledButton(
        onPressed: () => confirmed ? _track(context) : _go(context, 1),
        child: Text(confirmed ? 'Track this report' : 'My Reports'),
      ),
    );

    if (wide) {
      return Scaffold(
        body: CivicNavFrame(
          nav: CivicBottomNav(
            selectedIndex: 0,
            onDestinationSelected: (index) => _go(context, index),
          ),
          child: Column(
            children: [
              const CivicTopBar(title: 'Report an issue'),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 480),
                      child: Column(
                        children: [
                          message,
                          const SizedBox(height: AppSpacing.lg),
                          Wrap(
                            alignment: WrapAlignment.center,
                            spacing: AppSpacing.sm,
                            runSpacing: AppSpacing.sm,
                            children: [home, next],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xl * 2,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                child: SizedBox(width: double.infinity, child: message),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.md,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  home,
                  const SizedBox(height: AppSpacing.md),
                  next,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
