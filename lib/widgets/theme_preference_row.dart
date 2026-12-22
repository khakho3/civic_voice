import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/theme/theme_controller.dart';
import '../services/app_haptics.dart';
import 'profile_preference_row.dart';

/// Compact System/Light/Dark menu for every Profile preference group.
///
/// The visible row deliberately omits a duplicate selected-value label: its
/// leading icon reflects the choice (System, sun for Light, moon for Dark),
/// a far-right chevron opens the menu, the open menu marks the current
/// choice with a check, and the row exposes the value semantically. A manual choice beats the OS; System follows it live
/// ([ThemeController] stays the single source of truth).
class ThemePreferenceRow extends StatefulWidget {
  const ThemePreferenceRow({super.key});

  @override
  State<ThemePreferenceRow> createState() => _ThemePreferenceRowState();
}

class _ThemePreferenceRowState extends State<ThemePreferenceRow> {
  final MenuController _menuController = MenuController();
  double _rowWidth = 0;

  static const double _minMenuWidth = 220;

  /// Wide enough for the longest option at the current text size, but never
  /// past the row's own 16px insets.
  double _menuWidth(BuildContext context, TextStyle? style) {
    var label = 0.0;
    for (final option in _options) {
      final painter = TextPainter(
        text: TextSpan(text: option.label, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      label = math.max(label, painter.width);
      painter.dispose();
    }
    // Both icons with their gaps, the side padding and the border.
    const extras = (AppIconSize.sm + AppSpacing.md) * 2 + AppSpacing.md * 2 + 2;
    final widest = math.max(0.0, _rowWidth - AppSpacing.md * 2);
    return math.min(widest, math.max(_minMenuWidth, label + extras));
  }

  void _toggle(BuildContext anchor) {
    if (_menuController.isOpen) {
      _menuController.close();
      return;
    }
    // The menu is placed from the row's width, so read it just before opening.
    setState(() => _rowWidth = anchor.size?.width ?? 0);
    _menuController.open();
  }

  static const _options = <({ThemeMode mode, String label, IconData icon})>[
    (
      mode: ThemeMode.system,
      label: 'System (Default)',
      icon: AppIcons.systemTheme,
    ),
    (mode: ThemeMode.light, label: 'Light', icon: AppIcons.sun),
    (mode: ThemeMode.dark, label: 'Dark', icon: AppIcons.moon),
  ];

  void _select(ThemeMode mode) {
    AppHaptics.activate();
    _menuController.close();
    unawaited(ThemeController.setThemeMode(mode));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final selectedInk = AppSemanticColors.of(context).actionText;
    final selectedStyle = theme.textTheme.bodyLarge?.copyWith(
      fontWeight: AppFontWeight.semiBold,
    );
    final menuWidth = _menuWidth(context, selectedStyle);

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ThemeController.mode,
      builder: (context, mode, _) {
        final selected = _options.firstWhere((option) => option.mode == mode);
        return MenuAnchor(
          controller: _menuController,
          consumeOutsideTap: true,
          // Right edges line up: the menu ends where the chevron ends.
          alignmentOffset: Offset(
            _rowWidth - AppSpacing.md - menuWidth,
            AppSpacing.xs,
          ),
          style: const MenuStyle(alignment: Alignment.bottomLeft),
          menuChildren: [
            for (final option in _options)
              MenuItemButton(
                onPressed: () => _select(option.mode),
                style: MenuItemButton.styleFrom(
                  fixedSize: Size.fromWidth(menuWidth),
                  minimumSize: const Size(
                    0,
                    AppDimensions.controlHeightStandard,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  backgroundColor: option.mode == mode
                      ? AppMenuTheme.selectedFill
                      : null,
                  foregroundColor: option.mode == mode
                      ? selectedInk
                      : colorScheme.onSurface,
                  iconColor: option.mode == mode
                      ? selectedInk
                      : colorScheme.onSurfaceVariant,
                  textStyle: option.mode == mode
                      ? selectedStyle
                      : theme.textTheme.bodyLarge,
                ),
                leadingIcon: Icon(option.icon, size: AppIconSize.sm),
                trailingIcon: option.mode == mode
                    ? Icon(
                        AppIcons.success,
                        size: AppIconSize.sm,
                        semanticLabel: 'Selected',
                        color: selectedInk,
                      )
                    : null,
                child: Text(option.label),
              ),
          ],
          builder: (anchorContext, _, _) => Semantics(
            button: true,
            label: 'Theme',
            value: selected.label,
            hint: 'Choose app theme',
            excludeSemantics: true,
            child: ProfilePreferenceRow(
              // The leading icon shows the chosen option (System keeps its
              // own icon even while the OS flips light/dark); the value
              // itself stays out of the visible row.
              icon: selected.icon,
              label: 'Theme',
              trailing: Icon(
                AppIcons.chevronDown,
                size: AppIconSize.sm,
                color: colorScheme.onSurfaceVariant,
              ),
              onTap: () => _toggle(anchorContext),
            ),
          ),
        );
      },
    );
  }
}
