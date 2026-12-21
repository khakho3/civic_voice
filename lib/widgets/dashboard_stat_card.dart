import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'glass_card.dart';

/// The shared icon, value and label hierarchy used by role dashboards.
class DashboardStatCard extends StatelessWidget {
  const DashboardStatCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    required this.accentColor,
    this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accentColor;

  /// When set the card is a toggle: it filters the list under it, and
  /// [selected] draws the gold outline and reports the state to screen
  /// readers.
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final card = GlassCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      onTap: onTap,
      border: selected
          ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppIconSize.lg,
            height: AppIconSize.lg,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.12),
              borderRadius: AppRadius.allSm,
            ),
            child: Icon(
              icon,
              size: AppIconSize.sm + 2,
              color: AppSemanticColors.of(context).foregroundFor(accentColor),
            ),
          ),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.headlineSmall,
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return card;
    return Semantics(
      button: true,
      selected: selected,
      label: '$label, $value',
      excludeSemantics: true,
      child: card,
    );
  }
}
