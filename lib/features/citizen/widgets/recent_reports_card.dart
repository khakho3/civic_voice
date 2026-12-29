import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../utils/time_ago.dart';
import '../../../widgets/status_badge.dart';
import '../models/civic_report.dart';
import 'civic_glass_card.dart';

/// Home's latest reports in one card, laid out like the admins' Recent
/// activity: the stage, the title, what it is about and when it was sent.
/// The place stays on the report itself. Same as the web's RecentReports.
class RecentReportsCard extends StatelessWidget {
  const RecentReportsCard({
    super.key,
    required this.reports,
    required this.onOpen,
    this.onViewAll,
    this.onCreateReport,
    this.now,
    this.limit = 3,
  });

  final List<CivicReport> reports;
  final ValueChanged<CivicReport> onOpen;
  final VoidCallback? onViewAll;

  /// Offered while there are no reports yet.
  final VoidCallback? onCreateReport;
  final DateTime? now;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rows = reports.take(limit).toList();
    return CivicGlassCard(
      // The "View all" row brings its own space above the heading.
      padding: rows.isEmpty
          ? const EdgeInsets.all(AppSpacing.md)
          : const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.md,
              AppSpacing.sm,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Recent Reports',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              if (rows.isNotEmpty)
                PressScale(
                  child: TextButton(
                    onPressed: onViewAll,
                    // Ends in line with the badges under it.
                    style: TextButton.styleFrom(
                      padding: const EdgeInsetsDirectional.only(
                        start: AppSpacing.md,
                      ),
                    ),
                    child: const Text('View all'),
                  ),
                ),
            ],
          ),
          if (rows.isEmpty)
            _NoReportsYet(onCreateReport: onCreateReport)
          else
            for (var i = 0; i < rows.length; i++) ...[
              if (i > 0)
                Divider(
                  height: 1,
                  color: AppSemanticColors.of(context).glassBorder,
                ),
              _ReportRow(report: rows[i], now: now, onTap: onOpen),
            ],
        ],
      ),
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({required this.report, required this.onTap, this.now});

  final CivicReport report;
  final ValueChanged<CivicReport> onTap;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sent = report.submittedAt;
    final meta = [
      if (report.category.trim().isNotEmpty) report.category.trim(),
      sent == null ? report.timeLabel : timeAgo(sent, now: now),
    ].where((part) => part.isNotEmpty).join(' · ');
    final badge = ReportStatusPill(
      label: report.statusLabel,
      color: report.status.color,
      maxLines: 2,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        // Small phones and large text have no room beside the title.
        final stacked =
            constraints.maxWidth < 280 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.3;
        return Semantics(
          button: true,
          child: InkWell(
            key: ValueKey('recent-report-${report.id}'),
            onTap: () => onTap(report),
            borderRadius: AppRadius.allXs,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: AppSpacing.sm + AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    report.status.icon,
                    size: AppIconSize.md,
                    color: AppSemanticColors.of(
                      context,
                    ).foregroundFor(report.status.color),
                  ),
                  const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          report.title,
                          style: theme.textTheme.labelLarge,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (meta.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs / 2),
                          Text(
                            meta,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                        if (stacked) ...[
                          const SizedBox(height: AppSpacing.xs),
                          badge,
                        ],
                      ],
                    ),
                  ),
                  if (!stacked) ...[
                    const SizedBox(width: AppSpacing.sm),
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: constraints.maxWidth * .4,
                      ),
                      child: badge,
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _NoReportsYet extends StatelessWidget {
  const _NoReportsYet({required this.onCreateReport});

  final VoidCallback? onCreateReport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppIconSize.xl,
            height: AppIconSize.xl,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: AppRadius.allLg,
            ),
            child: Icon(
              AppIcons.empty,
              color: AppSemanticColors.of(context).actionText,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('No reports yet', style: theme.textTheme.titleSmall),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Your first report will appear here after submission.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.md),
                PressScale(
                  child: FilledButton(
                    onPressed: onCreateReport,
                    child: const Text('Report Now'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
