import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// A small dot with a soft halo that breathes: the API status badge, help
/// nobody has opened yet, and "You" on Home's Near you map. With reduced motion
/// the halo stays still.
class BreathingDot extends StatefulWidget {
  const BreathingDot({
    super.key,
    required this.color,
    this.size = 10,
    this.halo = (from: 0.12, to: 0.3, still: 0.2),
    this.reach = 4,
    this.breath = const Duration(milliseconds: 900),
    this.breathing = true,
    this.ring,
    this.dotKey,
    this.haloKey,
  });

  final Color color;
  final double size;

  /// How strong the halo is at its smallest, its largest and standing still.
  final ({double from, double to, double still}) halo;

  /// How far the halo goes past the dot's edge. The dot itself keeps its place
  /// and its space.
  final double reach;

  /// One breath in, or out.
  final Duration breath;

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
    duration: widget.breath,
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
    if (oldWidget.breath != widget.breath) {
      _controller
        ..stop()
        ..duration = widget.breath;
    }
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
                    left: 2 - widget.reach,
                    top: 2 - widget.reach,
                    width: size + widget.reach * 2,
                    height: size + widget.reach * 2,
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

/// The breathing dot's look, much stronger, around an icon: two gold rings,
/// so the maintenance page reads as at work and not as stuck. The web draws
/// the same one. With reduced motion the rings stand still.
class BreathingBadge extends StatefulWidget {
  const BreathingBadge({super.key, required this.icon});

  final IconData icon;

  @override
  State<BreathingBadge> createState() => _BreathingBadgeState();
}

class _BreathingBadgeState extends State<BreathingBadge>
    with SingleTickerProviderStateMixin {
  static const _size = 56.0;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduceMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _ring(Color gold, double scale, double alpha) => Transform.scale(
    scale: scale,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: gold.withValues(alpha: alpha),
        shape: BoxShape.circle,
      ),
      child: const SizedBox.square(dimension: _size),
    ),
  );

  @override
  Widget build(BuildContext context) {
    const gold = AppColors.primary;
    final scheme = Theme.of(context).colorScheme;
    final still = AppMotion.reduceMotion(context);
    return Padding(
      // Room for the rings at their widest.
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.lg),
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, disc) {
            final pulse = Curves.easeInOut.transform(_controller.value);
            return Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                disc!,
                _ring(
                  gold,
                  still ? 1.6 : .9 + pulse * .9,
                  still ? .16 : .1 + pulse * .12,
                ),
                _ring(
                  gold,
                  still ? 1.4 : .9 + pulse * .5,
                  still ? .45 : .1 + pulse * .35,
                ),
                Icon(
                  widget.icon,
                  size: AppIconSize.md,
                  color: AppSemanticColors.of(context).actionText,
                ),
              ],
            );
          },
          child: Container(
            width: _size,
            height: _size,
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                gold.withValues(alpha: .22),
                scheme.surface,
              ),
              shape: BoxShape.circle,
            ),
          ),
        ),
      ),
    );
  }
}
