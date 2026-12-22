import 'package:flutter/material.dart';

import '../core/constants/app_assets.dart';
import '../core/theme/app_spacing.dart';

/// The opening animation after the system splash (Franz, Dec 22).
///
/// The system splash (flutter_native_splash; on Android 12+ the system
/// SplashScreen with its circle mask) stays as it is. When the app is ready,
/// this sits on top of it with the same mark, size and colour, so the hand-
/// over is invisible, then: the mark dips to 85% (about 150 ms), grows and
/// fades out over the splash colour (about 270 ms), and only then the app
/// fades in (about 180 ms), so the two never overlap. About 0.6 s in all,
/// under Android's one-second guidance. With reduce motion on, it's a short
/// fade only.
class LaunchReveal extends StatefulWidget {
  const LaunchReveal({super.key, required this.enabled, required this.child});

  /// Only on a real cold start. Tests and deep links open without it.
  final bool enabled;
  final Widget child;

  static const duration = Duration(milliseconds: 600);
  static const reducedDuration = Duration(milliseconds: 180);

  /// Same as flutter_native_splash's colours in pubspec.yaml.
  static const lightBackground = Color(0xFFFAFAFA);
  static const darkBackground = Color(0xFF0A0A0A);

  /// Same box as the launch surface in main.dart, so the mark doesn't jump.
  static const markSize = AppSpacing.xxxxl * 2;

  @override
  State<LaunchReveal> createState() => _LaunchRevealState();
}

class _LaunchRevealState extends State<LaunchReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: LaunchReveal.duration,
  );
  late bool _done = !widget.enabled;
  bool _reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void initState() {
    super.initState();
    if (_done) return;
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() => _done = true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _controller.duration = _reduced
          ? LaunchReveal.reducedDuration
          : LaunchReveal.duration;
      _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final background = dark
        ? LaunchReveal.darkBackground
        : LaunchReveal.lightBackground;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        IgnorePointer(
          child: AnimatedBuilder(
            key: const ValueKey('launch-reveal'),
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              double scale;
              double markOpacity;
              double backgroundOpacity;
              if (_reduced) {
                scale = 1;
                markOpacity = 1 - t;
                backgroundOpacity = 1 - t;
              } else if (t < 0.25) {
                // Dip.
                scale =
                    1 -
                    0.15 *
                        Curves.easeInOut.transform((t / 0.25).clamp(0.0, 1.0));
                markOpacity = 1;
                backgroundOpacity = 1;
              } else if (t < 0.7) {
                // Grow and fade out over the splash colour. The app stays
                // hidden until the mark has gone (Franz, Dec 22).
                final g = ((t - 0.25) / 0.45).clamp(0.0, 1.0);
                scale = 0.85 + (7 - 0.85) * Curves.easeInCubic.transform(g);
                markOpacity = 1 - Curves.easeIn.transform(g);
                backgroundOpacity = 1;
              } else {
                // Then the app fades in.
                scale = 7;
                markOpacity = 0;
                backgroundOpacity =
                    1 -
                    Curves.easeOut.transform(((t - 0.7) / 0.3).clamp(0.0, 1.0));
              }
              return ColoredBox(
                color: background.withValues(alpha: backgroundOpacity),
                child: Center(
                  child: Opacity(
                    opacity: markOpacity,
                    child: Transform.scale(
                      scale: scale,
                      child: Image.asset(
                        AppAssets.splashIcon,
                        width: LaunchReveal.markSize,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
