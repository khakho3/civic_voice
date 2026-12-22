/// Civic Glass Design System — Dark Theme.
///
/// Structurally mirrors [AppLightTheme] section-for-section so the two stay
/// consistent as the system evolves — when you change a section here, change
/// the matching section there.
///
/// Source: CivicVoice Design System Requirements §19.3 "Dark Theme".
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

/// Builds and exposes the approved Civic Glass dark [ThemeData].
///
/// `surfaceTintColor` is pinned to [Colors.transparent] throughout — see
/// [AppLightTheme] for the rationale (preserving the approved §19.3 surface
/// hexes at every elevation level instead of Material 3's automatic tint).
abstract final class AppDarkTheme {
  const AppDarkTheme._();

  static final ColorScheme _colorScheme =
      ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: Brightness.dark,
      ).copyWith(
        primary: AppColors.primaryDark,
        onPrimary: AppColors.onPrimary,
        // See AppLightTheme: no approved "Secondary Brand" color exists yet
        // (CL-001 pending). Secondary Text is reused as a neutral placeholder.
        secondary: AppColorsDark.secondaryText,
        onSecondary: AppColorsDark.primaryText,
        error: AppColors.error,
        onError: AppColors.onError,
        surface: AppColorsDark.primarySurface,
        onSurface: AppColorsDark.primaryText,
        // Muted text everywhere (captions, subtitles, helper lines) reads this.
        // Left to fromSeed it came out a warm, yellow-tinted grey from the
        // gold seed; pinned to the same neutral grey as web's --text-secondary.
        onSurfaceVariant: AppColorsDark.secondaryText,
        surfaceContainerLowest: AppColorsDark.canvas,
        surfaceContainerLow: AppColorsDark.secondarySurface,
        surfaceContainer: AppColorsDark.secondarySurface,
        surfaceContainerHigh: AppColorsDark.secondarySurface,
        surfaceContainerHighest: AppColorsDark.secondarySurface,
        outline: AppColorsDark.border,
        outlineVariant: AppColorsDark.border,
        shadow: Colors.black,
      );

  static final TextTheme _textTheme = AppTypography.textTheme(
    primaryText: AppColorsDark.primaryText,
    secondaryText: AppColorsDark.secondaryText,
  );

  /// The approved Civic Glass dark theme.
  static final ThemeData theme = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: _colorScheme,
    scaffoldBackgroundColor: AppColorsDark.canvas,
    fontFamily: AppTypography.fontFamily,
    textTheme: _textTheme,
    splashFactory: NoSplash.splashFactory,
    pageTransitionsTheme: AppMotion.pageTransitionsTheme,

    extensions: const <ThemeExtension<dynamic>>[AppSemanticColors.dark],

    menuTheme: AppMenuTheme.menu(Brightness.dark),
    popupMenuTheme: AppMenuTheme.popup(Brightness.dark),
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
      color: AppColorsDark.primaryText,
      size: AppIconSize.standard,
    ),
    primaryIconTheme: const IconThemeData(
      color: AppColorsDark.primaryText,
      size: AppIconSize.standard,
    ),

    dividerTheme: const DividerThemeData(
      color: AppColorsDark.border,
      thickness: AppDimensions.borderWidthThin,
      space: 1,
    ),

    appBarTheme: AppBarTheme(
      backgroundColor: AppColorsDark.primarySurface,
      foregroundColor: AppColorsDark.primaryText,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.level0,
      scrolledUnderElevation: AppElevation.level1,
      centerTitle: false, // Text Rule 3: left-aligned by default.
      titleTextStyle: _textTheme.headlineSmall,
      iconTheme: const IconThemeData(
        color: AppColorsDark.primaryText,
        size: AppIconSize.standard,
      ),
    ),

    cardTheme: CardThemeData(
      color: AppColorsDark.primarySurface,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.level1,
      shadowColor: Colors.black,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.card,
      ),
      clipBehavior: Clip.antiAlias,
    ),

    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: AppColorsDark.secondarySurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(color: AppColorsDark.controlBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(color: AppColorsDark.controlBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: AppComponentRadius.inputField,
        borderSide: const BorderSide(
          color: AppColors.primaryDark,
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
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
        if (states.contains(WidgetState.error)) {
          return _textTheme.bodyLarge!.copyWith(color: AppColors.errorTextDark);
        }
        return _textTheme.bodyLarge!.copyWith(
          color: states.contains(WidgetState.focused)
              ? AppColors.primaryDark
              : AppColorsDark.secondaryText,
        );
      }),
      hintStyle: _textTheme.bodyLarge?.copyWith(
        color: AppColorsDark.secondaryText,
      ),
      // Error red #DC2626 is 3.59:1 on charcoal; error text uses the lighter
      // readable variant.
      errorStyle: _textTheme.bodySmall?.copyWith(
        color: AppColors.errorTextDark,
      ),
    ),

    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primaryDark,
    ),

    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.primaryDark,
      selectionColor: AppColors.primaryDark.withValues(alpha: 0.32),
      selectionHandleColor: AppColors.primaryDark,
    ),

    radioTheme: RadioThemeData(
      overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primaryDark
            : AppColorsDark.secondaryText,
      ),
    ),

    checkboxTheme: CheckboxThemeData(
      overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
      side: const BorderSide(
        color: AppColorsDark.secondaryText,
        width: AppDimensions.borderWidthFocused,
      ),
      fillColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected)
            ? AppColors.primaryDark
            : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(AppColors.onPrimary),
    ),

    listTileTheme: const ListTileThemeData(
      selectedColor: AppColors.primaryDark,
    ),

    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primaryDark,
        foregroundColor: AppColors.onPrimary,
        disabledBackgroundColor: AppColorsDark.border,
        disabledForegroundColor: AppColorsDark.secondaryText,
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
        backgroundColor: AppColors.primaryDark,
        foregroundColor: AppColors.onPrimary,
        minimumSize: const Size(64, AppDimensions.controlHeightStandard),
        shape: const RoundedRectangleBorder(
          borderRadius: AppComponentRadius.button,
        ),
        textStyle: _textTheme.labelLarge,
      ).copyWith(overlayColor: AppInteraction.overlay(_colorScheme.onPrimary)),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primaryDark,
        disabledForegroundColor: AppColorsDark.secondaryText,
        // Keep interactive outlined actions visibly gold against charcoal;
        // structural card and divider outlines remain neutral.
        side: const BorderSide(color: AppColors.primaryDark),
        minimumSize: const Size(64, AppDimensions.controlHeightStandard),
        shape: const RoundedRectangleBorder(
          borderRadius: AppComponentRadius.button,
        ),
        textStyle: _textTheme.labelLarge,
      ).copyWith(overlayColor: AppInteraction.overlay(_colorScheme.primary)),
    ),

    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primaryDark,
        disabledForegroundColor: AppColorsDark.secondaryText,
        minimumSize: const Size(64, AppDimensions.controlHeightStandard),
        shape: const RoundedRectangleBorder(
          borderRadius: AppComponentRadius.button,
        ),
        textStyle: _textTheme.labelLarge,
      ).copyWith(overlayColor: AppInteraction.overlay(_colorScheme.primary)),
    ),

    // See AppLightTheme for why these are glass (AppColorsDark.glassSurface)
    // rather than the opaque primary surface.
    dialogTheme: DialogThemeData(
      backgroundColor: AppColorsDark.glassSurface,
      surfaceTintColor: Colors.transparent,
      elevation: AppElevation.level2,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.dialog,
      ),
      titleTextStyle: _textTheme.headlineSmall,
      contentTextStyle: _textTheme.bodyMedium,
    ),

    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: AppColorsDark.glassSurface,
      surfaceTintColor: Colors.transparent,
      modalBackgroundColor: AppColorsDark.glassSurface,
      elevation: AppElevation.level2,
      modalElevation: AppElevation.level2,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.bottomSheet,
      ),
      showDragHandle: true,
      dragHandleColor: AppColorsDark.border,
    ),

    navigationBarTheme: NavigationBarThemeData(
      overlayColor: AppInteraction.overlay(_colorScheme.onSurface),
      backgroundColor: AppColorsDark.primarySurface,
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
          color: selected ? AppColors.primaryDark : AppColorsDark.secondaryText,
          fontWeight: selected ? AppFontWeight.semiBold : AppFontWeight.medium,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? AppColors.primaryDark : AppColorsDark.secondaryText,
          size: AppIconSize.standard,
        );
      }),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
    ),

    chipTheme: ChipThemeData(
      backgroundColor: AppColorsDark.secondarySurface,
      selectedColor: AppColors.primaryDark.withValues(alpha: 0.24),
      disabledColor: AppColorsDark.secondarySurface,
      labelStyle: _textTheme.labelMedium,
      secondaryLabelStyle: _textTheme.labelMedium?.copyWith(
        color: AppColors.primaryDark,
      ),
      side: const BorderSide(color: AppColorsDark.border),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
    ),

    // Light inverse surface in the dark theme, like web's surface-inverse, so
    // the message bar stands off the charcoal pages.
    snackBarTheme: SnackBarThemeData(
      backgroundColor: AppColorsDark.primaryText,
      contentTextStyle: _textTheme.bodySmall?.copyWith(
        color: AppColorsLight.surfaceInverse,
      ),
      actionTextColor: AppColors.primaryText,
      disabledActionTextColor: AppColorsLight.secondaryText,
      closeIconColor: AppColorsLight.surfaceInverse,
      behavior: SnackBarBehavior.floating,
      elevation: AppElevation.level2,
      shape: const RoundedRectangleBorder(
        borderRadius: AppComponentRadius.inputField,
      ),
    ),

    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
        color: AppColorsDark.secondarySurface,
        borderRadius: AppRadius.allXs,
      ),
      textStyle: _textTheme.bodySmall?.copyWith(
        color: AppColorsDark.primaryText,
      ),
    ),

    badgeTheme: const BadgeThemeData(
      backgroundColor: AppColors.error,
      textColor: AppColors.onError,
    ),

    dividerColor: AppColorsDark.border,
    disabledColor: AppColorsDark.secondaryText,
    hintColor: AppColorsDark.secondaryText,
    highlightColor: AppInteraction.pressedTint(_colorScheme.onSurface),
    focusColor: AppColors.primaryDark.withValues(alpha: 0.20),
  );
}
