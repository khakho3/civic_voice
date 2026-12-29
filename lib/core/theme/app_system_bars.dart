import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The phone's own bars under every screen: the time, signal and battery are
/// dark on the light theme and light on the dark one.
///
/// Android keeps the last style it was given, so a screen that asks for none
/// keeps the one from the screen before it. This sits above the navigator and
/// gives every screen the theme's own. A screen drawn over a photo or a black
/// background puts its own [AnnotatedRegion] inside, which wins while it is
/// under the bar.
class AppSystemBars extends StatelessWidget {
  const AppSystemBars({super.key, required this.child});

  final Widget child;

  static SystemUiOverlayStyle of(ThemeData theme) =>
      over(theme.brightness, navigation: theme.scaffoldBackgroundColor);

  /// Readable icons over something [surface] bright or dark, whatever the
  /// theme: a photo, or the black of the photo viewer.
  static SystemUiOverlayStyle over(Brightness surface, {Color? navigation}) {
    final icons = surface == Brightness.dark
        ? Brightness.light
        : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      // iOS reads how bright the bar is, not its icons.
      statusBarBrightness: surface,
      systemNavigationBarColor: navigation,
      systemNavigationBarIconBrightness: navigation == null ? null : icons,
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: of(Theme.of(context)),
    child: child,
  );
}
