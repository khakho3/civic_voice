import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// A column chart with optional labels aligned to each bar.
///
/// Global (`lib/widgets/`) rather than module-scoped: originally duplicated
/// verbatim across MIN-002 Analytics Dashboard and MIN-003 Municipal
/// Performance, promoted here once MIN-005 Report Insights needed the exact
/// same chart a third time — any screen plotting a simple trend row should
/// reuse this rather than reimplementing it per screen.
class SimpleBarChart extends StatelessWidget {
  const SimpleBarChart({super.key, required this.values, this.labels});

  final List<int> values;
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final calculatedMax = values.fold<int>(0, (a, b) => a > b ? a : b);
    final maxValue = calculatedMax <= 0 ? 1 : calculatedMax;
    final fill = AppSemanticColors.of(context).actionFill;
    final labels = this.labels;
    assert(labels == null || labels.length == values.length);
    Widget bar(int value) => SizedBox(
      height: 120,
      width: double.infinity,
      child: FractionallySizedBox(
        alignment: Alignment.bottomCenter,
        heightFactor: value / maxValue,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [fill.withValues(alpha: 0.55), fill],
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
      ),
    );
    if (labels == null || labels.isEmpty) {
      return SizedBox(
        height: 120,
        child: Row(
          spacing: AppSpacing.xs,
          children: [for (final value in values) Expanded(child: bar(value))],
        ),
      );
    }
    final style = Theme.of(context).textTheme.labelSmall;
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
        final chart = Row(
          spacing: AppSpacing.xs,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, label) in labels.indexed)
              Expanded(
                child: Column(
                  children: [
                    bar(values[index]),
                    const SizedBox(height: AppSpacing.xs),
                    Text(label, textAlign: TextAlign.center, style: style),
                  ],
                ),
              ),
          ],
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
