import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/press_scale.dart';
import 'info_button.dart';

/// Meaning of a [CompactTag] or a row's dot. Always shown with a word, so
/// colour is never the only signal.
enum CompactTone {
  neutral,
  info,
  success,
  warning,
  error,
  gold;

  Color ink(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    return switch (this) {
      CompactTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
      CompactTone.info => semantic.infoText,
      CompactTone.success => semantic.successText,
      CompactTone.warning => semantic.warningText,
      CompactTone.error => semantic.errorText,
      CompactTone.gold => semantic.actionText,
    };
  }
}

/// A short word or two on a raised chip, e.g. "Critical" (Figma 5:3).
class CompactTag extends StatelessWidget {
  const CompactTag(this.label, {super.key, this.tone = CompactTone.neutral});

  final String label;
  final CompactTone tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs / 2,
    ),
    decoration: BoxDecoration(
      color: AppSemanticColors.of(context).iconBadgeSurface,
      borderRadius: AppRadius.allXs,
    ),
    child: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Theme.of(
        context,
      ).textTheme.labelMedium?.copyWith(color: tone.ink(context)),
    ),
  );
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
  const CompactGroupHeading(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.sm),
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
  );
}

/// One record: a dot, a one-line title with its time, a quiet second line and
/// short tags. The whole row opens the record.
class CompactRecordRow extends StatelessWidget {
  const CompactRecordRow({
    super.key,
    required this.title,
    required this.onTap,
    this.tone,
    this.time,
    this.meta,
    this.tags = const [],
    this.selected = false,
  });

  final String title;
  final VoidCallback? onTap;
  final CompactTone? tone;
  final String? time;
  final String? meta;
  final List<CompactTag> tags;
  final bool selected;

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
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (tone != null)
                        Padding(
                          padding: const EdgeInsets.only(
                            top: 7,
                            right: AppSpacing.sm + AppSpacing.xs,
                          ),
                          child: CompactDot(tone: tone!),
                        ),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: [
                                Expanded(
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelLarge,
                                  ),
                                ),
                                if (time != null) ...[
                                  const SizedBox(width: AppSpacing.sm),
                                  Text(time!, style: muted),
                                ],
                              ],
                            ),
                            if (meta?.isNotEmpty ?? false)
                              Text(
                                meta!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: muted,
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
  const CompactFact(this.label, this.value, {this.info, this.copyable = false});

  final String label;

  /// Null or blank leaves the row out.
  final String? value;
  final String? info;
  final bool copyable;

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
  const CompactInfo({super.key, required this.title, required this.message});

  final String title, message;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: AppDimensions.controlHeightStandard,
    height: AppSpacing.lg,
    child: OverflowBox(
      maxHeight: AppDimensions.controlHeightStandard,
      child: InfoButton(title: title, message: message),
    ),
  );
}

class _FactRow extends StatelessWidget {
  const _FactRow({required this.fact});

  final CompactFact fact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final value = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurface,
      fontWeight: AppFontWeight.medium,
    );
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm + AppSpacing.xs),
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
            trailingIcon: option.key == value
                ? Icon(
                    AppIcons.success,
                    size: AppIconSize.sm,
                    color: AppSemanticColors.of(context).actionText,
                  )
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
