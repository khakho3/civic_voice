import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_rows.dart';
import '../models/municipal_performance_data.dart';
import '../services/ministry_analytics.dart';
import '../widgets/assembly_trend_card.dart';
import '../widgets/ministry_tab_page.dart';

/// One assembly: how it is doing, and who to call. It has no frame of its own
/// in Figma, so it uses the report page's cards.
class MinistryMunicipalityDetailScreen extends StatelessWidget {
  const MinistryMunicipalityDetailScreen({
    super.key,
    required this.area,
    this.state = MinistryPageState.loaded,
    this.onBack,
    this.onRetry,
    this.onSeeAll,
  });

  /// Null when it has no reports and no officers, or nothing is loaded.
  final AssemblyArea? area;
  final MinistryPageState state;
  final VoidCallback? onBack;
  final VoidCallback? onRetry;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final area = this.area;
    if (state != MinistryPageState.loaded || area == null) {
      return ReportPage(
        title: 'Municipality',
        onBack: onBack,
        state: switch (state) {
          MinistryPageState.loading => const Center(
            child: GhanaLoadingIndicator(label: 'Loading municipality…'),
          ),
          MinistryPageState.loaded => ReportStateView(
            icon: AppIcons.warning,
            title: 'Municipality not found',
            message: 'It has no reports and no active officers.',
            actionLabel: 'See all municipalities',
            onAction: onSeeAll,
          ),
          _ => Center(
            child: SingleChildScrollView(
              child: ministryStateMessage(
                state,
                noun: 'this municipality',
                onRetry: onRetry,
              ),
            ),
          ),
        },
      );
    }
    final wait = area.firstReviewHours;
    return ReportPage(
      title: area.name,
      onBack: onBack,
      main: [
        PaneCard(
          icon: AppIcons.municipality,
          title: area.region.label,
          children: [
            PaneLead(
              area.total == 0
                  ? 'No reports'
                  : [
                      reportCount(area.total),
                      '${groupedNumber(area.open)} open',
                      '${area.resolvedPercent}% resolved',
                    ].join(' · '),
            ),
            if (wait != null)
              PaneFacts([
                'First review after ${_oneDecimal(wait)} h on average',
              ]),
          ],
        ),
        if (area.total > 0)
          AssemblyTrendCard(area: area, title: 'Reports per week'),
      ],
      side: [
        PaneCard(
          icon: AppIcons.municipalOfficer,
          title: 'Municipal officers',
          children: [
            if (area.officers.isEmpty)
              const PaneFacts(['No active officer here yet.']),
            for (final officer in area.officers)
              PanePerson(
                name: officer.name,
                phone: officer.phone.trim().isEmpty ? null : officer.phone,
                lines: [
                  officer.phone.trim().isEmpty
                      ? 'No phone number'
                      : officer.phone,
                  officer.publicId,
                ],
              ),
          ],
        ),
      ],
    );
  }

  static String _oneDecimal(double value) =>
      value.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
}
