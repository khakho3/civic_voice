import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// One row of a pick-one sheet. The chosen row is filled gold, with bold gold
/// text and a tick; web does the same. Menus use [choiceMenuStyle].
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = selected
        ? AppSemanticColors.of(context).actionText
        : theme.colorScheme.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.xs / 2,
      ),
      child: Semantics(
        button: true,
        inMutuallyExclusiveGroup: true,
        selected: selected,
        child: Material(
          color: selected ? AppMenuTheme.selectedFill : Colors.transparent,
          borderRadius: AppRadius.allMd,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: ink,
                          fontWeight: selected ? AppFontWeight.semiBold : null,
                        ),
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: AppSpacing.sm),
                      Icon(AppIcons.check, size: AppIconSize.md, color: ink),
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

/// The same look for a [MenuItemButton]; add [AppIcons.check] as its
/// `trailingIcon` when chosen.
ButtonStyle choiceMenuStyle(BuildContext context, {required bool selected}) {
  final theme = Theme.of(context);
  final ink = AppSemanticColors.of(context).actionText;
  return MenuItemButton.styleFrom(
    minimumSize: const Size(0, AppDimensions.controlHeightStandard),
    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
    backgroundColor: selected ? AppMenuTheme.selectedFill : null,
    foregroundColor: selected ? ink : theme.colorScheme.onSurface,
    iconColor: selected ? ink : theme.colorScheme.onSurfaceVariant,
    textStyle: theme.textTheme.bodyLarge?.copyWith(
      fontWeight: selected ? AppFontWeight.semiBold : null,
    ),
  );
}
