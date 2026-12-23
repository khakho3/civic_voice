import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:civic_voice/core/theme/app_theme.dart';

import '../../../widgets/motion_feedback.dart';
import 'growing_underline_border.dart';

/// Restrained brand atmosphere shared by the input-heavy authentication flow.
class AuthBackdrop extends StatelessWidget {
  const AuthBackdrop({
    super.key,
    required this.child,
    this.emphasizeRecoveryGlass = false,
    this.onboarding = false,
  });

  final Widget child;
  final bool emphasizeRecoveryGlass;
  final bool onboarding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            key: emphasizeRecoveryGlass
                ? const ValueKey('recovery-auth-back-ambient')
                : null,
            top: onboarding ? -AppSpacing.xxxxl * 2 : -AppSpacing.xxxxl,
            right: -AppSpacing.xxxxl,
            child: _AmbientOrb(
              size: AppSpacing.xxxxl * 4,
              color: colors.primary.withValues(alpha: onboarding ? .08 : .12),
            ),
          ),
          Positioned(
            key: emphasizeRecoveryGlass
                ? const ValueKey('recovery-auth-form-ambient')
                : null,
            bottom: onboarding ? -AppSpacing.xxxxl * 2 : -AppSpacing.xxxxl,
            left: -AppSpacing.xxxxl,
            child: _AmbientOrb(
              size: AppSpacing.xxxxl * 4,
              color: colors.primary.withValues(alpha: onboarding ? .08 : .06),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

/// Shared canvas hierarchy: navigation and identity remain outside the form.
class AuthScreenLayout extends StatelessWidget {
  const AuthScreenLayout({
    super.key,
    required this.onBack,
    required this.title,
    required this.supportingText,
    required this.form,
    this.footer,
    this.showIllustrationHero = false,
    this.useRecoveryGlass = false,
    this.groupHeadingWithForm = false,
  });

  final VoidCallback? onBack;
  final String title;
  final String supportingText;
  final Widget form;
  final bool showIllustrationHero;
  final bool useRecoveryGlass;
  final bool groupHeadingWithForm;

  /// Omitted (rather than a `SizedBox.shrink()` placeholder) on screens
  /// with no "go to a different auth screen" link to offer — e.g.
  /// Change Password, reached from an already-authenticated profile
  /// rather than the public onboarding flow.
  final Widget? footer;

  /// Width at which every auth screen shows the city photo on the left and
  /// the form in a fixed column on the right, as on web desktop (64em).
  static const double wideSplitWidth = 1024;

  /// Width of the form column beside the photo on wide screens.
  static const double wideFormColumnWidth = 480;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < wideSplitWidth) return _phone();
          // Login and Create Account keep the full-screen flag photo on wide
          // screens too, with the form floating over it (as on web), so the
          // photo is never pushed into a side column.
          if (showIllustrationHero) {
            return _WideHeroAuthLayout(
              onBack: onBack,
              title: title,
              supportingText: supportingText,
              form: form,
              footer: footer,
            );
          }
          return Row(
            key: const ValueKey('auth-wide-split'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Expanded(child: AuthIllustrationHero()),
              SizedBox(
                width: wideFormColumnWidth,
                child: AuthBackdrop(
                  emphasizeRecoveryGlass: useRecoveryGlass,
                  child: groupHeadingWithForm
                      ? _GroupedAuthLayout(
                          onBack: onBack,
                          title: title,
                          supportingText: supportingText,
                          form: form,
                          footer: footer,
                          useRecoveryGlass: useRecoveryGlass,
                        )
                      : _StandardAuthLayout(
                          onBack: onBack,
                          title: title,
                          supportingText: supportingText,
                          form: form,
                          footer: footer,
                          useRecoveryGlass: useRecoveryGlass,
                        ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _phone() {
    return showIllustrationHero
        ? _IllustrationAuthLayout(
            onBack: onBack,
            title: title,
            supportingText: supportingText,
            form: form,
            footer: footer,
          )
        : AuthBackdrop(
            emphasizeRecoveryGlass: useRecoveryGlass,
            child: groupHeadingWithForm
                ? _GroupedAuthLayout(
                    onBack: onBack,
                    title: title,
                    supportingText: supportingText,
                    form: form,
                    footer: footer,
                    useRecoveryGlass: useRecoveryGlass,
                  )
                : _StandardAuthLayout(
                    onBack: onBack,
                    title: title,
                    supportingText: supportingText,
                    form: form,
                    footer: footer,
                    useRecoveryGlass: useRecoveryGlass,
                  ),
          );
  }
}

/// Wide Login and Create Account: the full-screen photo with the form in a
/// floating card on the right, so the card only covers part of the photo.
class _WideHeroAuthLayout extends StatelessWidget {
  const _WideHeroAuthLayout({
    required this.onBack,
    required this.title,
    required this.supportingText,
    required this.form,
    required this.footer,
  });

  final VoidCallback? onBack;
  final String title;
  final String supportingText;
  final Widget form;
  final Widget? footer;

  /// Width of the floating form card.
  static const double cardWidth = 440;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        key: const ValueKey('auth-wide-hero'),
        fit: StackFit.expand,
        children: [
          const AuthIllustrationHero(dimmed: true),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xl),
              child: Stack(
                children: [
                  if (onBack != null)
                    Align(
                      alignment: Alignment.topLeft,
                      child: AuthBackButton(
                        onPressed: onBack!,
                        variant: AuthBackVariant.hero,
                      ),
                    ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: SizedBox(
                      key: const ValueKey('auth-wide-hero-card'),
                      width: cardWidth,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppSpacing.xl),
                          boxShadow: AppShadow.level2,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(AppSpacing.xl),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(
                              sigmaX: AppGlassBlur.large,
                              sigmaY: AppGlassBlur.large,
                            ),
                            child: ColoredBox(
                              color: semantic.glassCardSurface,
                              child: SingleChildScrollView(
                                padding: const EdgeInsets.all(AppSpacing.xl),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    AuthBrandHeader(
                                      title: title,
                                      supportingText: supportingText,
                                      showLogo: false,
                                    ),
                                    const SizedBox(height: AppSpacing.lg),
                                    form,
                                    if (footer != null) ...[
                                      const SizedBox(height: AppSpacing.lg),
                                      footer!,
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StandardAuthLayout extends StatelessWidget {
  const _StandardAuthLayout({
    required this.onBack,
    required this.title,
    required this.supportingText,
    required this.form,
    required this.footer,
    required this.useRecoveryGlass,
  });

  final VoidCallback? onBack;
  final String title;
  final String supportingText;
  final Widget form;
  final Widget? footer;
  final bool useRecoveryGlass;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: constraints.maxHeight - (AppSpacing.lg * 2),
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppBreakpoints.standardMobile,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // No Back control at all when the screen has none
                      // (the forced first-login step), never a disabled one.
                      if (onBack != null) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: AuthBackButton(onPressed: onBack!),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                      ],
                      AuthBrandHeader(
                        title: title,
                        supportingText: supportingText,
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      if (useRecoveryGlass)
                        RecoveryAuthFormSurface(child: form)
                      else
                        AuthFormSurface(child: form),
                      const Spacer(),
                      if (footer != null) ...[
                        const SizedBox(height: AppSpacing.lg),
                        footer!,
                      ],
                    ],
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

/// Web's grouped task card: only the brand and Back control sit outside it.
class _GroupedAuthLayout extends StatelessWidget {
  const _GroupedAuthLayout({
    required this.onBack,
    required this.title,
    required this.supportingText,
    required this.form,
    required this.footer,
    required this.useRecoveryGlass,
  });
  final VoidCallback? onBack;
  final String title, supportingText;
  final Widget form;
  final Widget? footer;
  final bool useRecoveryGlass;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final task = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: AppFontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          supportingText,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: AppSpacing.lg),
        form,
        if (footer != null) ...[const SizedBox(height: AppSpacing.lg), footer!],
      ],
    );
    return SafeArea(
      child: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.xxxxl + AppSpacing.md,
                  AppSpacing.md,
                  AppSpacing.lg + MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: math.max(
                      0,
                      constraints.maxHeight -
                          AppSpacing.xxxxl -
                          AppSpacing.md -
                          AppSpacing.lg -
                          MediaQuery.viewInsetsOf(context).bottom,
                    ),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 384),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const AuthBrandMark(),
                          const SizedBox(height: AppSpacing.lg),
                          useRecoveryGlass
                              ? RecoveryAuthFormSurface(child: task)
                              : AuthFormSurface(
                                  padding: const EdgeInsets.all(AppSpacing.xl),
                                  child: task,
                                ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (onBack != null)
            Positioned(
              top: AppSpacing.md,
              left: AppSpacing.md,
              child: AuthBackButton(onPressed: onBack!),
            ),
        ],
      ),
    );
  }
}

class _IllustrationAuthLayout extends StatelessWidget {
  const _IllustrationAuthLayout({
    required this.onBack,
    required this.title,
    required this.supportingText,
    required this.form,
    required this.footer,
  });

  final VoidCallback? onBack;
  final String title;
  final String supportingText;
  final Widget form;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    final mediaQuery = MediaQuery.of(context);
    final backCallback = onBack;
    final restingSheetTop = mediaQuery.size.height * 3 / 8;
    final minimumSheetTop =
        mediaQuery.padding.top +
        AppDimensions.controlHeightStandard +
        AppSpacing.xxl;
    final sheetTop = math.min(
      restingSheetTop,
      math.max(minimumSheetTop, restingSheetTop - mediaQuery.viewInsets.bottom),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const AuthIllustrationHero(dimmed: true),
          Positioned.fill(
            child: Padding(
              key: const ValueKey('auth-hero-sheet'),
              padding: EdgeInsets.only(top: sheetTop),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppSpacing.xl),
                    topRight: Radius.circular(AppSpacing.xl),
                  ),
                  boxShadow: [
                    for (final shadow in AppShadow.level2)
                      shadow.copyWith(offset: -shadow.offset),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(AppSpacing.xl),
                    topRight: Radius.circular(AppSpacing.xl),
                  ),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(
                      sigmaX: AppGlassBlur.large,
                      sigmaY: AppGlassBlur.large,
                    ),
                    child: ColoredBox(
                      color: semantic.glassCardSurface,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          LayoutBuilder(
                            builder: (context, sheetConstraints) {
                              final bottomInset =
                                  MediaQuery.paddingOf(context).bottom +
                                  MediaQuery.viewInsetsOf(context).bottom;
                              final availableContentHeight =
                                  sheetConstraints.maxHeight -
                                  AppSpacing.xl -
                                  AppSpacing.lg -
                                  bottomInset;

                              return SingleChildScrollView(
                                padding: EdgeInsets.fromLTRB(
                                  AppSpacing.lg,
                                  AppSpacing.xl,
                                  AppSpacing.lg,
                                  AppSpacing.lg + bottomInset,
                                ),
                                child: Center(
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: AppBreakpoints.standardMobile,
                                    ),
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(
                                        minHeight: availableContentHeight < 0
                                            ? 0
                                            : availableContentHeight,
                                      ),
                                      child: IntrinsicHeight(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            AuthBrandHeader(
                                              title: title,
                                              supportingText: supportingText,
                                              showLogo: false,
                                            ),
                                            const SizedBox(
                                              height: AppSpacing.lg,
                                            ),
                                            form,
                                            if (footer != null) ...[
                                              const Spacer(),
                                              const SizedBox(
                                                height: AppSpacing.lg,
                                              ),
                                              footer!,
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                          Align(
                            alignment: Alignment.topCenter,
                            child: Divider(
                              height: AppDimensions.borderWidthThin,
                              thickness: AppDimensions.borderWidthThin,
                              color: semantic.glassBorder,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (backCallback != null)
            SafeArea(
              bottom: false,
              child: Align(
                alignment: Alignment.topLeft,
                child: Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: AuthBackButton(
                    onPressed: backCallback,
                    variant: AuthBackVariant.hero,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Full-screen CivicVoice illustration shown only on Login and Registration.
class AuthIllustrationHero extends StatelessWidget {
  const AuthIllustrationHero({super.key, this.dimmed = false});

  /// Full-screen photo behind the Login/Create Account sheet: a 24% charcoal
  /// scrim over it, light and dark, the same as web's `.auth-layout--hero`.
  /// The side photo on wide recovery screens stays undimmed, as on web.
  final bool dimmed;

  /// Opacity of the scrim when [dimmed] (web: 24% of --scrim-strong).
  static const double dimOpacity = 0.24;

  /// Left-biased landmark focal point for portrait crops. A centered square
  /// crop cuts into the start of the Black Star Square sign on tall phones;
  /// this keeps the landmark lettering and Ghana header deliberately framed.
  static const Alignment focalAlignment = Alignment(-0.45, -1);

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      AppAssets.authHero,
      fit: BoxFit.cover,
      alignment: focalAlignment,
      excludeFromSemantics: true,
    );
    return Semantics(
      image: true,
      label: 'CivicVoice community reporting illustration',
      child: dimmed
          ? Stack(
              fit: StackFit.expand,
              children: [
                image,
                ColoredBox(
                  key: const ValueKey('auth-hero-dim'),
                  color: AppColors.scrimStrong.withValues(alpha: dimOpacity),
                ),
              ],
            )
          : image,
    );
  }
}

class _AmbientOrb extends StatelessWidget {
  const _AmbientOrb({required this.size, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: AppGlassBlur.large,
        sigmaY: AppGlassBlur.large,
      ),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    ),
  );
}

/// Text links on the sign-in screens (Forgot Password?, Register, Login,
/// Back to Login, Resend Code): the primary text colour, semibold, the
/// same as web's sign-in links. Disabled links keep the theme's muted look.
ButtonStyle authLinkStyle(BuildContext context, {EdgeInsetsGeometry? padding}) {
  final theme = Theme.of(context);
  return TextButton.styleFrom(
    foregroundColor: AppSemanticColors.of(context).actionText,
    textStyle: theme.textTheme.labelLarge?.copyWith(
      fontWeight: AppFontWeight.semiBold,
    ),
    padding: padding,
  );
}

/// CivicVoice logo (40px, AppSpacing.xxl) beside the name: the brand row
/// above every sign-in screen, the same size and layout as web's AuthBrand.
class AuthBrandMark extends StatelessWidget {
  const AuthBrandMark({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: 'CivicVoice',
      image: true,
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              AppAssets.logoApp,
              width: AppSpacing.xxl,
              height: AppSpacing.xxl,
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(
              'CivicVoice',
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: AppFontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact CivicVoice identity used before each authentication headline.
class AuthBrandHeader extends StatelessWidget {
  const AuthBrandHeader({
    super.key,
    required this.title,
    required this.supportingText,
    this.showLogo = true,
  });

  final String title;
  final String supportingText;
  final bool showLogo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Column(
      children: [
        if (showLogo) ...[
          // Same logo + name row as web's AuthBrand (40px mark), so the
          // sign-in screens read the same on both clients.
          const AuthBrandMark(),
          const SizedBox(height: AppSpacing.md),
        ],
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: AppFontWeight.bold,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          supportingText,
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// Opaque, legible form surface with Civic Glass border and elevation tokens.
class AuthFormSurface extends StatelessWidget {
  const AuthFormSurface({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.md),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = theme.extension<AppSemanticColors>()!;

    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border.all(
          color: semantic.glassBorder.withValues(
            alpha: semantic.glassBorder.a * 0.7,
          ),
        ),
        borderRadius: AppRadius.allXl,
        boxShadow: AppShadow.level1,
      ),
      child: child,
    );
  }
}

/// Dense frosted form surface reserved for the compact recovery flow.
///
/// Forgot Password and OTP Verification carry one short, focused task each,
/// so this treatment can retain full readability while visually relating
/// them to the illustration-auth glass without adding that larger hero.
class RecoveryAuthFormSurface extends StatelessWidget {
  const RecoveryAuthFormSurface({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: AppRadius.allXl,
        boxShadow: AppShadow.level1,
      ),
      child: ClipRRect(
        borderRadius: AppRadius.allXl,
        child: BackdropFilter(
          filter: ImageFilter.blur(
            sigmaX: AppGlassBlur.medium,
            sigmaY: AppGlassBlur.medium,
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: semantic.glassCardSurface,
              border: Border.all(
                color: semantic.glassBorder,
                width: AppDimensions.borderWidthThin,
              ),
              borderRadius: AppRadius.allXl,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Which surface the shared auth Back sits on.
enum AuthBackVariant {
  /// Over the full-screen illustration (Login/Register): the denser card
  /// glass with a strong blur, as visually accepted for the hero layout.
  hero,

  /// Over the auth backdrop (recovery, OTP, password screens): theme glass
  /// with theme ink.
  glass,
}

/// The one Back control every authentication screen shares (U01): a 48px
/// circular glass button with a 24px glyph. Screens with no Back (the
/// forced first-login password step) render nothing rather than a disabled
/// control. Ordinary detail/Profile screens use plain Back, not this.
class AuthBackButton extends StatelessWidget {
  const AuthBackButton({
    super.key,
    required this.onPressed,
    this.variant = AuthBackVariant.glass,
  });

  final VoidCallback onPressed;
  final AuthBackVariant variant;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hero = variant == AuthBackVariant.hero;
    final button = IconButton(
      onPressed: onPressed,
      tooltip: 'Go back',
      constraints: BoxConstraints.tight(AppDimensions.touchTarget),
      style: IconButton.styleFrom(
        foregroundColor: hero ? AppColors.onPhoto : theme.colorScheme.onSurface,
        shape: const CircleBorder(),
      ),
      icon: const Icon(AppIcons.back, size: AppIconSize.standard),
    );
    // On the white auth screens the back control matches the rest of the
    // app: a plain arrow. Over the flag photo it sits on a round, glassy
    // dark backing with a white arrow, the same as web's (Franz, Dec 22).
    if (!hero) return button;
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: AppGlassBlur.large,
          sigmaY: AppGlassBlur.large,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.scrimStrong.withValues(alpha: 0.28),
            shape: BoxShape.circle,
            border: Border.all(
              color: AppColors.onPhoto.withValues(alpha: 0.32),
              width: AppDimensions.borderWidthThin,
            ),
          ),
          child: button,
        ),
      ),
    );
  }
}

/// Field label for authentication forms (U01): 12px medium on the
/// Login/Register illustration sheet, 14px medium on the other auth
/// screens, matching the web field labels.
class AuthFieldLabel extends StatelessWidget {
  const AuthFieldLabel(this.text, {super.key, this.compact = false});

  final String text;

  /// The 12px Login/Register size.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Text(
      text,
      style: (compact ? textTheme.labelMedium : textTheme.bodySmall)?.copyWith(
        fontWeight: AppFontWeight.medium,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
      ),
    );
  }
}

InputDecoration authInputDecoration(
  BuildContext context, {
  required String hintText,
  required IconData prefixIcon,
  String? errorText,
  Widget? suffixIcon,
}) {
  final colors = Theme.of(context).colorScheme;
  final semantic = AppSemanticColors.of(context);

  // A flatter treatment: no filled container at all — just the prefix
  // icon and text sitting directly on the page — with
  // GrowingUnderlineBorder's radius zeroed out so its stroke is a plain
  // straight line instead of following a (now-nonexistent) rounded
  // container edge. Rest state's own accent stroke stays invisible
  // (growth: 0); a faint constant baseline (see baselineColor's own doc
  // comment) is what actually gives the field a visible edge at rest now
  // that there's no container doing that job. Focusing animates the
  // accent growing in left-to-right over that baseline (growth: 0 -> 1)
  // via InputBorder.lerp, same mechanism as before. An error shows the
  // underline immediately at full width since that's persistent, not a
  // momentary focus cue.
  final baselineColor = colors.outlineVariant.withValues(alpha: 0.5);
  final atRest = GrowingUnderlineBorder(
    borderSide: BorderSide(color: colors.outlineVariant),
    growth: 0,
    radius: Radius.zero,
    baselineColor: baselineColor,
  );
  final focused = GrowingUnderlineBorder(
    // Focus ink, not the gold fill (1.41:1 on the light sheet).
    borderSide: BorderSide(
      color: semantic.focus,
      width: AppDimensions.borderWidthFocused,
    ),
    growth: 1,
    radius: Radius.zero,
    baselineColor: baselineColor,
  );
  final error = GrowingUnderlineBorder(
    borderSide: BorderSide(color: colors.error),
    growth: 1,
    radius: Radius.zero,
    baselineColor: baselineColor,
  );
  final focusedError = GrowingUnderlineBorder(
    borderSide: BorderSide(color: colors.error, width: 2),
    growth: 1,
    radius: Radius.zero,
    baselineColor: baselineColor,
  );

  return InputDecoration(
    hintText: hintText,
    prefixIcon: Icon(prefixIcon, color: colors.onSurfaceVariant),
    suffixIcon: suffixIcon,
    errorText: errorText,
    filled: false,
    border: atRest,
    enabledBorder: atRest,
    disabledBorder: atRest,
    focusedBorder: focused,
    errorBorder: error,
    focusedErrorBorder: focusedError,
  );
}

/// Accessible semantic alert used by all authentication view states.
class AuthStatusAlert extends StatelessWidget {
  const AuthStatusAlert({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    required this.statusColor,
  });

  final String title;
  final String message;
  final IconData icon;
  final Color statusColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Semantics(
      liveRegion: true,
      label: '$title. $message',
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: statusColor.withValues(alpha: 0.12),
          border: Border.all(color: statusColor.withValues(alpha: 0.35)),
          borderRadius: AppRadius.allLg,
          boxShadow: AppShadow.level1,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (icon == AppIcons.success)
              const SuccessCheck()
            else
              Icon(icon, color: statusColor, size: AppIconSize.standard),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: statusColor,
                      fontWeight: AppFontWeight.semiBold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(message, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
