import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/chart_card.dart';
import '../../../widgets/line_chart.dart';
import '../models/municipal_performance_data.dart';
import '../services/ministry_analytics.dart';

/// One assembly over the last 12 weeks, beside the ranking (Figma 62:461) and
/// on its own page.
class AssemblyTrendCard extends StatelessWidget {
  const AssemblyTrendCard({
    super.key,
    required this.area,
    this.title,
    this.action,
  });

  final AssemblyArea area;

  /// The assembly's name when null.
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => ChartCard(
    title: title ?? area.name,
    takeaway: [
      if (area.quickRate != null) '${area.quickRate}% resolved within 48 h',
      '${reportCount(area.recent)} in the last 30 days',
    ].join(' · '),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LineChart(
          values: area.trend.values,
          labels: area.trend.labels,
          semanticLabel: 'Reports per week. ${area.trend.description}',
        ),
        if (action != null) ...[const SizedBox(height: AppSpacing.md), action!],
      ],
    ),
  );
}
