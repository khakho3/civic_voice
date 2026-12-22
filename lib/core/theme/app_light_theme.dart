/// Civic Glass Design System — Light Theme.
///
/// Composes every token file (colors, typography, spacing, radius,
/// elevation, icons) into a single Material 3 [ThemeData], so no screen ever
/// builds its own `ThemeData` or reaches for a raw color/size literal.
///
/// Source: CivicVoice Design System Requirements §19.3 "Light Theme".
library;

import 'package:flutter/material.dart';

import '../constants/app_dimensions.dart';
import 'app_colors.dart';
import 'app_elevation.dart';
import 'app_icons.dart';
import 'app_interaction.dart';
import 'app_menu_theme.dart';
import 'app_motion.dart';
import 'app_radius.dart';
import 'app_typography.dart';

/// Builds and exposes the approved Civic Glass light [ThemeData].
///
/// `surfaceTintColor` is pinned to [Colors.transparent] on every component
/// sub-theme below. Material 3 otherwise tints elevated surfaces with
/// `colorScheme.surfaceTint` automatically, which would silently shift the
/// approved surface hexes (§19.3) away from spec as elevation increases —
/// Governance Rule 1 prohibits introducing unapproved colors this way.
/// Hierarchy is instead communicated through [AppElevation] shadow/elevation
/// values alone.
abstract final class AppLightTheme {
  const AppLightTheme._();

  static final ColorScheme _colorScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.light,
      ).copyWith(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        // No "Secondary Brand" color has been formally approved yet (see
        // CL-001 Design Enhancement checklist). The approved Secondary Text
        // token is reused here as a neutral, accessible placeholder until a
        // brand secondary is defined.
        secondary: AppColorsLight.secondaryText,
        onSecondary: AppColorsLight.primarySurface,
        error: AppColors.error,
        onError: AppColors.onError,
        surface: AppColorsLight.primarySurface,
        onSurface: AppColorsLight.primaryText,
        // Muted text everywhere (captions, subtitles, helper lines) reads this.
        // Left to fromSeed it came out a warm, yellow-tinted grey from the
        // gold seed; pinned to the same neutral grey as web's --text-secondary.
        onSurfaceVariant: AppColorsLight.secondaryText,
        surfaceContainerLowest: AppColorsLight.canvas,
        surfaceContainerLow: AppColorsLight.secondarySurface,
        surfaceContainer: AppColorsLight.secondarySurface,
        surfaceContainerHigh: AppColorsLight.secondarySurface,
        surfaceContainerHighest: AppColorsLight.secondarySurface,
        outline: AppColorsLight.border,
        outlineVariant: AppColorsLight.border,
        shadow: AppColorsLight.primaryText,
      );

  static final TextTheme _textTheme = AppTypography.textTheme(
    primaryText: AppColorsLight.primaryText,
    secondaryText: AppColorsLight.secondaryText,
  );

  /// The approved Civic Glass light theme.
  static final ThemeData theme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: _colorScheme,
    scaffoldBackgroundColor: AppColorsLight.canvas,
    fontFamily: AppTypography.fontFamily,
    textTheme: _textTheme,
    splashFactory: NoSplash.splashFactory,
    pageTransitionsTheme: AppMotion.pageTransitionsTheme,

    extensions: const <ThemeExtension<dynamic>>[AppSemanticColors.light],

    menuTheme: AppMenuTheme.menu(Brightness.light),
    popupMenuTheme: AppMenuTheme.popup(Brightness.light),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        overlayColor: AppInteraction.overlay(_colorScheme.onSurfaceVariant),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
      ),
    ),
    switchTheme: SwitchThemeData(
      overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
    ),

    iconTheme: const IconThemeData(
      color: AppColorsLight.primaryText,
      size: AppIconSize.standard,
    ),
    primaryIconTheme: const IconThemeData(
      color: AppColors.onPrimary,
      size: AppIconSize.standard,
    ),

    dividerTheme: const DividerThemeData(
      color: AppColorsLight.border,
      thickness: AppDimensions.borderWidthThin,
      space: 1,
    ),

    appBarTheme: AppBarTheme(
      backgroundColor: AppColorsLight.primarySurface,
      foregroundColor: AppColorsLight.primaryText,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.level0,
      scrolledUnderElevation: AppElevation.level1,
      centerTitle: false, // Text Rule 3: left-aligned by default.
      titleTextStyle: _textTheme.headlineSmall,
      iconTheme: const IconThemeData(
        color: AppColorsLight.primaryText,
        size: AppIconSize.standard,
      ),
    ),

    cardTheme: CardThemeData(
      color: AppColorsLight.primarySurface,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.level1,
      shadowColor: AppColorsLight.primaryText,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.card,
      ),
      clipBehavior: Clip.antiAlias,
    ),

    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColorsLight.secondarySurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      // Field outlines carry meaning, so they use the 3:1 control outline,
      // not the decorative hairline (matches the dark theme).
      border: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(color: AppColors.controlBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(color: AppColors.controlBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(
          color: AppColors.focus,
          width: AppDimensions.borderWidthFocused,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(
          color: AppColors.error,
          width: AppDimensions.borderWidthFocused,
        ),
      ),
      labelStyle: _textTheme.bodyLarge,
      // Material's focused floating label defaults to colorScheme.primary,
      // which is the gold fill (1.47:1 on white); use the focus ink.
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
        if (states.contains(WidgetState.error)) {
          return _textTheme.bodyLarge!.copyWith(
            color: AppColors.errorTextLight,
          );
        }
        return _textTheme.bodyLarge!.copyWith(
          color: states.contains(WidgetState.focused)
              ? AppColors.focus
              : AppColorsLight.secondaryText,
        );
      }),
      hintStyle: _textTheme.bodyLarge?.copyWith(
        color: AppColorsLight.secondaryText,
      ),
      errorStyle: _textTheme.bodySmall?.copyWith(
        color: AppColors.errorTextLight,
      ),
    ),

    // Spinners and other indicators drawn on a surface use the accessible
    // action ink, not the gold fill. Determinate progress bars that should
    // read as a gold fill pass their value color explicitly.
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primaryText,
    ),

    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.focus,
      selectionColor: AppColors.primary.withValues(alpha: 0.4),
      selectionHandleColor: AppColors.focus,
    ),

    radioTheme: RadioThemeData(
      overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primaryText
            : AppColorsLight.secondaryText,
      ),
    ),

    checkboxTheme: CheckboxThemeData(
      overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
      side: const BorderSide(
        color: AppColors.controlBorder,
        width: AppDimensions.borderWidthFocused,
      ),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primary
            : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(AppColors.onPrimary),
    ),

    listTileTheme: const ListTileThemeData(
      selectedColor: AppColors.primaryText,
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        disabledBackgroundColor: AppColorsLight.border,
        disabledForegroundColor: AppColorsLight.secondaryText,
        // Intrinsic width by default — see textButtonTheme below.
        minimumSize: const Size(64, AppDimensions.controlHeightStandard),
        shape: const RoundedRectangleBorder(
          borderRadius: AppComponentRadius.button,
        ),
        textStyle: _textTheme.labelLarge,
        elevation: AppElevation.level0,
      ).copyWith(overlayColor: AppInteraction.overlay(_colorScheme.onPrimary)),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        // Intrinsic width by default — see textButtonTheme below.
        minimumSize: const Size(64, AppDimensions.controlHeightStandard),
        shape: const RoundedRectangleBorder(
          borderRadius: AppComponentRadius.button,
        ),
        textStyle: _textTheme.labelLarge,
      ).copyWith(overlayColor: AppInteraction.overlay(_colorScheme.onPrimary)),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryText,
        disabledForegroundColor: AppColorsLight.secondaryText,
        // Action outlines carry the restrained gold control border. Structural
        // card and divider outlines remain neutral elsewhere in the scheme.
        side: const BorderSide(color: AppColors.controlBorder),
        // Intrinsic width by default — see textButtonTheme below.
        minimumSize: const Size(64, AppDimensions.controlHeightStandard),
        shape: const RoundedRectangleBorder(
          borderRadius: AppComponentRadius.button,
        ),
        textStyle: _textTheme.labelLarge,
      ).copyWith(overlayColor: AppInteraction.overlay(_colorScheme.primary)),
    ),

    // Every button theme above uses a 64px intrinsic-width minimum, not a
    // full-width default: some buttons need their natural width (e.g. a
    // "Reject" button beside an Expanded "Verify Report" in a Row), and a
    // widget wrapped in a full-width theme default cannot un-request that
    // width when placed in a context — like a Row — that gives it loose
    // constraints. Screens that want a full-width button wrap it explicitly
    // in Expanded/SizedBox(width: double.infinity) at the call site.
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryText,
        disabledForegroundColor: AppColorsLight.secondaryText,
        minimumSize: const Size(64, AppDimensions.controlHeightStandard),
        shape: const RoundedRectangleBorder(
          borderRadius: AppComponentRadius.button,
        ),
        textStyle: _textTheme.labelLarge,
      ).copyWith(overlayColor: AppInteraction.overlay(_colorScheme.primary)),
    ),

    // Glass (AppColorsLight.glassSurface) rather than the opaque primary
    // surface — §19.10 Glass Usage Rules names dialogs and bottom sheets
    // as permitted glass surfaces alongside nav/cards, and neither holds
    // the kind of long-form/input-heavy content the same rule prohibits
    // glass on (confirms, short pickers — not forms). No bespoke override
    // token exists for either yet (unlike glassNavSurface/glassCardSurface),
    // so this uses the plain glassSurface baseline rather than inventing one.
    dialogTheme: DialogThemeData(
      backgroundColor: AppColorsLight.glassSurface,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.level2,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.dialog,
      ),
      titleTextStyle: _textTheme.headlineSmall,
      contentTextStyle: _textTheme.bodyMedium,
    ),

    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColorsLight.glassSurface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColorsLight.glassSurface,
      elevation: AppElevation.level2,
      modalElevation: AppElevation.level2,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.bottomSheet,
      ),
      showDragHandle: true,
      dragHandleColor: AppColorsLight.border,
    ),

    navigationBarTheme: NavigationBarThemeData(
      overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
      backgroundColor: AppColorsLight.primarySurface,
      surfaceTintColor: Colors.transparent,
      // No filled indicator pill — active state is icon/label color+weight
      // only, matching Citizen's hand-rolled bottom nav (the approved
      // target style for every module's nav, including Maintenance's
      // stock NavigationBar).
      indicatorColor: Colors.transparent,
      elevation: AppElevation.level1,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return _textTheme.labelMedium?.copyWith(
          color: selected
              ? AppColors.primaryText
              : AppColorsLight.secondaryText,
          fontWeight: selected ? AppFontWeight.semiBold : AppFontWeight.medium,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected
              ? AppColors.primaryText
              : AppColorsLight.secondaryText,
          size: AppIconSize.standard,
        );
      }),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),

    chipTheme: ChipThemeData(
      backgroundColor: AppColorsLight.secondarySurface,
      selectedColor: AppColors.primary.withValues(alpha: 0.12),
      disabledColor: AppColorsLight.secondarySurface,
      labelStyle: _textTheme.labelMedium,
      secondaryLabelStyle: _textTheme.labelMedium?.copyWith(
        color: AppColors.primaryText,
      ),
      side: const BorderSide(color: AppColorsLight.border),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),

    // Fixed dark inverse surface in the light theme, so the action needs the
    // bright gold ink (12.08:1), not the light-surface action text (2.42:1).
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColorsLight.surfaceInverse,
      contentTextStyle: _textTheme.bodyMedium?.copyWith(
        color: AppColorsLight.textInverse,
      ),
      actionTextColor: AppColors.primaryDark,
      disabledActionTextColor: AppColorsLight.textInverse.withValues(
        alpha: 0.6,
      ),
      closeIconColor: AppColorsLight.textInverse,
      behavior: SnackBarBehavior.floating,
      elevation: AppElevation.level2,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.inputField,
      ),
    ),

    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColorsLight.surfaceInverse,
        borderRadius: AppRadius.allXs,
      ),
      textStyle: _textTheme.bodySmall?.copyWith(
        color: AppColorsLight.textInverse,
      ),
    ),

    badgeTheme: const BadgeThemeData(
      backgroundColor: AppColors.error,
      textColor: AppColors.onError,
    ),

    dividerColor: AppColorsLight.border,
    disabledColor: AppColorsLight.secondaryText,
    hintColor: AppColorsLight.secondaryText,
    highlightColor: AppInteraction.pressedTint(_colorScheme.onSurface),
    focusColor: AppColors.focus.withValues(alpha: 0.12),
  );
}
