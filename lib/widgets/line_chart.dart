import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'simple_bar_chart.dart';

/// A line over time, from zero, with the latest value on its last point, in
/// the shared chart style. Same as the web's ChartLine.
class LineChart extends StatelessWidget {
  const LineChart({
    super.key,
    required this.values,
    required this.labels,
    required this.semanticLabel,
  });

  final List<int> values;

  /// Spread evenly under the line, the first at its start.
  final List<String> labels;

  /// The whole series in words, since a screen reader can't see the line.
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final axis = theme.textTheme.labelSmall?.copyWith(
      fontSize: 12,
      color: theme.colorScheme.onSurfaceVariant,
    );
    final value = axis?.copyWith(
      fontWeight: AppFontWeight.semiBold,
      color: semantic.actionText,
    );
    // The number sits over the last point, which may be the highest one.
    final room = MediaQuery.textScalerOf(context).scale(12) * 1.6;
    return Semantics(
      label: semanticLabel,
      image: true,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: SimpleBarChart.plotHeight,
            child: CustomPaint(
              painter: _LinePainter(
                values: values,
                top: room,
                line: semantic.actionFill,
                grid: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                value: value,
                scaler: MediaQuery.textScalerOf(context),
                direction: Directionality.of(context),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: AppSpacing.sm,
            children: [for (final label in labels) Text(label, style: axis)],
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter({
    required this.values,
    required this.top,
    required this.line,
    required this.grid,
    required this.value,
    required this.scaler,
    required this.direction,
  });

  final List<int> values;
  final double top;
  final Color line;
  final Color grid;
  final TextStyle? value;
  final TextScaler scaler;
  final TextDirection direction;

  static const double _dot = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final height = size.height - top;
    final rule = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final step in [0.0, 0.5, 1.0]) {
      final y = (size.height - 1) * step + 0.5;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    if (values.isEmpty) return;
    final peak = values.fold(1, (a, b) => a > b ? a : b);
    final width = size.width - _dot;
    Offset point(int index) => Offset(
      values.length == 1 ? width : width * index / (values.length - 1),
      top + height * (1 - values[index] / peak),
    );
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var index = 1; index < values.length; index++) {
      path.lineTo(point(index).dx, point(index).dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round,
    );
    final last = point(values.length - 1);
    canvas.drawCircle(last, _dot, Paint()..color = line);
    final text = TextPainter(
      text: TextSpan(text: '${values.last}', style: value),
      textDirection: direction,
      textScaler: scaler,
    )..layout();
    text.paint(
      canvas,
      Offset(size.width - text.width, last.dy - _dot - 2 - text.height),
    );
    text.dispose();
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      values != old.values ||
      line != old.line ||
      grid != old.grid ||
      value != old.value ||
      scaler != old.scaler;
}
