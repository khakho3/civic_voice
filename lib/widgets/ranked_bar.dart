import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/press_scale.dart';
import 'report_rows.dart';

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
    this.onTap,
    this.selected,
  });

  final String label;

  /// Null draws no bar, and [valueLabel] says why.
  final num? value;
  final num max;
  final Color? color;
  final bool belowTarget;

  /// Text shown at the end of the label line. Defaults to the value with a percent sign.
  final String? valueLabel;
  final VoidCallback? onTap;

  /// Null where rows can't stay picked, as on a phone.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final fill = belowTarget
        ? colorScheme.error
        : color ?? AppSemanticColors.of(context).actionFill;
    final muted = textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final shown = valueLabel ?? '$value%';
    final fraction = max <= 0
        ? 0.0
        : ((value ?? 0) / max).clamp(0.0, 1.0).toDouble();
    final row = Semantics(
      label: '$label: $shown${belowTarget ? ', below target' : ''}',
      excludeSemantics: true,
      button: onTap == null ? null : true,
      selected: selected,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (value == null)
            // Words instead of a number: they go under a long label.
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: AppSpacing.sm,
                children: [
                  Text(label, style: textTheme.bodyMedium),
                  Text(shown, style: muted),
                ],
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: textTheme.bodyMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  shown,
                  style: textTheme.bodyMedium?.copyWith(
                    color: belowTarget
                        ? AppSemanticColors.of(context).errorText
                        : null,
                  ),
                ),
              ],
            ),
          if (value != null) ...[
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
        ],
      ),
    );
    if (onTap == null) return row;
    return PressScale(
      child: Material(
        type: selected ?? false
            ? MaterialType.canvas
            : MaterialType.transparency,
        color: selected ?? false ? paleGold(context) : null,
        borderRadius: AppRadius.allSm,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          excludeFromSemantics: true,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: row,
          ),
        ),
      ),
    );
  }
}
