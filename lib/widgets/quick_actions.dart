import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_icons.dart';
import '../core/theme/app_spacing.dart';

/// One shortcut on [QuickActions].
class QuickAction {
  const QuickAction({
    required this.label,
    required this.icon,
    required this.onTap,
    this.id,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String? id;
}

/// A row of shortcut tiles: a tinted icon badge with a short label under it,
/// for destinations that aren't on the bottom bar. The tiles share the row
/// equally; four on a phone sit two by two, so their labels keep whole words.
/// Same layout as the web's QuickActions.
class QuickActions extends StatelessWidget {
  const QuickActions({
    super.key,
    required this.items,
    this.title = 'Quick actions',
  });

  final List<QuickAction> items;

  /// Null where the tiles need no heading.
  final String? title;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title case final title?) ...[
          Semantics(
            header: true,
            child: Text(title, style: theme.textTheme.titleMedium),
          ),
          const SizedBox(height: AppSpacing.sm),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            final perRow = items.length > 3 && constraints.maxWidth < 480
                ? 2
                : items.length;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var start = 0; start < items.length; start += perRow) ...[
                  if (start > 0) const SizedBox(height: AppSpacing.sm),
                  _row(items.skip(start).take(perRow).toList()),
                ],
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _row(List<QuickAction> row) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < row.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(child: _Tile(item: row[i])),
        ],
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({required this.item});

  final QuickAction item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    return Material(
      key: ValueKey('quick-action-${item.id ?? item.label}'),
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: semantic.glassBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 88),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(
                    item.icon,
                    size: AppIconSize.md,
                    color: semantic.actionText,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  item.label,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
