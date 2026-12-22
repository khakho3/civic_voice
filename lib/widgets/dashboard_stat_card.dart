import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'glass_card.dart';
import 'stat_cell.dart';

/// A standalone stats card holding one [StatCell] (number top left, tinted
/// icon top right, label under the number).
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
    final card = GlassCard(
      padding: EdgeInsets.zero,
      onTap: onTap,
      border: selected
          ? Border.all(color: Theme.of(context).colorScheme.primary, width: 2)
          : null,
      child: StatCell(
        value: value,
        label: label,
        icon: icon,
        accent: accentColor,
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
