import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../theme/app_motion.dart';

/// Shrinks its child to [pressedScale] the moment a pointer goes down on it,
/// and lets it go on release, cancel (a touch that turns into a scroll) or
/// leaving. This is the Figma "Button press state — spec": scale 0.97 in 80ms
/// on pointer-down, back in 150ms on release, no scale under reduced motion.
///
/// It listens to raw pointer events rather than tap callbacks, because a
/// button inside a scrollable only learns it was tapped after the gesture
/// arena settles, which is the delay this exists to remove. It never claims
/// the gesture, so the wrapped button still decides whether the touch is a
/// tap, and scrolling still wins over it.
///
/// The pressed fill stays the button's own (its theme's pressed overlay).
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.enabled,
    this.pressedScale = 0.97,
  });

  final Widget child;

  /// Whether a press shows. Left null, it follows a Material button child's
  /// own enabled state, so a disabled button never moves.
  final bool? enabled;

  bool get _enabled {
    final explicit = enabled;
    if (explicit != null) return explicit;
    final button = child;
    return button is ButtonStyleButton ? button.enabled : true;
  }
  final double pressedScale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _pressed = false;
  int? _pointer;
  Offset _origin = Offset.zero;

  void _down(PointerDownEvent event) {
    if (!widget._enabled || _pointer != null) return;
    if (event.kind == PointerDeviceKind.mouse && event.buttons != kPrimaryButton) return;
    _pointer = event.pointer;
    _origin = event.position;
    setState(() => _pressed = true);
  }

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    if (_pressed) setState(() => _pressed = false);
  }

  // A touch that travels past the slop has become a scroll or a drag (raw
  // pointer events keep arriving after a scrollable wins the gesture), and
  // one that leaves the control is no longer a press on it.
  void _move(PointerMoveEvent event) {
    if (event.pointer != _pointer) return;
    final box = context.findRenderObject();
    final slop = computeHitSlop(event.kind, MediaQuery.maybeGestureSettingsOf(context));
    if ((event.position - _origin).distance > slop ||
        (box is RenderBox && !box.size.contains(event.localPosition))) {
      _release(event);
    }
  }

  @override
  void didUpdateWidget(PressScale oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget._enabled && _pressed) {
      _pointer = null;
      _pressed = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scale = _pressed && !reduceMotion ? widget.pressedScale : 1.0;
    return Listener(
      behavior: HitTestBehavior.deferToChild,
      onPointerDown: _down,
      onPointerMove: _move,
      onPointerUp: _release,
      onPointerCancel: _release,
      child: AnimatedScale(
        scale: scale,
        duration: _pressed ? AppMotionDuration.pressIn : AppMotionDuration.pressOut,
        curve: _pressed ? Curves.easeOut : Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
