import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Tells a citizen why nobody is on their saved report yet, on the receipt and
/// on the report page. Two different cases: the assembly is known but has no
/// officer, or the assembly itself isn't known. The server works it out on
/// every read, so this goes away once an officer joins.
class PendingCoverageNotice extends StatelessWidget {
  const PendingCoverageNotice({super.key, this.assembly});

  final String? assembly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: AppRadius.allMd,
        border: Border.all(color: AppColors.warning.withValues(alpha: 0.24)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(AppIcons.info, color: AppColors.warning),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              assembly == null || assembly!.isEmpty
                  ? "We couldn't tell which assembly this place belongs to. "
                        'Your report is saved, and an admin will send it to '
                        'the right one.'
                  : 'This report belongs to $assembly, which has no officer '
                        'on CivicVoice yet. It is saved and will be there '
                        "when one joins. You don't need to do anything.",
              style: theme.textTheme.bodySmall?.copyWith(
                color: AppSemanticColors.of(context).warningText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
