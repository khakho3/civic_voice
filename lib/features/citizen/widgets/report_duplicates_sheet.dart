import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/report_location_map_screen.dart';
import 'package:civic_voice/core/theme/app_map_style.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../services/api_client.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/confirm_dialog.dart';
import '../models/posting_rules.dart';
import '../services/report_duplicates_service.dart';
import '../services/report_flag_service.dart';
import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import 'flag_report_dialog.dart';
import 'nearby_seconding_card.dart';

enum DuplicateChoice { different, seconded, ownReport }

class DuplicateDecision {
  const DuplicateDecision(this.choice, [this.candidate]);
  final DuplicateChoice choice;
  final ReportDuplicateCandidate? candidate;
}

class ReportDuplicatesSheet extends StatefulWidget {
  const ReportDuplicatesSheet({
    super.key,
    required this.candidates,
    required this.confirm,
    this.flag = flagReport,
    this.newReportsPaused = false,
  });
  final List<ReportDuplicateCandidate> candidates;
  final Future<void> Function(NearbySecondingReport) confirm;
  final FlagReport flag;

  /// Confirming an existing issue still works while new reports are
  /// paused; reporting a different issue waits until they open again.
  final bool newReportsPaused;
  @override
  State<ReportDuplicatesSheet> createState() => _ReportDuplicatesSheetState();
}

class _ReportDuplicatesSheetState extends State<ReportDuplicatesSheet> {
  bool _busy = false;
  bool _uncertain = false;
  String? _error;
  String? _map;

  /// Flagged ones leave the list.
  late List<ReportDuplicateCandidate> _candidates = widget.candidates;
  bool _flagged = false;

  Future<void> _flag(ReportDuplicateCandidate item) async {
    final sent = await showFlagReportDialog(
      context,
      reportId: item.report.id,
      flag: widget.flag,
    );
    if (!sent || !mounted) return;
    setState(() {
      _flagged = true;
      _candidates = [
        for (final other in _candidates)
          if (other.report.id != item.report.id) other,
      ];
    });
  }

  VoidCallback? get _different => _busy || widget.newReportsPaused
      ? null
      : () => Navigator.of(
          context,
        ).pop(const DuplicateDecision(DuplicateChoice.different));

  Future<void> _second(ReportDuplicateCandidate item) async {
    if (_busy || _uncertain) return;
    setState(() => _busy = true);
    try {
      final accepted = await showConfirmDialog(
        context,
        title: 'Confirm this issue?',
        message:
            "Only if you can see it's still there. We'll check you're within 300 m, and you'll follow this report instead of sending another.",
        confirmLabel: 'Confirm',
      );
      if (!mounted || !accepted) return;
      await widget.confirm(item.report);
      if (mounted) {
        Navigator.of(
          context,
        ).pop(DuplicateDecision(DuplicateChoice.seconded, item));
      }
    } catch (error) {
      if (!mounted) return;
      final knownRejection =
          error is ApiException &&
          error.statusCode >= 400 &&
          error.statusCode < 500 &&
          error.statusCode != 408;
      setState(() {
        _uncertain = !knownRejection;
        _error = knownRejection
            ? error.message
            : 'We could not verify whether your confirmation was saved. Check Nearby Reports before confirming again. Your draft is saved.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return PopScope(
      canPop: !_busy,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .85,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          children: [
            Text(
              _candidates.isEmpty
                  ? 'Nothing similar nearby'
                  : 'Is this already reported?',
              style: theme.textTheme.titleLarge,
            ),
            if (_candidates.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Reports near your pin. Confirm one only if you can see the issue yourself.',
                style: theme.textTheme.bodyMedium?.copyWith(color: muted),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            for (final item in _candidates)
              Padding(
                key: ValueKey('duplicate-${item.report.id}'),
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    borderRadius: AppRadius.allMd,
                    border: Border.all(color: theme.colorScheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          item.report.title,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          duplicateMeta(item),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: AppSpacing.sm,
                          runSpacing: AppSpacing.xs,
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (!item.ownedByMe && !item.canSecond)
                              Text(
                                item.resolvedAt != null
                                    ? 'Back again? Report it below.'
                                    : item.secondedByMe
                                    ? 'You already confirmed this.'
                                    : 'Not taking confirmations.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                            if (!item.ownedByMe)
                              PressScale(
                                child: TextButton(
                                  style: _dense,
                                  onPressed: _busy ? null : () => _flag(item),
                                  child: const Text(
                                    'Flag',
                                    semanticsLabel: 'Flag as inappropriate',
                                  ),
                                ),
                              ),
                            PressScale(
                              child: TextButton(
                                style: _dense,
                                onPressed: _busy
                                    ? null
                                    : () => setState(
                                        () => _map = _map == item.report.id
                                            ? null
                                            : item.report.id,
                                      ),
                                child: Text(
                                  _map == item.report.id
                                      ? 'Hide map'
                                      : 'View on map',
                                ),
                              ),
                            ),
                            if (item.ownedByMe)
                              PressScale(
                                child: OutlinedButton(
                                  style: _dense,
                                  onPressed: _busy
                                      ? null
                                      : () => Navigator.of(context).pop(
                                          DuplicateDecision(
                                            DuplicateChoice.ownReport,
                                            item,
                                          ),
                                        ),
                                  child: const Text('View my report'),
                                ),
                              )
                            else if (item.canSecond)
                              PressScale(
                                child: FilledButton(
                                  style: _dense,
                                  onPressed: _busy || _uncertain
                                      ? null
                                      : () => _second(item),
                                  child: const Text('Same issue'),
                                ),
                              ),
                          ],
                        ),
                        if (_map == item.report.id) ...[
                          const SizedBox(height: AppSpacing.sm),
                          ClipRRect(
                            borderRadius: AppRadius.allSm,
                            child: SizedBox(
                              height: 160,
                              child: GoogleMap(
                                style: AppMapStyle.of(context),
                                liteModeEnabled: true,
                                zoomControlsEnabled: false,
                                initialCameraPosition: CameraPosition(
                                  target: LatLng(
                                    item.report.latitude!,
                                    item.report.longitude!,
                                  ),
                                  zoom: 16,
                                ),
                                markers: {
                                  Marker(
                                    markerId: MarkerId(item.report.id),
                                    position: LatLng(
                                      item.report.latitude!,
                                      item.report.longitude!,
                                    ),
                                  ),
                                },
                              ),
                            ),
                          ),
                          ReportLocationPreviewAction(
                            latitude: item.report.latitude,
                            longitude: item.report.longitude,
                            label: item.report.title,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (_flagged)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(flaggedThanks, style: theme.textTheme.bodySmall),
                ),
              ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Text(
                    _error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ),
              ),
            if (widget.newReportsPaused)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                child: Text(
                  'New reports are paused, so a different issue has to wait. Your draft is saved.',
                  style: theme.textTheme.bodySmall?.copyWith(color: muted),
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            PressScale(
              child: TextButton(
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
                child: const Text('Back to my draft'),
              ),
            ),
            PressScale(
              child: _candidates.isEmpty
                  ? FilledButton(
                      onPressed: _different,
                      child: const Text('Continue with my report'),
                    )
                  : OutlinedButton(
                      onPressed: _different,
                      child: BusyLabel(
                        busy: _busy,
                        busyLabel: 'Checking confirmation',
                        child: const Text('Mine is a different issue'),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  // Card actions are dense (40 px tall), with a 48 px tap area kept by
  // Material's default tap target size.
  static final _dense = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: AppSpacing.md),
    ),
  );
}

/// "CV-1041 · 38 m away · Under Review", or "Fixed on 12 Dec" for a match
/// that was fixed recently.
String duplicateMeta(ReportDuplicateCandidate item) {
  final resolved = item.resolvedAt;
  final state = resolved != null
      ? 'Fixed on ${formatCivicShortDay(resolved)}'
      : item.status.label;
  return '${item.report.reference} · ${item.report.distanceMeters.round()} m away · $state';
}
