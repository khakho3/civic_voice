import 'package:civic_voice/core/widgets/press_scale.dart';
import 'dart:async';
import 'dart:ui' as ui;

import '../widgets/auth_presentation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:civic_voice/core/theme/app_system_bars.dart';
import 'package:civic_voice/core/theme/app_theme.dart';

/// AUTH-002 — a concise introduction to CivicVoice's citizen journey.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({
    super.key,
    required this.onGetStarted,
    required this.onContinueAsGuest,
    required this.onLogin,
    this.initialPage = 0,
    this.onOnboardingCompleted,
    this.signupsPaused = false,
  });

  final VoidCallback onGetStarted;

  /// The button says the session is starting until this completes.
  final FutureOr<void> Function() onContinueAsGuest;
  final VoidCallback onLogin;
  final int initialPage;
  final VoidCallback? onOnboardingCompleted;

  /// While the API pauses new citizen sign-ups, Get Started and Continue as
  /// Guest stay closed and a short note says why. Log in stays open.
  final bool signupsPaused;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  static const _slides = <_OnboardingContent>[
    _OnboardingContent(
      headline: 'Report.',
      description: 'See an issue in your community? Report it in seconds.',
      asset: AppAssets.onboardingReport,
      semanticsLabel: 'Citizen reporting a community issue',
    ),
    _OnboardingContent(
      headline: 'Track.',
      description: "Follow every report's progress in real time.",
      asset: AppAssets.onboardingTrack,
      semanticsLabel: 'Citizen tracking the progress of a report',
    ),
    _OnboardingContent(
      headline: 'Resolve.',
      description:
          'Work together with local government to build a better community.',
      asset: AppAssets.onboardingResolve,
      semanticsLabel: 'Community members working together to resolve an issue',
    ),
  ];

  late final PageController _pageController;
  bool _startingGuest = false;

  Future<void> _continueAsGuest() async {
    if (_startingGuest) return;
    setState(() => _startingGuest = true);
    try {
      await widget.onContinueAsGuest();
    } finally {
      if (mounted) setState(() => _startingGuest = false);
    }
  }

  late int _currentPage;

  /// Where the pager is heading. Next/Previous step from here rather than
  /// from [_currentPage] (which only updates halfway through a swipe), so
  /// rapid taps advance one page each and never overshoot the ends.
  late int _targetPage;

  @override
  void initState() {
    super.initState();
    _currentPage = widget.initialPage.clamp(0, _slides.length - 1);
    _targetPage = _currentPage;
    _pageController = PageController(initialPage: _currentPage);
  }

  bool _artworkCached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_artworkCached) return;
    _artworkCached = true;
    for (final slide in _slides) {
      precacheImage(AssetImage(slide.asset), context);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  /// Onboarding eases out over the full page-transition duration, avoiding
  /// a slow start followed by a sudden acceleration.
  /// Reduced motion jumps straight to the page.
  void _goToPage(int page) {
    final target = page.clamp(0, _slides.length - 1);
    final steps = (target - _targetPage).abs();
    if (steps == 0) return;
    _targetPage = target;
    if (AppMotion.reduceMotion(context)) {
      _pageController.jumpToPage(target);
      return;
    }
    _pageController.animateToPage(
      target,
      duration: AppMotionDuration.pageTransition,
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxContentWidth = context.isTabletLayout
        ? AppDimensions.maxContentWidth
        : AppBreakpoints.largeMobile;
    final reduceMotion = AppMotion.reduceMotion(context);

    // Option B (Franz, Dec 22): the picture fills the top of the screen and
    // fades into the background. Only what changes moves: the picture
    // crossfades in place, the words hand over, the dots stretch across.
    // Skip, the dots and the main button never move. Swiping still works:
    // the PageView below drives everything from its page position.
    return Scaffold(
      body: AuthBackdrop(
        onboarding: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Wide screens (tablet landscape) put the picture beside the
            // words instead of above them, so the square art isn't cut into
            // a thin strip.
            final sideBySide =
                constraints.maxWidth >= 700 &&
                constraints.maxWidth > constraints.maxHeight * 1.1;
            return AnimatedBuilder(
              animation: _pageController,
              builder: (context, _) {
                final page = _pagePosition;
                final artwork = IgnorePointer(
                  child: _OnboardingArtwork(
                    key: const ValueKey('onboarding-artwork'),
                    slides: _slides,
                    page: page,
                    reduceMotion: reduceMotion,
                    fadeAxis: sideBySide ? Axis.horizontal : Axis.vertical,
                  ),
                );
                final bottom = ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxContentWidth),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IgnorePointer(
                        child: ExcludeSemantics(
                          child: _OnboardingWords(slides: _slides, page: page),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      _OnboardingActions(
                        page: page,
                        currentPage: _currentPage,
                        onNext: () => _goToPage(_targetPage + 1),
                        onGetStarted: widget.onGetStarted,
                        onContinueAsGuest: _continueAsGuest,
                        startingGuest: _startingGuest,
                        onLogin: widget.onLogin,
                        signupsPaused: widget.signupsPaused,
                      ),
                    ],
                  ),
                );
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Gestures and screen-reader pages, under everything.
                    // Each page is transparent; the picture and words are
                    // drawn from the page position, and taps on them fall
                    // through to here so swiping works anywhere.
                    NotificationListener<ScrollEndNotification>(
                      onNotification: (_) {
                        final settled = _pageController.page?.round();
                        if (settled != null) _targetPage = settled;
                        return false;
                      },
                      child: PageView.builder(
                        controller: _pageController,
                        itemCount: _slides.length,
                        onPageChanged: (index) {
                          setState(() => _currentPage = index);
                          if (index == _slides.length - 1) {
                            widget.onOnboardingCompleted?.call();
                          }
                        },
                        itemBuilder: (context, index) => Semantics(
                          container: true,
                          label:
                              '${_slides[index].semanticsLabel}. '
                              '${_slides[index].headline} '
                              '${_slides[index].description}',
                          child: const SizedBox.expand(),
                        ),
                      ),
                    ),
                    if (sideBySide)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(child: artwork),
                          Expanded(
                            child: SafeArea(
                              left: false,
                              child: Center(
                                child: Padding(
                                  padding: const EdgeInsets.only(
                                    bottom: AppSpacing.lg,
                                  ),
                                  child: bottom,
                                ),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      // The picture takes whatever height the words and
                      // buttons leave, so they never overlap on short phones.
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            // Bright pictures in both themes.
                            child: AnnotatedRegion<SystemUiOverlayStyle>(
                              value: AppSystemBars.over(Brightness.light),
                              child: artwork,
                            ),
                          ),
                          SafeArea(top: false, child: Center(child: bottom)),
                        ],
                      ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: SafeArea(
                        child: _OnboardingSkip(
                          isVisible: _currentPage < _slides.length - 1,
                          onPressed: () => _goToPage(_slides.length - 1),
                        ),
                      ),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  /// The pager's position as a fraction (1.4 = between Track and Resolve).
  double get _pagePosition =>
      _pageController.hasClients && _pageController.position.haveDimensions
      ? _pageController.page ?? _currentPage.toDouble()
      : _currentPage.toDouble();
}

double _ease(double t) => Curves.easeOutCubic.transform(t.clamp(0.0, 1.0));

/// The full-width picture at the top. Pictures crossfade in place (the new
/// one settles from 104% to 100%) and fade into the background at the
/// bottom, so the words sit on a clean surface.
class _OnboardingArtwork extends StatelessWidget {
  const _OnboardingArtwork({
    super.key,
    required this.slides,
    required this.page,
    required this.reduceMotion,
    this.fadeAxis = Axis.vertical,
  });

  final List<_OnboardingContent> slides;
  final double page;
  final bool reduceMotion;

  /// Vertical: fades into the words below. Horizontal: into the words beside.
  final Axis fadeAxis;

  @override
  Widget build(BuildContext context) {
    final from = page.floor().clamp(0, slides.length - 1);
    final to = page.ceil().clamp(0, slides.length - 1);
    final t = page - from;
    Widget picture(int index, double opacity, double scale) => Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale,
        child: Image.asset(
          slides[index].asset,
          fit: BoxFit.cover,
          alignment: fadeAxis == Axis.vertical
              ? Alignment.topCenter
              : Alignment.center,
          excludeFromSemantics: true,
          gaplessPlayback: true,
        ),
      ),
    );
    return ExcludeSemantics(
      child: ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) => LinearGradient(
          begin: fadeAxis == Axis.vertical
              ? Alignment.topCenter
              : Alignment.centerLeft,
          end: fadeAxis == Axis.vertical
              ? Alignment.bottomCenter
              : Alignment.centerRight,
          colors: const [Colors.white, Colors.white, Colors.transparent],
          stops: fadeAxis == Axis.vertical
              ? const [0, 0.72, 1]
              : const [0, 0.7, 1],
        ).createShader(rect),
        child: ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (from == to || reduceMotion)
                picture(page.round().clamp(0, slides.length - 1), 1, 1)
              else ...[
                picture(from, 1, 1),
                picture(to, _ease(t), 1.04 - 0.04 * _ease(t)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Headline and line under the picture. The old words float up and fade
/// out; the new ones rise in just after.
class _OnboardingWords extends StatelessWidget {
  const _OnboardingWords({required this.slides, required this.page});

  final List<_OnboardingContent> slides;
  final double page;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final from = page.floor().clamp(0, slides.length - 1);
    final to = page.ceil().clamp(0, slides.length - 1);
    final t = page - from;

    final headlineStyle = theme.textTheme.headlineLarge?.copyWith(
      fontWeight: AppFontWeight.bold,
      color: colorScheme.onSurface,
    );
    final descriptionStyle = theme.textTheme.bodyLarge?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );

    Widget words(int index, double opacity, double dy) => Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.translate(
        offset: Offset(0, dy),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              slides[index].headline,
              textAlign: TextAlign.center,
              style: headlineStyle,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              slides[index].description,
              textAlign: TextAlign.center,
              maxLines: 3,
              style: descriptionStyle,
            ),
          ],
        ),
      ),
    );

    // Layout only: every slide's words, invisible, so the block keeps the
    // tallest slide's height and nothing below it moves between pages.
    // Plain RichText keeps these out of the accessibility tree and text finders.
    final scaler = MediaQuery.textScalerOf(context);
    Widget ghost(int index) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        RichText(
          textAlign: TextAlign.center,
          textScaler: scaler,
          text: TextSpan(text: slides[index].headline, style: headlineStyle),
        ),
        const SizedBox(height: AppSpacing.sm),
        RichText(
          textAlign: TextAlign.center,
          textScaler: scaler,
          maxLines: 3,
          text: TextSpan(
            text: slides[index].description,
            style: descriptionStyle,
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          ExcludeSemantics(
            child: Opacity(
              opacity: 0,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [for (var i = 0; i < slides.length; i++) ghost(i)],
              ),
            ),
          ),
          if (from == to)
            words(from, 1, 0)
          else ...[
            words(from, 1 - _ease(t / 0.45), -10 * _ease(t / 0.45)),
            words(
              to,
              _ease((t - 0.25) / 0.75),
              12 * (1 - _ease((t - 0.25) / 0.75)),
            ),
          ],
        ],
      ),
    );
  }
}

class _OnboardingSkip extends StatelessWidget {
  const _OnboardingSkip({required this.isVisible, required this.onPressed});

  final bool isVisible;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      height: AppSpacing.xxxl,
      child: Padding(
        padding: const EdgeInsets.only(right: AppSpacing.lg),
        child: Align(
          alignment: Alignment.centerRight,
          child: AnimatedOpacity(
            opacity: isVisible ? 1 : 0,
            duration: AppMotion.duration(context, AppMotionDuration.standard),
            curve: AppMotionCurve.standard,
            child: IgnorePointer(
              ignoring: !isVisible,
              child: ExcludeSemantics(
                excluding: !isVisible,
                // A soft glass pill (Franz, Dec 22): clearly there, but a step
                // below the main button. The fill is dense enough that the
                // grey label keeps AA contrast over any part of the picture.
                child: ClipPath(
                  clipper: const ShapeBorderClipper(shape: StadiumBorder()),
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: PressScale(
                      child: TextButton(
                        onPressed: onPressed,
                        style: TextButton.styleFrom(
                          foregroundColor: colorScheme.onSurfaceVariant,
                          backgroundColor: colorScheme.surface.withValues(
                            alpha: 0.85,
                          ),
                          minimumSize: const Size(48, 36),
                          tapTargetSize: MaterialTapTargetSize.padded,
                          shape: StadiumBorder(
                            side: BorderSide(
                              color: colorScheme.outlineVariant.withValues(
                                alpha: 0.5,
                              ),
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          textStyle: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(fontWeight: AppFontWeight.medium),
                        ),
                        child: const Text('Skip'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OnboardingActions extends StatelessWidget {
  const _OnboardingActions({
    required this.page,
    required this.currentPage,
    required this.onNext,
    required this.onGetStarted,
    required this.onContinueAsGuest,
    required this.onLogin,
    required this.startingGuest,
    this.signupsPaused = false,
  });

  final bool signupsPaused;
  final bool startingGuest;

  /// Pager position as a fraction, for the dots.
  final double page;
  final int currentPage;
  final VoidCallback onNext;
  final VoidCallback onGetStarted;
  final VoidCallback onContinueAsGuest;
  final VoidCallback onLogin;

  bool get _isFinalPage => currentPage == 2;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final fade = AppMotion.duration(context, AppMotionDuration.standard);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PageIndicator(page: page, currentPage: currentPage),
          const SizedBox(height: AppSpacing.lg),
          // Final actions keep their space on every slide and fade in on
          // Resolve, so the main button never moves. The main
          // action sits last (Franz, Dec 21), so they sit above it.
          AnimatedOpacity(
            opacity: _isFinalPage ? 1 : 0,
            duration: fade,
            curve: AppMotionCurve.standard,
            child: IgnorePointer(
              ignoring: !_isFinalPage,
              child: ExcludeSemantics(
                excluding: !_isFinalPage,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: PressScale(
                        child: TextButton(
                          onPressed:
                              _isFinalPage && !signupsPaused && !startingGuest
                              ? onContinueAsGuest
                              : null,
                          style: TextButton.styleFrom(
                            foregroundColor: colorScheme.onSurface,
                            // Still readable while it says what is happening.
                            disabledForegroundColor: startingGuest
                                ? colorScheme.onSurface
                                : null,
                            textStyle: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: AppFontWeight.semiBold,
                            ),
                          ),
                          child: Semantics(
                            liveRegion: startingGuest,
                            child: Text(
                              startingGuest
                                  ? 'Starting guest session…'
                                  : 'Continue as Guest',
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    SizedBox(
                      width: double.infinity,
                      child: PressScale(
                        child: TextButton(
                          onPressed: _isFinalPage ? onLogin : null,
                          style: TextButton.styleFrom(
                            foregroundColor: colorScheme.onSurfaceVariant,
                            textStyle: theme.textTheme.bodySmall,
                          ),
                          child: Text.rich(
                            TextSpan(
                              text: 'Already have an account? ',
                              children: [
                                TextSpan(
                                  text: 'Log in',
                                  style: TextStyle(
                                    color: theme.brightness == Brightness.dark
                                        ? colorScheme.primary
                                        : AppColors.primaryText,
                                    fontWeight: AppFontWeight.semiBold,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                ),
              ),
            ),
          ),
          if (signupsPaused) ...[
            AnimatedOpacity(
              opacity: _isFinalPage ? 1 : 0,
              duration: fade,
              child: Text(
                'New sign-ups are paused for now. You can still log in.',
                key: const ValueKey('signups-paused-note'),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: FilledButton(
                onPressed: _isFinalPage
                    ? (signupsPaused ? null : onGetStarted)
                    : onNext,
                // Fade-through: "Next" fades fully out before "Get Started"
                // fades in, so the two labels never overlap or flash.
                child: AnimatedSwitcher(
                  duration: fade,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: CurvedAnimation(
                      parent: animation,
                      curve: const Interval(0.5, 1, curve: Curves.easeOut),
                    ),
                    child: child,
                  ),
                  child: Text(
                    _isFinalPage ? 'Get Started' : 'Next',
                    key: ValueKey(_isFinalPage),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The active pill follows the finger: it slides and stretches between dots
/// as the pager moves, rather than jumping when a page settles.
class _PageIndicator extends StatelessWidget {
  const _PageIndicator({required this.page, required this.currentPage});

  final double page;
  final int currentPage;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Semantics(
      label: 'Page ${currentPage + 1} of 3',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(3, (index) {
          final nearness = (1 - (page - index).abs()).clamp(0.0, 1.0);
          return Container(
            width: AppSpacing.sm + (AppSpacing.lg - AppSpacing.sm) * nearness,
            height: AppSpacing.sm,
            margin: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
            decoration: BoxDecoration(
              color: Color.lerp(
                colorScheme.outlineVariant,
                colorScheme.primary,
                nearness,
              ),
              borderRadius: AppRadius.allSm,
            ),
          );
        }),
      ),
    );
  }
}

class _OnboardingContent {
  const _OnboardingContent({
    required this.headline,
    required this.description,
    required this.asset,
    required this.semanticsLabel,
  });

  final String headline;
  final String description;
  final String asset;
  final String semanticsLabel;
}
