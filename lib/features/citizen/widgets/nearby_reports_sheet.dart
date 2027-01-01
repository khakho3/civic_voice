import '../../../widgets/report_location_map_screen.dart';
import 'package:civic_voice/core/theme/app_map_style.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/api_client.dart';
import '../../../widgets/async_action_button.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../models/posting_rules.dart';
import '../services/report_flag_service.dart';
import 'civic_glass_card.dart';
import 'flag_report_dialog.dart';
import 'nearby_seconding_card.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/info_title.dart';

/// Privacy-limited nearby summaries. Foreign reports never enter own tracking.
class NearbyReportsSheet extends StatefulWidget {
  const NearbyReportsSheet({
    super.key,
    required this.load,
    required this.confirm,
    this.flag = flagReport,
    this.initialReportId,
  });
  final Future<List<NearbySecondingReport>> Function() load;
  final Future<void> Function(NearbySecondingReport) confirm;
  final FlagReport flag;

  /// Opens straight on this report when the list still has it (a row tapped
  /// in Home's Near you).
  final String? initialReportId;
  @override
  State<NearbyReportsSheet> createState() => _NearbyReportsSheetState();
}

class _NearbyReportsSheetState extends State<NearbyReportsSheet> {
  List<NearbySecondingReport>? _reports;
  NearbySecondingReport? _selected;
  String? _error;
  String? _confirmationMessage;
  bool _loading = true;
  bool _confirming = false;
  bool _uncertain = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _selected = null;
    });
    try {
      final reports = await widget.load();
      if (mounted) {
        final wanted = widget.initialReportId;
        setState(() {
          _reports = reports;
          _uncertain = false;
          if (wanted != null && _reports != null) {
            for (final report in reports) {
              if (report.id == wanted) _selected = report;
            }
          }
        });
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ApiException
              ? error.message
              : 'Could not check nearby reports. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirm() async {
    final selected = _selected;
    if (selected == null || _confirming || _uncertain) return;
    setState(() {
      _confirming = true;
      _confirmationMessage = null;
    });
    try {
      await widget.confirm(selected);
      if (!mounted) return;
      setState(() {
        _reports = _reports?.where((item) => item.id != selected.id).toList();
        _selected = null;
        _confirmationMessage = 'Thanks for confirming this report.';
      });
    } catch (error) {
      if (!mounted) return;
      final knownRejection =
          error is ApiException &&
          error.statusCode >= 400 &&
          error.statusCode < 500 &&
          error.statusCode != 408;
      setState(() {
        _uncertain = !knownRejection;
        _confirmationMessage = knownRejection
            ? error.message
            : 'We could not verify whether your confirmation was saved. Refresh nearby reports before trying again.';
      });
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _flag(NearbySecondingReport report) async {
    final sent = await showFlagReportDialog(
      context,
      reportId: report.id,
      flag: widget.flag,
    );
    if (!sent || !mounted) return;
    setState(() {
      _reports = _reports?.where((item) => item.id != report.id).toList();
      _selected = null;
      _confirmationMessage = flaggedThanks;
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Semantics(
      namesRoute: true,
      label: 'Nearby Reports',
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .75,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: [
              const InfoTitle(
                title: 'Nearby Reports',
                message:
                    'Reports within 300 metres that you can help confirm. '
                    'Your own reports stay in My Reports.',
              ),
              const SizedBox(height: AppSpacing.sm),
              if (_loading)
                const GhanaLoadingIndicator(label: 'Checking nearby reports…'),
              if (!_loading && _error != null) ...[
                Text(_error!, semanticsLabel: _error),
                AsyncActionButton(label: 'Retry nearby', onPressed: _load),
              ],
              if (_confirmationMessage != null)
                Semantics(liveRegion: true, child: Text(_confirmationMessage!)),
              if (!_loading && _error == null && selected == null) ...[
                if (_reports?.isEmpty ?? false)
                  const Text('No reports need confirmation nearby right now.'),
                for (final report in _reports ?? <NearbySecondingReport>[])
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: Semantics(
                      button: true,
                      child: InkWell(
                        onTap: () => setState(() {
                          _selected = report;
                          _confirmationMessage = null;
                        }),
                        child: CivicGlassCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                report.title,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text(
                                report.placeLine,
                                style: Theme.of(context).textTheme.bodySmall
                                    ?.copyWith(
                                      color: Theme.of(
                                        context,
                                      ).colorScheme.onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
              if (!_loading && _error == null && selected != null) ...[
                PressScale(child: TextButton(
                  onPressed: _confirming
                      ? null
                      : () => setState(() => _selected = null),
                  child: const Text('Back to nearby reports'),
                )),
                Text(
                  selected.title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: AppSpacing.xs),
                NearbyReportFacts(report: selected),
                const SizedBox(height: AppSpacing.md),
                if (selected.latitude != null && selected.longitude != null)
                  SizedBox(
                    height: 200,
                    child: GoogleMap(
                      style: AppMapStyle.of(context),
                      liteModeEnabled: true,
                      initialCameraPosition: CameraPosition(
                        target: LatLng(selected.latitude!, selected.longitude!),
                        zoom: 16,
                      ),
                      markers: {
                        Marker(
                          markerId: MarkerId(selected.id),
                          position: LatLng(
                            selected.latitude!,
                            selected.longitude!,
                          ),
                        ),
                      },
                      zoomControlsEnabled: false,
                      mapToolbarEnabled: false,
                      scrollGesturesEnabled: false,
                      zoomGesturesEnabled: false,
                      rotateGesturesEnabled: false,
                      tiltGesturesEnabled: false,
                      myLocationButtonEnabled: false,
                    ),
                  ),
                const SizedBox(height: AppSpacing.md),
                ReportLocationPreviewAction(
                  latitude: selected.latitude,
                  longitude: selected.longitude,
                  label: selected.title,
                ),
                const Text(
                  "Confirm only if you can see it's still there. We'll check your current location.",
                ),
                const SizedBox(height: AppSpacing.md),
                NearbyAnswerButtons(
                  busy: _confirming,
                  canConfirm: !_uncertain,
                  onStillThere: _confirm,
                  onNotSure: () => setState(() {
                    _reports = _reports
                        ?.where((item) => item.id != selected.id)
                        .toList();
                    _selected = null;
                  }),
                ),
                const SizedBox(height: AppSpacing.sm),
                PressScale(
                  child: TextButton(
                    onPressed: _confirming ? null : () => _flag(selected),
                    child: const Text('Flag as inappropriate'),
                  ),
                ),
              ],
              if (!_loading)
                AsyncActionButton(
                  label: 'Refresh nearby',
                  kind: AsyncActionKind.text,
                  onPressed: _confirming ? null : _load,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
