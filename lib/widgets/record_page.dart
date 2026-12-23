import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'compact_records.dart';
import 'wide_split_layout.dart';

/// One record: its tags and name, its facts, then what can be done with it
/// (Figma 67:171, 68:434). In a wide pane the name sits above two columns; on
/// a phone it opens the facts card and everything stacks.
class RecordPage extends StatelessWidget {
  const RecordPage({
    super.key,
    required this.title,
    this.tags = const [],
    this.actions = const [],
    this.summary,
    required this.facts,
    this.side = const [],
    this.after = const [],
    this.stacked = false,
  });

  final String title;
  final List<CompactTag> tags;

  /// Beside the title. Phones pass none and keep them in the page's bar.
  final List<Widget> actions;

  /// A sentence about the record, above its facts.
  final String? summary;
  final List<CompactFact> facts;

  /// Cards beside the facts, or right under them when stacked.
  final List<Widget> side;

  /// Cards under the facts, or last when stacked.
  final List<Widget> after;

  /// One column at any width, for several records on one page.
  final bool stacked;

  /// A pane at least this wide gets two columns.
  static const double breakpoint = 640;

  static List<Widget> _spaced(List<Widget> cards) => [
    for (final (index, card) in cards.indexed) ...[
      if (index > 0) const SizedBox(height: AppSpacing.md),
      card,
    ],
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final wide = !stacked && constraints.maxWidth >= breakpoint;
      final heading = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (tags.isNotEmpty) ...[
                  Wrap(
                    spacing: AppSpacing.xs + 2,
                    runSpacing: AppSpacing.xs,
                    children: tags,
                  ),
                  const SizedBox(height: AppSpacing.sm),
                ],
                Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.headlineSmall),
                ),
              ],
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: AppSpacing.sm),
            ...actions,
          ],
        ],
      );
      final card = CompactCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!wide) heading,
            if (summary != null)
              Padding(
                padding: EdgeInsets.only(top: wide ? 0 : AppSpacing.xs),
                child: Text(
                  summary!,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            CompactFactRows(
              facts: facts,
              // The card's own padding is enough above a first row.
              flush: wide && summary == null,
            ),
          ],
        ),
      );
      if (!wide) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _spaced([card, ...side, ...after]),
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading,
          const SizedBox(height: AppSpacing.md),
          WideSplitLayout(
            breakpoint: breakpoint,
            even: true,
            gap: AppSpacing.md,
            primary: _spaced([card, ...after]),
            secondary: _spaced(side),
          ),
        ],
      );
    },
  );
}

/// A titled card in a [RecordPage], with an optional explanation one tap away.
class RecordCard extends StatelessWidget {
  const RecordCard({
    super.key,
    required this.title,
    required this.children,
    this.info,
    this.infoItems = const [],
  });

  final String title;
  final String? info;
  final List<String> infoItems;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CompactCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Flexible(
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
            ),
            if (info != null)
              CompactInfo(title: title, message: info!, items: infoItems),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        ...children,
      ],
    ),
  );
}

/// The round "+" beside a list's search on wide screens. Phones keep the
/// floating button.
class ListAddButton extends StatelessWidget {
  const ListAddButton({
    super.key,
    required this.tooltip,
    required this.onPressed,
  });

  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: const Size.square(AppDimensions.controlHeightStandard),
        shape: CircleBorder(side: BorderSide(color: theme.colorScheme.outline)),
      ),
      icon: Icon(
        AppIcons.add,
        size: AppIconSize.md,
        color: onPressed == null
            ? null
            : AppSemanticColors.of(context).actionText,
      ),
    );
  }
}
