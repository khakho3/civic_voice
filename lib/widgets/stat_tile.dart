import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'stat_cell.dart';

/// A single borderless stat — icon, value, label, optional delta. Replaces
/// the "grid of fully-carded tiles, each with its own decorated icon-badge
/// Container" pattern repeated across every dashboard (Citizen, Municipal,
/// Admin, Ministry) — grouping a `Row`/`GridView` of these reads as one
/// lightweight stat strip instead of a grid of boxes-in-boxes. Callers
/// still own the grouping (Row, GridView, optional dividers between tiles)
/// — this widget only owns the single-tile content.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    this.delta,
    this.deltaColor,
    this.iconColor,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;

  /// Small trailing signal next to the value, e.g. "+12%" — omitted when
  /// there's nothing meaningful to compare against.
  final String? delta;
  final Color? deltaColor;
  final Color? iconColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    // Kept for its callers; it is now the shared stat cell (number top
    // left, tinted icon top right, label under the number).
    return StatCell(
      value: value,
      label: label,
      icon: icon,
      accent: iconColor ?? deltaColor ?? semantic.actionText,
      delta: delta,
      onTap: onTap,
      padding: const EdgeInsets.all(AppSpacing.xs),
    );
  }
}

/// A thin vertical hairline for separating [StatTile]s laid out in a `Row`
/// — used instead of giving each tile its own bordered card.
class StatTileDivider extends StatelessWidget {
  const StatTileDivider({super.key});

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outlineVariant;
    return Container(
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      color: outline.withValues(alpha: outline.a * 0.6),
    );
  }
}
