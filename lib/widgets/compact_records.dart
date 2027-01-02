import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/press_scale.dart';
import 'choice_row.dart';
import 'info_button.dart';
import 'motion_feedback.dart';

/// Meaning of a [CompactTag] or a row's dot. Always shown with a word, so
/// colour is never the only signal.
enum CompactTone {
  neutral,
  strong,
  info,
  success,
  warning,
  error,
  gold;

  Color ink(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    return switch (this) {
      CompactTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
      CompactTone.strong => Theme.of(context).colorScheme.onSurface,
      CompactTone.info => semantic.infoText,
      CompactTone.success => semantic.successText,
      CompactTone.warning => semantic.warningText,
      CompactTone.error => semantic.errorText,
      CompactTone.gold => semantic.actionText,
    };
  }
}

/// The one badge of the app: a short word or two on a grey tag, with only the
/// word in colour, e.g. "Critical" (Figma 5:3). Report stages use it through
/// [ReportStatusPill]. Web's `.cv-record-tag` and `.cv-status` match it.
class CompactTag extends StatelessWidget {
  const CompactTag(
    this.label, {
    super.key,
    this.tone = CompactTone.neutral,
    this.ink,
    this.maxLines = 2,
  });

  final String label;
  final CompactTone tone;

  /// Replaces the [tone]'s colour, for hues that aren't a tone such as a
  /// report's stage. A raw hue becomes its readable text variant.
  final Color? ink;
  final int maxLines;

  static const padding = EdgeInsets.symmetric(
    horizontal: AppSpacing.sm,
    vertical: AppSpacing.xs / 2,
  );

  static TextStyle? textStyle(BuildContext context) => Theme.of(
    context,
  ).textTheme.labelMedium?.copyWith(fontWeight: AppFontWeight.medium);

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: semantic.iconBadgeSurface,
        borderRadius: AppRadius.allXs,
      ),
      child: Text(
        label,
        maxLines: maxLines,
        textAlign: TextAlign.center,
        overflow: TextOverflow.ellipsis,
        style: textStyle(context)?.copyWith(
          color: ink == null ? tone.ink(context) : semantic.foregroundFor(ink!),
        ),
      ),
    );
  }
}

class CompactDot extends StatelessWidget {
  const CompactDot({super.key, required this.tone});

  final CompactTone tone;

  @override
  Widget build(BuildContext context) => Container(
    width: AppSpacing.sm,
    height: AppSpacing.sm,
    decoration: BoxDecoration(color: tone.ink(context), shape: BoxShape.circle),
  );
}

/// The one card surface behind grouped rows and detail sections.
class CompactCard extends StatelessWidget {
  const CompactCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
    this.borderColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) => Material(
    color: Theme.of(context).colorScheme.surface,
    clipBehavior: Clip.antiAlias,
    shape: RoundedRectangleBorder(
      borderRadius: AppRadius.allMd,
      side: BorderSide(
        color: borderColor ?? AppSemanticColors.of(context).glassBorder,
      ),
    ),
    child: Padding(padding: padding, child: child),
  );
}

/// Rows that belong together in one card, split by hairlines.
class CompactGroup extends StatelessWidget {
  const CompactGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => CompactCard(
    padding: EdgeInsets.zero,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            Divider(
              height: 1,
              thickness: 1,
              color: AppSemanticColors.of(context).glassBorder,
            ),
          children[i],
        ],
      ],
    ),
  );
}

/// The small upper-case heading over a [CompactGroup], e.g. "TODAY".
class CompactGroupHeading extends StatelessWidget {
  const CompactGroupHeading(this.label, {super.key, this.trailing});

  final String label;

  /// A short note on the whole list, such as "501 total", at the end of the
  /// line.
  final String? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: Semantics(
            header: true,
            label: label,
            excludeSemantics: true,
            child: Text(
              label.toUpperCase(),
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.sm),
          Text(
            trailing!,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurface,
              fontWeight: AppFontWeight.semiBold,
            ),
          ),
        ],
      ],
    ),
  );
}

/// One record: a dot, a one-line title with its time, a quiet second line and
/// short tags. The whole row opens the record.
class CompactRecordRow extends StatelessWidget {
  const CompactRecordRow({
    super.key,
    required this.title,
    required this.onTap,
    this.icon,
    this.tone,
    this.bar = false,
    this.eyebrow,
    this.time,
    this.meta,
    this.metaIcon,
    this.tags = const [],
    this.selected = false,
  });

  final String title;
  final VoidCallback? onTap;

  /// Before the title, for a list of pages rather than records.
  final IconData? icon;
  final CompactTone? tone;

  /// Draws [tone] as a bar down the row's edge instead of a dot (Figma 7:74).
  final bool bar;

  /// A quiet reference over the title. The time then sits beside it.
  final String? eyebrow;
  final String? time;
  final String? meta;
  final IconData? metaIcon;
  final List<CompactTag> tags;
  final bool selected;

  static Widget _line(
    String text,
    TextStyle? style,
    String? end,
    TextStyle? endStyle, {
    int maxLines = 1,
  }) => Row(
    crossAxisAlignment: CrossAxisAlignment.baseline,
    textBaseline: TextBaseline.alphabetic,
    children: [
      Expanded(
        child: Text(
          text,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
      if (end != null) ...[
        const SizedBox(width: AppSpacing.sm),
        Text(end, style: endStyle),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected
            ? AppSemanticColors.of(context).iconBadgeSurface
            : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm + AppSpacing.xs,
              AppSpacing.sm,
              AppSpacing.sm + AppSpacing.xs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      if (tone != null && bar)
                        PositionedDirectional(
                          start: 0,
                          top: AppSpacing.xs,
                          bottom: AppSpacing.xs,
                          width: AppSpacing.xs,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: tone!.ink(context),
                              borderRadius: AppRadius.allXs,
                            ),
                          ),
                        ),
                      if (tone != null && !bar)
                        PositionedDirectional(
                          start: 0,
                          top: 7,
                          child: CompactDot(tone: tone!),
                        ),
                      Padding(
                        padding: EdgeInsetsDirectional.only(
                          start: tone == null
                              ? 0
                              : bar
                              ? AppSpacing.md
                              : AppSpacing.md + AppSpacing.xs,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (eyebrow != null)
                              _line(eyebrow!, muted, time, muted),
                            Row(
                              children: [
                                if (icon != null) ...[
                                  Icon(
                                    icon,
                                    size: AppIconSize.sm,
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                ],
                                Expanded(
                                  child: _line(
                                    title,
                                    theme.textTheme.labelLarge,
                                    eyebrow == null ? time : null,
                                    muted,
                                    // Large text leaves too little of a name on
                                    // one line beside the time.
                                    maxLines:
                                        MediaQuery.textScalerOf(
                                              context,
                                            ).scale(1) >
                                            1.3
                                        ? 3
                                        : 1,
                                  ),
                                ),
                              ],
                            ),
                            if (meta?.isNotEmpty ?? false)
                              Row(
                                children: [
                                  if (metaIcon != null) ...[
                                    Icon(
                                      metaIcon,
                                      size: AppIconSize.sm,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                  ],
                                  Expanded(
                                    child: Text(
                                      meta!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: muted,
                                    ),
                                  ),
                                ],
                              ),
                            if (tags.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(
                                  top: AppSpacing.xs + 2,
                                ),
                                child: Wrap(
                                  spacing: AppSpacing.xs + 2,
                                  runSpacing: AppSpacing.xs,
                                  children: tags,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Icon(
                  AppIcons.chevronRight,
                  size: AppIconSize.md,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One label and value for [CompactFacts].
class CompactFact {
  const CompactFact(
    this.label,
    this.value, {
    this.info,
    this.copyable = false,
    this.tone,
  });

  final String label;

  /// Null or blank leaves the row out.
  final String? value;
  final String? info;
  final bool copyable;

  /// Colours the value when it needs attention.
  final CompactTone? tone;

  bool get present => value?.trim().isNotEmpty ?? false;
}

/// A titled card of label-left, value-right rows (Figma 5:243). Rows with no
/// value are left out. When nothing is left the heading stays with
/// [emptyLabel], so a gap in a record is still visible.
class CompactFacts extends StatelessWidget {
  const CompactFacts({
    super.key,
    required this.title,
    required this.facts,
    this.info,
    this.emptyLabel = 'None recorded',
    this.collapsible = false,
  });

  final String title;
  final List<CompactFact> facts;

  /// Longer explanation, one tap away beside the heading.
  final String? info;
  final String emptyLabel;

  /// Starts closed, with the number of fields in the heading.
  final bool collapsible;

  @override
  Widget build(BuildContext context) {
    final shown = facts.where((fact) => fact.present).toList();
    final theme = Theme.of(context);
    if (collapsible && shown.isNotEmpty) {
      return _CollapsedFacts(title: title, info: info, facts: shown);
    }
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _FactsHeading(title: title, info: info),
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.sm),
              child: Text(
                emptyLabel,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            )
          else
            for (final fact in shown) _FactRow(fact: fact),
        ],
      ),
    );
  }
}

/// [CompactFact] rows without a card or heading, inside another card.
class CompactFactRows extends StatelessWidget {
  const CompactFactRows({super.key, required this.facts, this.flush = false});

  final List<CompactFact> facts;

  /// Starts the first row at the very top.
  final bool flush;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, fact) in facts.where((f) => f.present).indexed)
        _FactRow(fact: fact, flush: flush && index == 0),
    ],
  );
}

class _FactsHeading extends StatelessWidget {
  const _FactsHeading({required this.title, this.info});

  final String title;
  final String? info;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: Semantics(
          header: true,
          child: Text(
            title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
      if (info != null) CompactInfo(title: title, message: info!),
    ],
  );
}

/// [InfoButton] with its full touch target but no extra height in the row it
/// sits in, so a heading with an explanation lines up with one without.
class CompactInfo extends StatelessWidget {
  const CompactInfo({
    super.key,
    required this.title,
    required this.message,
    this.items = const [],
  });

  final String title, message;
  final List<String> items;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: AppDimensions.controlHeightStandard,
    height: AppSpacing.lg,
    child: OverflowBox(
      maxHeight: AppDimensions.controlHeightStandard,
      child: InfoButton(title: title, message: message, items: items),
    ),
  );
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.fact, this.flush = false});

  final CompactFact fact;
  final bool flush;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = theme.textTheme.bodySmall?.copyWith(
      color: fact.tone?.ink(context) ?? theme.colorScheme.onSurface,
      fontWeight: AppFontWeight.medium,
    );
    return Padding(
      padding: EdgeInsets.only(top: flush ? 0 : AppSpacing.sm + AppSpacing.xs),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // The label takes what it needs, so the value gets the rest.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .45),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      fact.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (fact.info != null)
                    CompactInfo(title: fact.label, message: fact.info!),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: fact.copyable
                  ? SelectableText(
                      fact.value!,
                      textAlign: TextAlign.end,
                      // Its caret would push the value off the edge.
                      cursorWidth: 0,
                      style: value,
                    )
                  : Text(fact.value!, textAlign: TextAlign.end, style: value),
            ),
          ],
        ),
      ),
    );
  }
}

class _CollapsedFacts extends StatefulWidget {
  const _CollapsedFacts({required this.title, required this.facts, this.info});

  final String title;
  final List<CompactFact> facts;
  final String? info;

  @override
  State<_CollapsedFacts> createState() => _CollapsedFactsState();
}

class _CollapsedFactsState extends State<_CollapsedFacts> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final count = widget.facts.length;
    return CompactCard(
      padding: EdgeInsets.zero,
      child: AnimatedSize(
        duration: AppMotion.duration(context, AppMotionDuration.fast),
        alignment: Alignment.topCenter,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              button: true,
              expanded: _open,
              child: InkWell(
                onTap: () => setState(() => _open = !_open),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppDimensions.controlHeightStandard,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  '${widget.title} · $count '
                                  '${count == 1 ? 'field' : 'fields'}',
                                  style: Theme.of(context).textTheme.labelLarge,
                                ),
                              ),
                              if (widget.info != null)
                                CompactInfo(
                                  title: widget.title,
                                  message: widget.info!,
                                ),
                            ],
                          ),
                        ),
                        Icon(
                          _open ? AppIcons.chevronUp : AppIcons.chevronDown,
                          size: AppIconSize.md,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (_open)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final fact in widget.facts) _FactRow(fact: fact),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Filters" with a gold count of what is applied (Figma 5:3). [compact]
/// keeps the icon and count only, for a collapsed search rail.
class FilterCountButton extends StatelessWidget {
  const FilterCountButton({
    super.key,
    required this.count,
    required this.onPressed,
    this.label = 'Filters',
    this.compact = false,
  });

  final int count;
  final VoidCallback? onPressed;
  final String label;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final theme = Theme.of(context);
    final badge = count == 0
        ? null
        : Container(
            constraints: const BoxConstraints(minWidth: AppSpacing.md + 4),
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs + 1),
            decoration: ShapeDecoration(
              color: semantic.actionFill,
              shape: const StadiumBorder(),
            ),
            child: Text(
              '$count',
              textAlign: TextAlign.center,
              style: theme.textTheme.labelMedium?.copyWith(
                color: semantic.onAction,
                fontWeight: AppFontWeight.semiBold,
              ),
            ),
          );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: count == 0 ? label : '$label, $count applied',
      excludeSemantics: true,
      onTap: onPressed,
      child: PressScale(
        child: Material(
          color: theme.colorScheme.surface,
          shape: StadiumBorder(
            side: BorderSide(color: theme.colorScheme.outline),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppDimensions.controlHeightStandard,
                minWidth: AppDimensions.controlHeightStandard,
              ),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: compact ? AppSpacing.sm : AppSpacing.md,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      AppIcons.filter,
                      size: AppIconSize.md,
                      color: theme.colorScheme.onSurface,
                    ),
                    if (!compact) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Text(label, style: theme.textTheme.labelLarge),
                    ],
                    if (badge != null) ...[
                      const SizedBox(width: AppSpacing.xs + 2),
                      badge,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A filter that is applied, removed with one tap: "Outcome: Denied ×".
class AppliedFilterChip extends StatelessWidget {
  const AppliedFilterChip({
    super.key,
    required this.label,
    required this.onRemove,
  });

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      label: 'Remove filter $label',
      excludeSemantics: true,
      onTap: onRemove,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onRemove,
        // The chip is drawn 32 high inside a 48 touch target.
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSpacing.xl),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm + AppSpacing.xs,
            ),
            decoration: ShapeDecoration(
              color: AppSemanticColors.of(context).iconBadgeSurface,
              shape: const StadiumBorder(),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelMedium,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Icon(
                  AppIcons.close,
                  size: AppIconSize.sm,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Desktop categories: plain words with a gold line under the chosen one
/// (Figma 8:137). Phones keep the pill row.
class UnderlineTabs<T> extends StatelessWidget {
  const UnderlineTabs({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });

  final Map<T, String> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    return SizedBox(
      height: AppDimensions.controlHeightStandard,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          for (final option in options.entries)
            Semantics(
              button: true,
              selected: option.key == selected,
              child: InkWell(
                onTap: () => onSelected(option.key),
                child: Container(
                  alignment: Alignment.center,
                  margin: const EdgeInsets.only(right: AppSpacing.lg),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        width: 2,
                        color: option.key == selected
                            ? semantic.actionFill
                            : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Text(
                    option.value,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: option.key == selected
                          ? theme.colorScheme.onSurface
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A desktop toolbar filter that names itself and its value: "Time  Last 7
/// days" (Figma 8:137).
class ToolbarMenu<T> extends StatelessWidget {
  const ToolbarMenu({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onSelected,
  });

  final String label;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MenuAnchor(
      alignmentOffset: const Offset(0, AppSpacing.xs),
      consumeOutsideTap: true,
      menuChildren: [
        for (final option in options.entries)
          MenuItemButton(
            onPressed: () => onSelected(option.key),
            style: choiceMenuStyle(context, selected: option.key == value),
            trailingIcon: option.key == value
                ? const Icon(AppIcons.check, size: AppIconSize.md)
                : null,
            child: Text(option.value),
          ),
      ],
      builder: (context, menu, _) => Semantics(
        button: true,
        expanded: menu.isOpen,
        child: Material(
          color: theme.colorScheme.surface,
          shape: StadiumBorder(
            side: BorderSide(color: theme.colorScheme.outline),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => menu.isOpen ? menu.close() : menu.open(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppDimensions.controlHeightStandard,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      options[value] ?? '',
                      style: theme.textTheme.labelLarge,
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      AppIcons.chevronDown,
                      size: AppIconSize.sm,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small icon and one quiet line, e.g. the time or the place.
class CompactIconLine extends StatelessWidget {
  const CompactIconLine({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: AppIconSize.sm, color: muted),
        const SizedBox(width: AppSpacing.xs + 2),
        Flexible(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
        ),
      ],
    );
  }
}

/// One line about the state of what is on screen, with an optional explanation
/// or action.
class CompactNotice extends StatelessWidget {
  const CompactNotice({
    super.key,
    required this.text,
    this.icon = AppIcons.warning,
    this.info,
    this.action,
    this.onAction,
  });

  final String text;
  final IconData icon;
  final String? info;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        icon,
        size: AppIconSize.sm,
        color: AppSemanticColors.of(context).warningText,
      ),
      const SizedBox(width: AppSpacing.sm),
      Flexible(
        child: Semantics(
          liveRegion: true,
          child: Text(text, style: Theme.of(context).textTheme.bodySmall),
        ),
      ),
      if (info != null) CompactInfo(title: text, message: info!),
      if (action != null)
        PressScale(
          child: TextButton(onPressed: onAction, child: Text(action!)),
        ),
    ],
  );
}

/// A bordered card for something the person has to know before going on, with
/// one way forward. Errors are never put behind an info icon.
class CompactAlertCard extends StatelessWidget {
  const CompactAlertCard({
    super.key,
    required this.title,
    this.message,
    this.tone = CompactTone.error,
    this.icon = AppIcons.warning,
    this.action,
    this.onAction,
  });

  final String title;
  final String? message;
  final CompactTone tone;
  final IconData icon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CompactCard(
      borderColor: tone.ink(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    if (tone == CompactTone.success)
                      const SuccessCheck()
                    else
                      Icon(
                        icon,
                        size: AppIconSize.md,
                        color: tone.ink(context),
                      ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(title, style: theme.textTheme.labelLarge),
                    ),
                  ],
                ),
                if (message != null) ...[
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    message!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.sm),
            PressScale(
              child: OutlinedButton(onPressed: onAction, child: Text(action!)),
            ),
          ],
        ],
      ),
    );
  }
}

/// "Load more alerts" under a list, or the reason more could not load.
class CompactLoadMore extends StatelessWidget {
  const CompactLoadMore({
    super.key,
    required this.noun,
    required this.loading,
    required this.failed,
    required this.onLoad,
  });

  /// Plural: "events", "alerts".
  final String noun;
  final bool loading, failed;
  final VoidCallback? onLoad;

  @override
  Widget build(BuildContext context) => failed
      ? CompactNotice(
          text: 'Could not load more $noun.',
          action: 'Retry',
          onAction: onLoad,
        )
      : Padding(
          padding: const EdgeInsets.only(top: AppSpacing.md),
          child: Center(
            child: PressScale(
              child: OutlinedButton(
                onPressed: loading ? null : onLoad,
                child: Text(loading ? 'Loading…' : 'Load more $noun'),
              ),
            ),
          ),
        );
}

/// Actions in equal widths on one line, the main one last. They stack when a
/// narrow pane or large text leaves too little room for a label.
class CompactActions extends StatelessWidget {
  const CompactActions({super.key, required this.children});

  final List<Widget> children;

  static const double _minimumWidth = 128;

  @override
  Widget build(BuildContext context) {
    final minimum = MediaQuery.textScalerOf(context).scale(_minimumWidth);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            (constraints.maxWidth + AppSpacing.sm) / children.length -
                AppSpacing.sm <
            minimum;
        if (!stacked) {
          return Row(
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const SizedBox(width: AppSpacing.sm),
                Expanded(child: child),
              ],
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const SizedBox(height: AppSpacing.sm),
              child,
            ],
          ],
        );
      },
    );
  }
}
