import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/ministry_summary.dart';
import '../services/ministry_summary_service.dart';
import 'civic_bottom_sheet.dart';
import 'report_rows.dart';

TextStyle? _small(BuildContext context) => Theme.of(context).textTheme.bodySmall
    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

/// The summary on Ministry Analytics. The page's filters don't change
/// it.
class MinistrySummaryCard extends StatelessWidget {
  const MinistrySummaryCard({super.key, required this.summary});

  final MinistrySummary summary;

  @override
  Widget build(BuildContext context) => PaneCard(
    icon: AppIcons.focusArea,
    title: 'National summary',
    info:
        "Worked out from report totals every morning, and again each hour until midnight when something changes. The filters on this page don't change it.",
    infoItems: const [
      'Unreviewed: waiting over 7 days for a first review.',
      'Late: past its deadline, or 7 days after it was assigned when it has none.',
      'Unconfirmed: finished, and waiting over 7 days for an officer to confirm it.',
      'Safety comes first, then late jobs, other reviews and confirmations.',
    ],
    children: [
      Text(summary.summary, style: Theme.of(context).textTheme.bodyMedium),
      Text(summary.scope(), style: _small(context)),
    ],
  );
}

/// "View focus summary" on Report Insights. Read when it opens.
Future<void> showFocusSummary(BuildContext context) => showCivicBottomSheet(
  context: context,
  isScrollControlled: true,
  form: true,
  builder: (_) => const _FocusSheet(),
);

class _FocusSheet extends StatefulWidget {
  const _FocusSheet();

  @override
  State<_FocusSheet> createState() => _FocusSheetState();
}

class _FocusSheetState extends State<_FocusSheet> {
  final _summary = MinistrySummaryService.instance.latest();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          Semantics(
            header: true,
            child: Text('Focus summary', style: text.titleLarge),
          ),
          FutureBuilder(
            future: _summary,
            builder: (context, snapshot) {
              final summary = snapshot.data;
              if (summary == null) {
                return Text(
                  snapshot.connectionState == ConnectionState.done
                      ? "The summary isn't available right now."
                      : 'Loading…',
                  style: text.bodyMedium,
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.md,
                children: [
                  Text(summary.scope(), style: _small(context)),
                  for (final (index, item) in summary.focus.indexed)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: AppSpacing.lg,
                          child: Text(
                            '${index + 1}.',
                            style: text.bodyMedium?.copyWith(
                              color: AppSemanticColors.of(context).actionText,
                            ),
                          ),
                        ),
                        Expanded(child: Text(item, style: text.bodyMedium)),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
