import 'package:civic_voice/core/widgets/press_scale.dart';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/breathing_dot.dart';
import '../../../widgets/profile_info_button.dart';
import 'civic_glass_card.dart';
import 'nearby_seconding_card.dart';

/// Where Home's "Near you" stands. The location states keep the card in its
/// place and shape, with the one action that helps under a muted map.
enum NearYouStatus {
  loading,
  loaded,

  /// Location permission not given yet.
  ask,

  /// The phone's location service is switched off.
  gpsOff,

  /// Location permission refused for good; only app settings can change it.
  blocked,

  /// A fix or the search failed.
  failed,
}

const double _rangeMetres = 300;

/// Home's "Near you" section, for citizens who already have reports: a few
/// open reports from other people nearby, so they can back one instead of
/// filing it again. New citizens keep the big "Report a Community Issue"
/// card. Same layout and copy as the web's NearYouSection.
class NearYouSection extends StatelessWidget {
  const NearYouSection({
    super.key,
    required this.status,
    required this.reports,
    required this.onOpen,
    required this.onSeeAll,
    required this.onFix,
    this.onReport,
    this.originLatitude,
    this.originLongitude,
    this.limit = 3,
  });

  final NearYouStatus status;
  final List<NearbySecondingReport> reports;
  final double? originLatitude;
  final double? originLongitude;
  final ValueChanged<NearbySecondingReport> onOpen;
  final VoidCallback onSeeAll;

  /// The location state's own action: allow, turn on, open settings or retry.
  final VoidCallback onFix;

  /// Opens a new report; offered when nothing is open nearby.
  final VoidCallback? onReport;
  final int limit;

  bool get _off =>
      status != NearYouStatus.loading && status != NearYouStatus.loaded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final shown = status == NearYouStatus.loaded
        ? reports.take(limit).toList()
        : const <NearbySecondingReport>[];

    return Semantics(
      container: true,
      label: 'Near you',
      child: CivicGlassCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  // Gold-tinted badge, as on web.
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    borderRadius: AppRadius.allMd,
                  ),
                  child: Icon(
                    AppIcons.pinned,
                    size: AppIconSize.md,
                    color: semantic.actionText,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          'Near you',
                          style: theme.textTheme.titleMedium,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const ProfileInfoButton(
                        title: 'Near you',
                        message:
                            "Open reports from other people within 300 metres of you. If you've seen one, back it instead of reporting it again.",
                      ),
                    ],
                  ),
                ),
                if (shown.isNotEmpty)
                  PressScale(
                    child: TextButton(
                      onPressed: onSeeAll,
                      // Ends in line with the card's content.
                      style: TextButton.styleFrom(
                        padding: const EdgeInsetsDirectional.only(
                          start: AppSpacing.md,
                        ),
                      ),
                      child: const Text('See all'),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_off)
              _LocationOff(status: status, onFix: onFix)
            else ...[
              NearYouMap(
                reports: shown,
                originLatitude: originLatitude,
                originLongitude: originLongitude,
                muted: status == NearYouStatus.loaded && shown.isEmpty,
              ),
              const SizedBox(height: AppSpacing.sm),
              if (status == NearYouStatus.loading)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    'Checking near you…',
                    style: theme.textTheme.bodySmall,
                  ),
                )
              // Location works but nothing is open nearby: say so plainly
              // and offer the one useful next step. Same as web.
              else if (shown.isEmpty)
                Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Nothing reported near you',
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'No open reports from other people within 300 metres. Seen a problem? Report it.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      if (onReport != null) ...[
                        const SizedBox(height: AppSpacing.sm),
                        PressScale(
                          child: OutlinedButton(
                            onPressed: onReport,
                            child: const Text('Report an issue'),
                          ),
                        ),
                      ],
                    ],
                  ),
                )
              else
                for (var index = 0; index < shown.length; index++) ...[
                  if (index > 0)
                    Divider(height: 1, color: theme.colorScheme.outlineVariant),
                  _NearYouRow(
                    index: index,
                    report: shown[index],
                    onTap: () => onOpen(shown[index]),
                  ),
                ],
            ],
          ],
        ),
      ),
    );
  }
}

class _NearYouRow extends StatelessWidget {
  const _NearYouRow({
    required this.index,
    required this.report,
    required this.onTap,
  });

  final int index;
  final NearbySecondingReport report;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final metres = report.distanceMeters.round();
    final caption = [
      if (report.category.isNotEmpty) report.category,
      '$metres m',
      if (report.seconderCount > 0) '${report.seconderCount} backing',
    ].join(' · ');

    return Semantics(
      button: true,
      label: '${report.title}, $metres metres away',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppRadius.allMd,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
            child: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: semantic.actionFill,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${index + 1}',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: semantic.onAction,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        report.title,
                        style: theme.textTheme.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        caption,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                Icon(
                  AppIcons.chevronRight,
                  size: AppIconSize.md,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationOff extends StatelessWidget {
  const _LocationOff({required this.status, required this.onFix});

  final NearYouStatus status;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (title, message, action) = switch (status) {
      NearYouStatus.gpsOff => (
        'Location is off',
        "Turn on your phone's location to see nearby reports.",
        'Turn on location',
      ),
      NearYouStatus.blocked => (
        'Location is blocked',
        'Allow location for CivicVoice in your phone settings to see nearby reports.',
        'Open settings',
      ),
      NearYouStatus.failed => (
        "We couldn't find you",
        'Your location could not be read. Check that location is on, then try again.',
        'Try again',
      ),
      _ => (
        'Location is off',
        'Nearby reports need your location.',
        'Allow location',
      ),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          label: title,
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.5,
                ),
                borderRadius: AppRadius.allMd,
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(
                    alpha: 0.6,
                  ),
                ),
              ),
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        AppIcons.locationOff,
                        size: AppIconSize.lg,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        title,
                        style: theme.textTheme.titleSmall,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (status == NearYouStatus.failed)
          PressScale(
            child: OutlinedButton(onPressed: onFix, child: Text(action)),
          )
        else
          PressScale(
            child: FilledButton(onPressed: onFix, child: Text(action)),
          ),
      ],
    );
  }
}

/// A drawn map of what other people reported near the citizen: rings at 100,
/// 200 and 300 m around "You", one numbered pin per report. Drawn from theme
/// colours, so it matches light and dark without map tiles.
class NearYouMap extends StatelessWidget {
  const NearYouMap({
    super.key,
    required this.reports,
    this.originLatitude,
    this.originLongitude,
    this.muted = false,
  });

  /// Nothing nearby: rings and scale fade back, the You dot stays.
  final bool muted;
  final List<NearbySecondingReport> reports;
  final double? originLatitude;
  final double? originLongitude;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final count = reports.length;
    return Semantics(
      image: true,
      label: count == 0
          ? 'Map around you'
          : 'Map of $count ${count == 1 ? 'report' : 'reports'} near you',
      child: ClipRRect(
        borderRadius: AppRadius.allMd,
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: CustomPaint(
            painter: _NearYouMapPainter(
              surface: theme.colorScheme.surfaceContainerHighest.withValues(
                alpha: 0.35,
              ),
              grid: theme.colorScheme.outlineVariant.withValues(alpha: 0.35),
              ring: theme.colorScheme.onSurface.withValues(
                alpha: muted ? 0.1 : 0.18,
              ),
              label: theme.colorScheme.onSurfaceVariant.withValues(
                alpha: muted ? 0.55 : 1,
              ),
              textStyle: theme.textTheme.labelSmall ?? const TextStyle(),
            ),
            // Pins stay above the dot. The dot repaints on its own, so its
            // breathing never redraws the map or the pins.
            foregroundPainter: _NearYouPinsPainter(
              points: [
                for (var i = 0; i < count; i++)
                  _plot(reports[i], originLatitude, originLongitude, i),
              ],
              pin: semantic.actionFill,
              onPin: semantic.onAction,
              textStyle: theme.textTheme.labelSmall ?? const TextStyle(),
            ),
            // Same as web: blue "You" dot with a surface ring. With reports
            // nearby its halo is wide and quick; with none it breathes slowly
            // and stays close.
            child: Center(
              child: count == 0
                  ? BreathingDot(
                      color: semantic.statusInProgress,
                      size: 12,
                      ring: theme.colorScheme.surface,
                      reach: 7,
                      halo: (from: 0.08, to: 0.22, still: 0.15),
                      breath: const Duration(milliseconds: 1800),
                    )
                  : BreathingDot(
                      color: semantic.statusInProgress,
                      size: 14,
                      ring: theme.colorScheme.surface,
                      reach: 18,
                      halo: (from: 0.14, to: 0.36, still: 0.25),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Where a report sits from the person as a fraction of the 300 m range:
/// east is +x, north is -y. Without coordinates the pin goes on a fixed
/// bearing at its distance, so the ring it falls on stays honest.
Offset _plot(
  NearbySecondingReport report,
  double? originLatitude,
  double? originLongitude,
  int index,
) {
  final distance = report.distanceMeters.clamp(0, _rangeMetres) / _rangeMetres;
  final lat = report.latitude, lng = report.longitude;
  if (originLatitude != null &&
      originLongitude != null &&
      lat != null &&
      lng != null &&
      lat.isFinite &&
      lng.isFinite) {
    final east =
        (lng - originLongitude) *
        math.cos(originLatitude * math.pi / 180) *
        111320;
    final north = (lat - originLatitude) * 110540;
    final length = math.sqrt(east * east + north * north);
    if (length > 0) {
      return Offset(east / length * distance, -north / length * distance);
    }
  }
  final angle = (-60 + index * 110) * math.pi / 180;
  return Offset(math.cos(angle) * distance, math.sin(angle) * distance);
}

class _NearYouMapPainter extends CustomPainter {
  _NearYouMapPainter({
    required this.surface,
    required this.grid,
    required this.ring,
    required this.label,
    required this.textStyle,
  });

  final Color surface;
  final Color grid;
  final Color ring;
  final Color label;
  final TextStyle textStyle;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = surface);
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    final step = size.height / 9;
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), gridPaint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gridPaint);
    }

    final center = size.center(Offset.zero);
    final radius = _mapRadius(size);
    final ringPaint = Paint()
      ..color = ring
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    // Dashed rings, 3 on and 4 off, as on web.
    for (var r = 1; r <= 3; r++) {
      final ringRadius = radius * r / 3;
      final rect = Rect.fromCircle(center: center, radius: ringRadius);
      final step = 7 / ringRadius;
      for (var a = 0.0; a < math.pi * 2; a += step) {
        canvas.drawArc(rect, a, 3 / ringRadius, false, ringPaint);
      }
    }
    _text(
      canvas,
      '300 m',
      center + Offset(radius + 4, -14),
      textStyle.copyWith(color: label),
    );
  }

  @override
  bool shouldRepaint(_NearYouMapPainter old) =>
      old.surface != surface ||
      old.grid != grid ||
      old.ring != ring ||
      old.label != label ||
      old.textStyle != textStyle;
}

class _NearYouPinsPainter extends CustomPainter {
  _NearYouPinsPainter({
    required this.points,
    required this.pin,
    required this.onPin,
    required this.textStyle,
  });

  final List<Offset> points;
  final Color pin;
  final Color onPin;
  final TextStyle textStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = _mapRadius(size);
    final pinPaint = Paint()..color = pin;
    for (var i = 0; i < points.length; i++) {
      final tip = center + points[i] * radius;
      final head = tip - const Offset(0, 16);
      final path = Path()
        ..moveTo(tip.dx, tip.dy)
        ..quadraticBezierTo(tip.dx - 10, head.dy + 6, tip.dx - 10, head.dy)
        ..arcToPoint(
          Offset(tip.dx + 10, head.dy),
          radius: const Radius.circular(10),
        )
        ..quadraticBezierTo(tip.dx + 10, head.dy + 6, tip.dx, tip.dy)
        ..close();
      canvas.drawShadow(path, Colors.black, 2, false);
      canvas.drawPath(path, pinPaint);
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Color.lerp(pin, Colors.black, 0.45)!,
      );
      _text(
        canvas,
        '${i + 1}',
        head,
        textStyle.copyWith(color: onPin, fontWeight: FontWeight.w700),
        centered: true,
      );
    }
  }

  @override
  bool shouldRepaint(_NearYouPinsPainter old) =>
      !listEquals(old.points, points) ||
      old.pin != pin ||
      old.onPin != onPin ||
      old.textStyle != textStyle;
}

/// How far 300 m reaches on the map.
double _mapRadius(Size size) => size.height * 0.43;

void _text(
  Canvas canvas,
  String text,
  Offset at,
  TextStyle style, {
  bool centered = false,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
  )..layout();
  final offset = centered
      ? at - Offset(painter.width / 2, painter.height / 2)
      : at;
  painter.paint(canvas, offset);
}
