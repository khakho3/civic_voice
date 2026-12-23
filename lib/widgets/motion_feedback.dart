import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// One-shot horizontal shake for a field that just failed validation
/// (F05). Bump [trigger] (any changing value, typically an attempt
/// counter) to play it once; equal values never replay. Reduced motion
/// disables the movement — the error text and color still carry the state.
class ErrorShake extends StatefulWidget {
  const ErrorShake({super.key, required this.trigger, required this.child});

  final Object? trigger;
  final Widget child;

  /// Total shake duration.
  static const Duration duration = AppMotionDuration.moderate;

  @override
  State<ErrorShake> createState() => _ErrorShakeState();
}

class _ErrorShakeState extends State<ErrorShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: ErrorShake.duration,
  );

  @override
  void didUpdateWidget(ErrorShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.trigger != oldWidget.trigger &&
        widget.trigger != null &&
        !AppMotion.reduceMotion(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        // Three decaying oscillations, at most 6px either side.
        const amplitude = AppSpacing.xs * 1.5;
        final offset = math.sin(t * math.pi * 6) * (1 - t) * amplitude;
        return Transform.translate(offset: Offset(offset, 0), child: child);
      },
    );
  }
}

/// The one success check, for every role: a green disc with a white tick that
/// rises, turns upright and draws itself in once when it appears. Small beside
/// a line of text; [SuccessCheck.large] on a page that says a step is done.
/// Reduced motion shows the finished mark immediately.
///
/// Look and motion from "Success check" by Jakub Antalik,
/// https://transitions.dev. Everything is drawn on a 48-unit grid, so it keeps
/// its proportions at any size. The same green in light and dark.
class SuccessCheck extends StatelessWidget {
  const SuccessCheck({super.key, this.size = AppIconSize.standard});
  const SuccessCheck.large({super.key}) : size = 72;

  final double size;

  static const _appearMs = 500, _drawDelayMs = 80;
  static const duration = Duration(milliseconds: _appearMs + _drawDelayMs);
  static const _easeOut = Cubic(0.22, 1, 0.36, 1);
  static const _easeRise = Cubic(0.34, 1.35, 0.64, 1);

  @override
  Widget build(BuildContext context) {
    final unit = size / 48;
    return ExcludeSemantics(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: AppMotion.duration(context, duration),
        builder: (context, value, _) {
          final ms = value * duration.inMilliseconds;
          final appear = (ms / _appearMs).clamp(0.0, 1.0);
          final draw = ((ms - _drawDelayMs) / _appearMs).clamp(0.0, 1.0);
          final shown = _easeOut.transform(appear);
          final blur = (1 - shown) * 10 * unit;
          return Transform.translate(
            offset: Offset(0, (1 - _easeRise.transform(appear)) * 40 * unit),
            child: Transform.rotate(
              angle: (1 - shown) * 80 * math.pi / 180,
              child: Opacity(
                opacity: shown,
                child: ImageFiltered(
                  enabled: blur > 0.01,
                  imageFilter: ImageFilter.blur(
                    sigmaX: blur,
                    sigmaY: blur,
                    tileMode: TileMode.decal,
                  ),
                  child: CustomPaint(
                    size: Size.square(size),
                    painter: _CheckPainter(_easeOut.transform(draw)),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter(this.progress);

  final double progress;

  static const _green = Color(0xFF35BA00);

  static Paint _shade(double opacity, [double blur = 0]) => Paint()
    ..color = Colors.black.withValues(alpha: opacity)
    // A CSS shadow's blur radius is twice the sigma.
    ..maskFilter = blur == 0
        ? null
        : MaskFilter.blur(BlurStyle.normal, blur / 2);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 48);
    const center = Offset(24, 24);
    const down = Offset(0, 1);
    canvas.drawCircle(center + down, 24, _shade(0.08, 4));
    canvas.drawCircle(center + down, 24, _shade(0.10, 1));
    canvas.drawCircle(center, 24, Paint()..color = _green);

    // Inside the edge: a hairline all round, and a soft line along the bottom.
    final disc = Rect.fromCircle(center: center, radius: 24);
    canvas.save();
    canvas.clipPath(Path()..addOval(disc));
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(disc.inflate(4))
        ..addOval(disc.shift(-down)),
      _shade(0.09, 1),
    );
    canvas.restore();
    canvas.drawCircle(
      center,
      23.5,
      _shade(0.05)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    if (progress <= 0) return;
    final tick = Path()
      ..moveTo(17.28, 24.96)
      ..lineTo(21.76, 29.76)
      ..lineTo(30.72, 20.16);
    final metric = tick.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
