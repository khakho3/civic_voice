import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/maintenance_status_service.dart';
import 'civic_glass_card.dart';

/// Shown on the report form and the review step while a Super Admin has
/// paused new reports. The draft stays; tracking existing reports and
/// confirming an existing issue still work.
class ReportsPausedNotice extends StatelessWidget {
  const ReportsPausedNotice({
    super.key,
    required this.status,
    this.onMyReports,
  });

  final ReportIntakeStatus status;
  final VoidCallback? onMyReports;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppSemanticColors.of(context);
    return Semantics(
      liveRegion: true,
      container: true,
      child: CivicGlassCard(
        borderRadius: AppRadius.allXl,
        backgroundColor: colors.warning.withValues(alpha: 0.10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(AppIcons.reportsPaused, color: colors.warningText),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'New reports are paused',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: AppFontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              status.message ??
                  'The CivicVoice team has paused new reports for a short time.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Your draft is saved, and you can still track your reports or confirm an existing issue.',
              style: theme.textTheme.bodySmall,
            ),
            if (onMyReports != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Align(
                alignment: Alignment.centerLeft,
                child: PressScale(child: OutlinedButton(
                  onPressed: onMyReports,
                  child: const Text('My Reports'),
                )),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
