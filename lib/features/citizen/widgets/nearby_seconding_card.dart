import 'package:flutter/material.dart';

import '../../../widgets/busy_indicator.dart';

import '../../../core/theme/app_theme.dart';
import '../../../utils/civic_date.dart';
import 'civic_glass_card.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';

class NearbySecondingReport {
  const NearbySecondingReport({
    required this.id,
    required this.reference,
    required this.title,
    required this.category,
    required this.distanceMeters,
    required this.seconderCount,
    this.latitude,
    this.longitude,
    this.reportedOn,
  });

  /// Discovery contains only reports still eligible for confirmation. Similar
  /// report suggestions share this display model but may already be confirmed.
  factory NearbySecondingReport.fromDiscovery(Map<String, dynamic> json) {
    final id = json['id'];
    final latitude = json['latitude'], longitude = json['longitude'];
    final distance = json['distanceMeters'], count = json['seconderCount'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(id) ||
        ['publicReference', 'title', 'category'].any(
          (key) => json[key] is! String || (json[key] as String).trim().isEmpty,
        ) ||
        latitude is! num ||
        !latitude.isFinite ||
        latitude.abs() > 90 ||
        longitude is! num ||
        !longitude.isFinite ||
        longitude.abs() > 180 ||
        distance is! num ||
        !distance.isFinite ||
        distance < 0 ||
        distance > 300 ||
        count is! int ||
        count < 0 ||
        count >= 5) {
      throw const FormatException('Nearby report could not be verified.');
    }
    return NearbySecondingReport(
      id: id,
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
      reference: json['publicReference'] as String,
      title: json['title'] as String,
      category: json['category'] as String,
      distanceMeters: distance.toDouble(),
      seconderCount: count,
      reportedOn: _day(json['reportedOn']),
    );
  }

  factory NearbySecondingReport.fromApi(Map<String, dynamic> json) =>
      NearbySecondingReport(
        id: json['id'] as String,
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
        reference: json['publicReference'] as String? ?? '',
        title: json['title'] as String? ?? 'Community issue',
        category: json['category'] as String? ?? 'General',
        distanceMeters: (json['distanceMeters'] as num?)?.toDouble() ?? 0,
        seconderCount: (json['seconderCount'] as num?)?.toInt() ?? 0,
      );

  final String id;
  final String reference;
  final String title;
  final String category;
  final double distanceMeters;
  final int seconderCount;
  final double? latitude;
  final double? longitude;

  /// The day it was sent, in Ghana time. Null from an older API.
  final DateTime? reportedOn;

  static DateTime? _day(Object? value) =>
      value is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)
      ? DateTime.tryParse('${value}T00:00:00Z')
      : null;

  /// "Drainage · 15 m away". The web's nearbyFacts says the same.
  String get placeLine => '$category · ${distanceMeters.round()} m away';

  /// "Reported 26 Dec · Confirmed by 2 people".
  String historyLine({DateTime? now}) {
    final sent = reportedOn;
    var day = sent == null ? null : formatCivicDay(sent, now: now);
    if (day == 'Today' || day == 'Yesterday') day = day!.toLowerCase();
    return [
      if (day != null) 'Reported $day',
      seconderCount == 0
          ? 'Not confirmed yet'
          : 'Confirmed by $seconderCount '
                '${seconderCount == 1 ? 'person' : 'people'}',
    ].join(' · ');
  }
}

/// What helps someone pick "Not sure" or "Still there".
class NearbyReportFacts extends StatelessWidget {
  const NearbyReportFacts({super.key, required this.report});

  final NearbySecondingReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(report.placeLine, style: style),
        const SizedBox(height: 2),
        Text(report.historyLine(), style: style),
      ],
    );
  }
}

class NearbySecondingCard extends StatelessWidget {
  const NearbySecondingCard({
    super.key,
    required this.report,
    required this.onConfirm,
    required this.onNotSure,
    this.busy = false,
  });

  final NearbySecondingReport report;
  final VoidCallback onConfirm;
  final VoidCallback onNotSure;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CivicGlassCard(
      key: ValueKey('nearby-seconding-${report.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                AppIcons.location,
                color: AppSemanticColors.of(context).actionText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Can you confirm this nearby report?',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(report.title, style: theme.textTheme.bodyLarge),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          NearbyReportFacts(report: report),
          const SizedBox(height: AppSpacing.md),
          NearbyAnswerButtons(
            onNotSure: onNotSure,
            onStillThere: onConfirm,
            busy: busy,
          ),
        ],
      ),
    );
  }
}

/// "Not sure" and "Still there": two equal one-line buttons, one above the
/// other when a large font leaves no room beside each other. The web's pair
/// looks the same.
class NearbyAnswerButtons extends StatelessWidget {
  const NearbyAnswerButtons({
    super.key,
    required this.onNotSure,
    required this.onStillThere,
    this.busy = false,
    this.canConfirm = true,
  });

  final VoidCallback onNotSure;
  final VoidCallback onStillThere;
  final bool busy;
  final bool canConfirm;

  static const _padding = AppSpacing.sm + AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: _padding),
      ),
    );
    final notSure = PressScale(
      child: OutlinedButton(
        style: style,
        onPressed: busy ? null : onNotSure,
        child: const Text('Not sure', maxLines: 1),
      ),
    );
    final stillThere = PressScale(
      child: FilledButton(
        style: style,
        onPressed: busy ? null : onStillThere,
        child: BusyLabel(
          busy: busy,
          busyLabel: 'Confirming report',
          child: const Text('Still there', maxLines: 1),
        ),
      ),
    );
    // Room for "Still there" at this text size.
    final needed = MediaQuery.textScalerOf(context).scale(84) + _padding * 2;
    final pair = LayoutBuilder(
      builder: (context, box) => (box.maxWidth - AppSpacing.sm) / 2 >= needed
          ? Row(
              children: [
                Expanded(child: notSure),
                const SizedBox(width: AppSpacing.sm),
                Expanded(child: stillThere),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                notSure,
                const SizedBox(height: AppSpacing.sm),
                stillThere,
              ],
            ),
    );
    return Align(
      alignment: Alignment.centerRight,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: canConfirm
            ? pair
            : SizedBox(width: double.infinity, child: notSure),
      ),
    );
  }
}
