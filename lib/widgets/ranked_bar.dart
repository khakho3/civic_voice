import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// One row of the shared ranked-bars chart (Figma "Chart style" page, web
/// #40 `ChartRankedBars`): label and value on one line, then a rounded
/// track with a fill. The fill is primary, [color] for categories that
/// carry their own meaning (such as report statuses), and the error colour
/// when [belowTarget] is set, which wins over [color].
class RankedBar extends StatelessWidget {
  const RankedBar({
    super.key,
    required this.label,
    required this.value,
    this.max = 100,
    this.color,
    this.belowTarget = false,
    this.valueLabel,
  });

  final String label;
  final num value;
  final num max;
  final Color? color;
  final bool belowTarget;

  /// Text shown at the end of the label line. Defaults to the value with a percent sign.
  final String? valueLabel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final fill = belowTarget
        ? colorScheme.error
        : color ?? AppSemanticColors.of(context).actionFill;
    final shown = valueLabel ?? '$value%';
    final fraction = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0).toDouble();
    return Semantics(
      label: '$label: $shown${belowTarget ? ', below target' : ''}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: textTheme.bodyMedium,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(shown, style: textTheme.bodyMedium),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Container(
            height: 8,
            decoration: BoxDecoration(
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: fraction,
              child: Container(
                key: const ValueKey('ranked-bar-fill'),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
