import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_radius.dart';
import 'app_spacing.dart';

/// The one look for everything that opens over a page from a control: the
/// Profile theme menu, dropdown fields and overflow menus. Matches web's
/// shared menu.
///
/// A menu has to read as separate from whatever it covers, so the dark fill
/// is lighter than any card (#141414, #1C1C1C) and both themes add a border
/// and a shadow.
abstract final class AppMenuTheme {
  const AppMenuTheme._();

  static Color fill(Brightness brightness) => brightness == Brightness.dark
      ? const Color(0xFF262626)
      : const Color(0xFFFFFFFF);

  static BorderSide border(Brightness brightness) => BorderSide(
    color: brightness == Brightness.dark
        ? const Color(0xFF404040)
        : const Color(0xFFD4D4D4),
  );

  /// Behind the chosen row; its text is bold `actionText` with a tick.
  static final Color selectedFill = AppColors.primary.withValues(alpha: 0.18);

  static const double _elevation = 8;

  static RoundedRectangleBorder _shape(Brightness brightness) =>
      RoundedRectangleBorder(
        borderRadius: AppComponentRadius.inputField,
        side: border(brightness),
      );

  static MenuThemeData menu(Brightness brightness) => MenuThemeData(
    style: MenuStyle(
      backgroundColor: WidgetStatePropertyAll(fill(brightness)),
      surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
      shadowColor: const WidgetStatePropertyAll(Colors.black),
      elevation: const WidgetStatePropertyAll(_elevation),
      shape: WidgetStatePropertyAll(_shape(brightness)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(vertical: AppSpacing.xs),
      ),
    ),
  );

  static PopupMenuThemeData popup(Brightness brightness) => PopupMenuThemeData(
    color: fill(brightness),
    surfaceTintColor: Colors.transparent,
    shadowColor: Colors.black,
    elevation: _elevation,
    shape: _shape(brightness),
  );
}
