import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'compact_records.dart';
import 'glass_card.dart';

/// The one chart style's card: title with the icon top right, a one-line
/// takeaway, the chart, and a footer with the range on the left and the
/// total on the right. Same as the web's ChartCard and ChartFooter.
class ChartCard extends StatelessWidget {
  const ChartCard({
    super.key,
    required this.title,
    required this.child,
    this.takeaway,
    this.icon,
    this.info,
    this.range,
    this.total,
  });

  final String title;
  final String? takeaway;
  final IconData? icon;

  /// Explains the chart behind an info button beside the title.
  final String? info;
  final String? range;
  final String? total;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ),
              if (info != null) CompactInfo(title: title, message: info!),
              if (icon != null) ...[
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  icon,
                  size: AppIconSize.md,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ],
          ),
          if (takeaway != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(takeaway!, style: muted),
          ],
          const SizedBox(height: AppSpacing.md),
          child,
          if (range != null || total != null) ...[
            const SizedBox(height: AppSpacing.sm),
            // Range left, total right; on a narrow screen with large text
            // the total wraps under the range instead of overflowing.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.xs,
                children: [
                  if (range != null) Text(range!, style: muted),
                  if (total != null) Text(total!, style: muted),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
