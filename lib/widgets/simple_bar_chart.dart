import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// A column chart with optional labels aligned to each bar.
///
/// Global (`lib/widgets/`) rather than module-scoped: originally duplicated
/// verbatim across MIN-002 Analytics Dashboard and MIN-003 Municipal
/// Performance, promoted here once MIN-005 Report Insights needed the exact
/// same chart a third time — any screen plotting a simple trend row should
/// reuse this rather than reimplementing it per screen.
///
/// Follows the shared chart style (Figma "Chart style" page, web #40): the
/// highlighted column is primary, the rest use the selected tint, three 1px
/// horizontal gridlines only, 12px secondary axis labels, and "No data for
/// this period" when there is nothing to plot.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({
    super.key,
    required this.values,
    this.labels,
    this.highlightIndex,
    this.showValue = false,
    this.itemLabel,
  });

  /// Spoken label for each column ("Monday: 1"), so a screen reader can step
  /// through the values; same as the web's itemLabel.
  final String Function(int value, int index)? itemLabel;

  /// Plot height, the same 160 px as the web's chart.
  static const double plotHeight = 160;

  final List<int> values;
  final List<String>? labels;

  /// Column drawn in full primary. Defaults to the latest (last) column; -1
  /// is none.
  final int? highlightIndex;

  /// Shows the highlighted column's value above it. Off by default because
  /// most callers plot relative proportions, not counts.
  final bool showValue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    if (values.isEmpty) {
      return Padding(
        key: const ValueKey('chart-empty'),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(
          child: Text(
            'No data for this period',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    final calculatedMax = values.fold<int>(0, (a, b) => a > b ? a : b);
    final maxValue = calculatedMax <= 0 ? 1 : calculatedMax;
    final fill = AppSemanticColors.of(context).actionFill;
    final highlighted = highlightIndex ?? values.length - 1;
    final labels = this.labels;
    assert(labels == null || labels.length == values.length);
    final gridColor = colorScheme.outlineVariant.withValues(alpha: 0.6);
    final valueStyle = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: 12,
      fontWeight: AppFontWeight.semiBold,
      color: AppSemanticColors.of(context).actionText,
    );
    Widget bar(int index) {
      final value = values[index];
      final isHighlighted = index == highlighted;
      final column = SizedBox(
        key: isHighlighted ? const ValueKey('chart-bar-highlight') : null,
        height: plotHeight,
        width: double.infinity,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            if (isHighlighted && showValue)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('$value', style: valueStyle),
              ),
            Flexible(
              child: FractionallySizedBox(
                alignment: Alignment.bottomCenter,
                heightFactor: (value / maxValue).clamp(0.02, 1.0),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: isHighlighted ? fill : fill.withValues(alpha: 0.22),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      );
      final label = itemLabel?.call(value, index);
      return label == null
          ? column
          : Semantics(label: label, excludeSemantics: true, child: column);
    }

    Widget grid(Widget child) => Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: plotHeight,
          child: IgnorePointer(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 3; i++)
                  Divider(height: 1, thickness: 1, color: gridColor),
              ],
            ),
          ),
        ),
        child,
      ],
    );

    if (labels == null || labels.isEmpty) {
      return SizedBox(
        height: plotHeight,
        child: grid(
          Row(
            spacing: AppSpacing.xs,
            children: [
              for (var i = 0; i < values.length; i++) Expanded(child: bar(i)),
            ],
          ),
        ),
      );
    }
    final style = Theme.of(context).textTheme.labelSmall?.copyWith(
      fontSize: 12,
      color: colorScheme.onSurfaceVariant,
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final painter = TextPainter(
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
        );
        var widest = 0.0;
        for (final label in labels) {
          painter.text = TextSpan(text: label, style: style);
          painter.layout();
          if (painter.width > widest) widest = painter.width;
        }
        painter.dispose();
        final minimumWidth =
            widest.ceilToDouble() * labels.length +
            AppSpacing.xs * (labels.length - 1);
        final chart = grid(
          Row(
            spacing: AppSpacing.xs,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (index, label) in labels.indexed)
                Expanded(
                  child: Column(
                    children: [
                      bar(index),
                      const SizedBox(height: AppSpacing.xs),
                      Text(label, textAlign: TextAlign.center, style: style),
                    ],
                  ),
                ),
            ],
          ),
        );
        if (minimumWidth <= constraints.maxWidth) return chart;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(width: minimumWidth, child: chart),
        );
      },
    );
  }
}
