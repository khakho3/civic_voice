import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// What a message bar is reporting. Each tone has one icon, the same Lucide
/// glyph the web `Toast` uses for the same tone.
enum AppMessageTone {
  /// The action worked.
  success(AppIcons.success),

  /// The action failed, or its result could not be confirmed.
  error(AppIcons.error),

  /// Something needs attention first: a missing field, or a partial result.
  warning(AppIcons.warning),

  /// Neutral news.
  info(AppIcons.info);

  const AppMessageTone(this.icon);

  final IconData icon;

  /// Problems stay up longer, so there is time to read what to do next.
  /// Web's `Toast` uses the same times.
  Duration get duration => switch (this) {
    success || info => const Duration(seconds: 4),
    error || warning => const Duration(seconds: 8),
  };
}

/// Shows the app's one message bar: tone icon, then [message], floating
/// above the bottom nav, sidebar and keyboard. It replaces any message
/// already up. Every short "it worked" or "it failed" message goes through
/// here; never build a [SnackBar] in a screen.
///
/// A message with an [action] stays until it is used, replaced or swiped
/// away. Does nothing when there is no [ScaffoldMessenger] above [context].
/// Returns the bar, to close it early once it no longer holds.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? showAppMessage(
  BuildContext context,
  String message, {
  required AppMessageTone tone,
  SnackBarAction? action,
}) {
  final messenger = ScaffoldMessenger.maybeOf(context)?..clearSnackBars();
  return messenger?.showSnackBar(
    _AppMessageBar(message: message, tone: tone, action: action),
  );
}

/// A [SnackBar] whose margin is worked out where it is displayed, not where
/// it was requested. One bar can outlive a navigation, for example from a
/// form without a bottom nav to a list that has one.
class _AppMessageBar extends SnackBar {
  _AppMessageBar({
    required this.message,
    required this.tone,
    super.key,
    super.action,
    super.animation,
  }) : super(
         content: _MessageContent(message: message, tone: tone),
         duration: tone.duration,
         behavior: SnackBarBehavior.floating,
       );

  final String message;
  final AppMessageTone tone;

  @override
  SnackBar withAnimation(Animation<double> newAnimation, {Key? fallbackKey}) =>
      _AppMessageBar(
        key: key ?? fallbackKey,
        message: message,
        tone: tone,
        action: action,
        animation: newAnimation,
      );

  @override
  State<SnackBar> createState() => _AppMessageBarState();
}

class _AppMessageBarState extends State<SnackBar> {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<EdgeInsets>(
    valueListenable: _chromeOf(Scaffold.of(context)),
    builder: (context, chrome, _) => SnackBar(
      content: widget.content,
      action: widget.action,
      duration: widget.duration,
      persist: widget.persist,
      animation: widget.animation,
      behavior: SnackBarBehavior.floating,
      padding: widget.action == null
          ? const EdgeInsets.all(AppSpacing.md)
          : const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.xs,
              AppSpacing.sm,
              AppSpacing.xs,
            ),
      margin: _margin(context, chrome),
    ),
  );

  EdgeInsets _margin(BuildContext context, EdgeInsets chrome) {
    final media = MediaQuery.of(context);
    // Scaffolds that resize already sit above the keyboard. The role shells
    // don't, so the bar has to clear it here.
    final keyboard =
        Scaffold.of(context).widget.resizeToAvoidBottomInset == false
        ? media.viewInsets.bottom
        : 0.0;
    final covered = keyboard > chrome.bottom ? keyboard : chrome.bottom;
    // The Scaffold already lifts a floating bar over the home indicator.
    final bottom = (covered - media.viewPadding.bottom).clamp(
      0.0,
      double.infinity,
    );
    final left =
        chrome.left + (chrome.left > 0 ? AppSpacing.xl : AppSpacing.md);
    final spare =
        media.size.width -
        media.padding.horizontal -
        left -
        AppSpacing.md -
        AppDimensions.maxContentWidth;
    final side = spare > 0 ? spare / 2 : 0.0;
    return EdgeInsets.fromLTRB(
      left + side,
      AppSpacing.sm,
      AppSpacing.md + side,
      bottom + AppSpacing.lg,
    );
  }
}

class _MessageContent extends StatelessWidget {
  const _MessageContent({required this.message, required this.tone});

  final String message;
  final AppMessageTone tone;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      // The words carry the meaning for screen readers, as on web.
      ExcludeSemantics(
        child: Icon(
          tone.icon,
          size: AppIconSize.standard,
          color: DefaultTextStyle.of(context).style.color,
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Expanded(child: Text(message)),
    ],
  );
}

/// Space the floating nav covers in one scaffold. The role shells draw their
/// nav inside the scaffold's body, so the scaffold itself can't report it.
class _Chrome extends ValueNotifier<EdgeInsets> {
  _Chrome() : super(EdgeInsets.zero);

  /// Who last reported each edge. During a nav swap the old one's exit must
  /// not wipe the new one's size.
  final owners = <bool, Object>{};

  void report(Object owner, {required bool sidebar, required double extent}) {
    if (owners[sidebar] != owner) return;
    value = sidebar
        ? value.copyWith(left: extent)
        : value.copyWith(bottom: extent);
  }
}

final _chromes = Expando<_Chrome>();

_Chrome _chromeOf(ScaffoldState scaffold) => _chromes[scaffold] ??= _Chrome();

/// Wraps a floating bottom nav or a sidebar so [showAppMessage] keeps clear
/// of it. Follows the nav's real size, and lets go when the nav is hidden.
class AppMessageClearance extends StatefulWidget {
  const AppMessageClearance.bottomNav({super.key, required this.child})
    : _sidebar = false;
  const AppMessageClearance.sidebar({super.key, required this.child})
    : _sidebar = true;

  final bool _sidebar;
  final Widget child;

  @override
  State<AppMessageClearance> createState() => _AppMessageClearanceState();
}

class _AppMessageClearanceState extends State<AppMessageClearance> {
  _Chrome? _chrome;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs again when the text size, screen size or system bars change. Not
    // with the keyboard, which reports a new height on every frame.
    MediaQuery.textScalerOf(context);
    MediaQuery.sizeOf(context);
    MediaQuery.viewPaddingOf(context);
    final scaffold = Scaffold.maybeOf(context);
    if (scaffold == null) return;
    final chrome = _chrome = _chromeOf(scaffold);
    final sidebar = widget._sidebar;
    chrome.owners[sidebar] = this;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final size = mounted ? context.size : null;
      if (size == null) return;
      chrome.report(
        this,
        sidebar: sidebar,
        extent: sidebar ? size.width : size.height,
      );
    });
  }

  @override
  void dispose() {
    final chrome = _chrome;
    final sidebar = widget._sidebar;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => chrome?.report(this, sidebar: sidebar, extent: 0),
    );
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
