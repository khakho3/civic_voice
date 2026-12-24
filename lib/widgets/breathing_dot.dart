import 'package:flutter/material.dart';

import '../core/theme/app_motion.dart';

/// A small dot with a soft halo that breathes: the API status badge, help
/// nobody has opened yet, and "You" on Home's Near you map. With reduced motion
/// the halo stays still.
class BreathingDot extends StatefulWidget {
  const BreathingDot({
    super.key,
    required this.color,
    this.size = 10,
    this.halo = (from: 0.12, to: 0.3, still: 0.2),
    this.breathing = true,
    this.ring,
    this.dotKey,
    this.haloKey,
  });

  final Color color;
  final double size;

  /// How strong the halo is at its smallest, its largest and standing still.
  final ({double from, double to, double still}) halo;

  /// False draws the plain dot, in the same space.
  final bool breathing;

  /// A thin edge that lifts the dot off a busy background.
  final Color? ring;
  final Key? dotKey;
  final Key? haloKey;

  @override
  State<BreathingDot> createState() => _BreathingDotState();
}

class _BreathingDotState extends State<BreathingDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  void _syncMotion() {
    if (widget.breathing && !AppMotion.reduceMotion(context)) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else {
      _controller.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncMotion();
  }

  @override
  void didUpdateWidget(covariant BreathingDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncMotion();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = AppMotion.reduceMotion(context);
    final color = widget.color;
    final halo = widget.halo;
    final size = widget.size;
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final pulse = Curves.easeInOut.transform(_controller.value);
          return SizedBox.square(
            dimension: size + 4,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                if (widget.breathing)
                  Positioned(
                    left: -2,
                    top: -2,
                    width: size + 8,
                    height: size + 8,
                    child: Transform.scale(
                      scale: still ? 1 : 0.65 + pulse * 0.55,
                      child: DecoratedBox(
                        key: widget.haloKey,
                        decoration: BoxDecoration(
                          color: color.withValues(
                            alpha: still
                                ? halo.still
                                : halo.from + pulse * (halo.to - halo.from),
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                  ),
                Container(
                  key: widget.dotKey,
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                    boxShadow: [
                      if (widget.breathing)
                        BoxShadow(
                          color: color.withValues(alpha: 0.35),
                          blurRadius: 5,
                        ),
                      if (widget.ring case final ring?)
                        BoxShadow(color: ring, spreadRadius: 1),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
