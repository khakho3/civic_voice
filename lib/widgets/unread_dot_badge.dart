import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Overlays a small, plain dot on the top-right corner of [child] when
/// [show] is true — "there's new stuff," never a count. Used on every
/// module's notification bell, plus Municipal's Inbox tab icon and
/// Maintenance's Tasks tab icon, all driven by the same
/// `NotificationDirectory.hasUnread` signal filtered per surface.
///
/// The dot pops in only when unread state appears while the badge is on
/// screen. A badge that mounts with the dot already showing (every tab
/// switch builds a new bar) shows it at once, so the bar doesn't re-animate.
class UnreadDotBadge extends StatefulWidget {
  const UnreadDotBadge({
    super.key,
    required this.show,
    required this.child,
    this.inset = 0,
  });

  /// For the bell of a page header, whose tap area is larger than its icon.
  const UnreadDotBadge.button({
    super.key,
    required this.show,
    required this.child,
  }) : inset = (AppDimensions.controlHeightStandard - AppIconSize.md) / 2;

  final bool show;
  final Widget child;

  /// How far in from the corner of [child] the dot sits.
  final double inset;

  @override
  State<UnreadDotBadge> createState() => _UnreadDotBadgeState();
}

class _UnreadDotBadgeState extends State<UnreadDotBadge> {
  late bool _popIn = !widget.show;

  @override
  void didUpdateWidget(UnreadDotBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.show && widget.show) _popIn = true;
  }

  @override
  Widget build(BuildContext context) {
    final child = widget.child;
    if (!widget.show) return child;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        Positioned(
          top: widget.inset,
          right: widget.inset,
          // Error red, not brand gold: gold is 1.47:1 against a light
          // header, and web's shared unread badge uses the error hue too.
          // The dot pops in once when unread state appears; reduced motion
          // shows it immediately.
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: _popIn ? 0.6 : 1, end: 1),
            duration: AppMotion.duration(context, AppMotionDuration.standard),
            curve: AppMotionCurve.emphasized,
            builder: (context, scale, dot) => Opacity(
              opacity: ((scale - 0.6) / 0.4).clamp(0.0, 1.0),
              child: Transform.scale(scale: scale, child: dot),
            ),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: semantic.error,
                shape: BoxShape.circle,
                border: Border.all(color: colorScheme.surface, width: 1.5),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
