import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'glass_card.dart';

/// One figure in a stats card, in the Municipal home arrangement every stats
/// card uses (Franz, Dec 21): big number top left, a tinted rounded-square
/// icon top right, the label under the number. [delta] sits beside the
/// number and [note] under the label. Screens keep their own grid and
/// dividers; this is only the cell.
class StatCell extends StatelessWidget {
  const StatCell({
    super.key,
    required this.value,
    required this.label,
    required this.icon,
    required this.accent,
    this.delta,
    this.note,
    this.onTap,
    this.valueColor,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final String value;
  final String label;
  final IconData icon;

  /// The figure's hue; the icon draws in its readable ink on a 12% wash.
  final Color accent;
  final String? delta;
  final String? note;
  final VoidCallback? onTap;

  /// Colours the number itself, for a figure that needs attention.
  final Color? valueColor;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final tint = semantic.foregroundFor(accent);
    final secondary = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final body = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        value,
                        style: theme.textTheme.headlineMedium?.copyWith(
                          color: valueColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (delta != null)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            start: AppSpacing.xs,
                            bottom: 4,
                          ),
                          child: Text(
                            delta!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: tint,
                              fontWeight: AppFontWeight.semiBold,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: AppIconSize.lg,
                height: AppIconSize.lg,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.12),
                  borderRadius: AppRadius.allSm,
                ),
                child: Icon(icon, size: AppIconSize.md, color: tint),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            style: secondary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          if (note != null) ...[
            const SizedBox(height: 2),
            Text(
              note!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
    final labelled = Semantics(
      container: true,
      button: onTap != null,
      excludeSemantics: true,
      label: [label, value, ?delta, ?note].join(', '),
      child: body,
    );
    if (onTap == null) return labelled;
    return InkWell(onTap: onTap, child: labelled);
  }
}

/// Several [StatCell]s in one card, split by thin dividers, two to a row
/// (or [columns]). Rows are padded out with empty cells.
class StatCellGrid extends StatelessWidget {
  const StatCellGrid({super.key, required this.cells, this.columns = 2});

  final List<Widget> cells;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final divider = BorderSide(
      color: semantic.glassBorder.withValues(
        alpha: semantic.glassBorder.a * 0.6,
      ),
      width: AppDimensions.borderWidthThin,
    );
    final padded = [
      ...cells,
      for (var i = 0; i < (columns - cells.length % columns) % columns; i++)
        const SizedBox.shrink(),
    ];
    return GlassCard(
      padding: EdgeInsets.zero,
      child: Table(
        border: TableBorder(horizontalInside: divider, verticalInside: divider),
        children: [
          for (var i = 0; i < padded.length; i += columns)
            TableRow(children: padded.sublist(i, i + columns)),
        ],
      ),
    );
  }
}
