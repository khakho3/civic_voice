/// Civic Glass Design System — Asset Path Constants.
///
/// Centralizes every asset path declared in `pubspec.yaml` so no screen ever
/// embeds a raw asset string literal. Add new entries here at the same time
/// you register the file under `flutter: assets:` in `pubspec.yaml`.
library;

/// Branding assets — see `assets/branding/` and the pubspec `assets:` list.
/// Launcher-icon and splash sources (logo.png, icon_flat.png,
/// icon_foreground.png, icon_monochrome.png, favicon.png) stay in the repo for
/// the icon tools but are not bundled: no screen draws them (Dec 22, size).
abstract final class AppAssets {
  const AppAssets._();

  /// In-app usage logo (e.g. app bar, splash, empty states).
  static const String logoApp = 'assets/branding/logo_app.webp';

  /// Illustration hero used by the Login and Registration screens.
  static const String authHero = 'assets/branding/auth_hero.webp';

  /// Centered mark used by the native splash configuration.
  static const String splashIcon = 'assets/branding/splash_icon.png';

  /// SIL Open Font License for the bundled Inter font files.
  static const String interLicense = 'assets/fonts/Inter-OFL.txt';
  static const String lucideLicense = 'assets/fonts/Lucide-LICENSE.txt';

  /// Onboarding illustration for reporting a community issue.
  static const String onboardingReport =
      'assets/branding/onboarding_report.webp';

  /// Onboarding illustration for tracking a submitted report.
  static const String onboardingTrack =
      'assets/branding/onboarding_track.webp';

  /// Onboarding illustration for resolving issues as a community.
  static const String onboardingResolve =
      'assets/branding/onboarding_resolve.webp';
}
