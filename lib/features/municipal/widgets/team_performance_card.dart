import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/profile_info_button.dart';
import '../models/team_performance.dart';

const _about =
    'Teams with the most overdue work come first. Overdue means past the deadline you set, or $teamOverdueAfterDays days after assignment when there is none. Average time to resolve runs from assignment to your approval. Sent back counts reports whose completion was returned for rework.';

/// Municipal home: how each maintenance team is doing in this assembly, the
/// slowest three first, with See all for the rest in a sheet. Same figures
/// and layout as the web's TeamPerformance.
class TeamPerformanceCard extends StatelessWidget {
  const TeamPerformanceCard({super.key, required this.rows, this.limit = 3});

  final List<TeamPerformanceRow> rows;
  final int limit;

  void _seeAll(BuildContext context) {
    showCivicBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            0,
            AppSpacing.md,
            AppSpacing.lg,
          ),
          children: [
            Text(
              'Team performance',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'All ${rows.length} teams, slowest first.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            for (var i = 0; i < rows.length; i++)
              _TeamRow(row: rows[i], first: i == 0),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shown = rows.take(limit).toList();
    return Semantics(
      container: true,
      label: 'Team performance',
      child: GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Team performance',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      const ProfileInfoButton(
                        title: 'Team performance',
                        message: _about,
                      ),
                    ],
                  ),
                ),
                if (rows.length > limit)
                  PressScale(
                    child: TextButton(
                      onPressed: () => _seeAll(context),
                      child: const Text('See all'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.xs),
            if (shown.isEmpty)
              Text(
                'No team has had work here yet.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              )
            else
              for (var i = 0; i < shown.length; i++)
                _TeamRow(row: shown[i], first: i == 0),
          ],
        ),
      ),
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({required this.row, required this.first});

  final TeamPerformanceRow row;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = AppSemanticColors.of(context).errorText;
    final figures = [
      (
        AppIcons.responseTime,
        'Avg to resolve',
        formatResolveTime(row.avgDays),
        false,
      ),
      (AppIcons.warning, 'Overdue', '${row.overdue}', row.overdue > 0),
      (AppIcons.statusSentBack, 'Sent back', '${row.sentBack}', false),
    ];
    return Container(
      padding: EdgeInsets.only(
        top: first ? 0 : AppSpacing.sm,
        bottom: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        border: first
            ? null
            : Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(row.teamName, style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.xs),
          LayoutBuilder(
            builder: (context, constraints) {
              Widget figure((IconData, String, String, bool) f) {
                final (icon, label, value, alert) = f;
                final tone = alert ? error : theme.colorScheme.onSurfaceVariant;
                return Semantics(
                  label: '$label, $value',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(icon, size: AppIconSize.sm, color: tone),
                          const SizedBox(width: AppSpacing.xs),
                          Flexible(
                            child: Text(
                              label,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: tone,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Text(
                        value,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: alert ? error : null,
                        ),
                      ),
                    ],
                  ),
                );
              }

              // The time figure is the longest label, so it gets the most
              // room; a narrow card puts the three on two lines.
              if (constraints.maxWidth < 260) {
                final half = (constraints.maxWidth - AppSpacing.sm) / 2;
                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final f in figures)
                      SizedBox(width: half, child: figure(f)),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 4, child: figure(figures[0])),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(flex: 3, child: figure(figures[1])),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(flex: 3, child: figure(figures[2])),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
