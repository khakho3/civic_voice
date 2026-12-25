import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/gideon.dart';
import '../services/gideon_service.dart';
import '../services/live_reads.dart';
import 'civic_bottom_sheet.dart';
import 'report_rows.dart';

TextStyle? _small(BuildContext context) => Theme.of(context).textTheme.bodySmall
    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

/// One line for the reviewing officer when something needs a look. It comes
/// after the page, and stays away when there is nothing or it can't be read.
class GideonNote extends StatefulWidget {
  const GideonNote({
    super.key,
    required this.reportId,
    this.padding = EdgeInsets.zero,
  });

  final String reportId;

  /// The gap to its neighbour, only there when the note is.
  final EdgeInsets padding;

  @override
  State<GideonNote> createState() => _GideonNoteState();
}

class _GideonNoteState extends State<GideonNote> {
  late Future<String?> _note = GideonService.instance.note(widget.reportId);

  @override
  void didUpdateWidget(GideonNote old) {
    super.didUpdateWidget(old);
    if (old.reportId != widget.reportId) {
      _note = GideonService.instance.note(widget.reportId);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _note,
    builder: (context, snapshot) {
      final note = snapshot.connectionState == ConnectionState.done
          ? snapshot.data
          : null;
      if (note == null) return const SizedBox.shrink();
      return Padding(
        padding: widget.padding,
        child: PaneCard(
          icon: AppIcons.gideon,
          title: "Gideon's note",
          info:
              "A suggestion from CivicVoice's AI helper. It can be wrong. It changes nothing on the report, and the decision is yours.",
          children: [Text(note, style: Theme.of(context).textTheme.bodyMedium)],
        ),
      );
    },
  );
}

/// The morning summary on Ministry Analytics. The page's filters don't change
/// it.
class GideonSummaryCard extends StatefulWidget {
  const GideonSummaryCard({super.key, this.padding = EdgeInsets.zero});

  final EdgeInsets padding;

  @override
  State<GideonSummaryCard> createState() => _GideonSummaryCardState();
}

class _GideonSummaryCardState extends State<GideonSummaryCard> with LiveScreen {
  late Future<GideonSummary?> _summary = GideonService.instance.summary();

  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'summary'},
    read: () async {
      final summary = await GideonService.instance.summary();
      if (summary != null && mounted) {
        setState(() => _summary = SynchronousFuture(summary));
      }
    },
  );

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _summary,
    builder: (context, snapshot) {
      final summary = snapshot.data;
      if (summary == null) return const SizedBox.shrink();
      return Padding(
        padding: widget.padding,
        child: PaneCard(
          icon: AppIcons.gideon,
          title: "Gideon's summary",
          info:
              "Written each morning by CivicVoice's AI helper, from report totals only. It can be wrong, so check the figures below. The filters on this page don't change it.",
          children: [
            Text(
              summary.summary,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            Text(summary.scope(), style: _small(context)),
          ],
        ),
      );
    },
  );
}

/// "View focus summary" on Report Insights. Read when it opens.
Future<void> showGideonFocus(BuildContext context) => showCivicBottomSheet(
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
  final _summary = GideonService.instance.summary();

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
                      ? "Gideon's summary isn't available right now."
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
                  const IconLine(AppIcons.gideon, 'Suggested by Gideon'),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// A small icon and a few quiet words, such as who chose a category.
class IconLine extends StatelessWidget {
  const IconLine(this.icon, this.label, {super.key});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(
        icon,
        size: 14,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
      const SizedBox(width: 6),
      Flexible(child: Text(label, style: _small(context))),
    ],
  );
}

/// What Gideon has cost this month, on the Super Admin's Home.
class GideonUsageTile extends StatelessWidget {
  const GideonUsageTile({super.key, required this.usage, required this.onTap});

  final GideonUsage usage;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          children: [
            Row(
              children: [
                Icon(
                  AppIcons.gideon,
                  size: AppIconSize.md,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        usage.label,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: usage.warn ? semantic.warningText : null,
                        ),
                      ),
                      Text(usage.detail, style: _small(context)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            LinearProgressIndicator(
              value: usage.share,
              minHeight: 6,
              borderRadius: AppRadius.allXs,
              color: AppColors.primary,
              backgroundColor: semantic.iconBadgeSurface,
              semanticsLabel: 'Monthly limit used',
            ),
          ],
        ),
      ),
    );
  }
}
