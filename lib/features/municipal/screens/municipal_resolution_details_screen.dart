import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/report_location_map_screen.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import 'package:flutter/material.dart';
import '../../../services/public_case_share.dart';
import '../../../widgets/status_badge.dart';
import '../../../widgets/evidence_image_viewer.dart';

import '../../../core/theme/app_theme.dart';
import '../models/resolved_report.dart';
import '../../../widgets/glass_card.dart';
import '../widgets/municipal_detail_header.dart';
import '../../../widgets/app_message.dart';

/// MUN-008 — Resolution Details (drill-down from Resolved Reports).
///
/// Read-only outcome supplied by the scoped report list.
/// Navigation loading uses the shared native Ghana indicator.
enum MunicipalResolutionDetailsViewState { loading, loaded }

class MunicipalResolutionDetailsScreen extends StatefulWidget {
  const MunicipalResolutionDetailsScreen({
    super.key,
    this.referenceId = 'REQ-8355',
    this.initialState = MunicipalResolutionDetailsViewState.loaded,
    this.onBack,
    this.onArchive,
    this.data,
  });

  final String referenceId;
  final MunicipalResolutionDetailsViewState initialState;
  final VoidCallback? onBack;

  /// No archive workflow is specified yet — there's no archived-reports
  /// list screen for a report to move *to*, so this stays a placeholder
  /// until that destination exists. "Share Summary" needed no such
  /// destination (see [_ActionBar]'s own `_shareSummary`) and is real now.
  final VoidCallback? onArchive;
  final ResolvedReportItem? data;

  @override
  State<MunicipalResolutionDetailsScreen> createState() =>
      _MunicipalResolutionDetailsScreenState();
}

class _MunicipalResolutionDetailsScreenState
    extends State<MunicipalResolutionDetailsScreen> {
  late final MunicipalResolutionDetailsViewState _state = widget.initialState;

  // Live navigation supplies the selected record; isolated previews use fixtures.
  late final ResolvedReportItem _data =
      widget.data ?? ResolvedReportItem.mock().first;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  SizedBox(height: MunicipalDetailHeader.topInset(context)),
                  Expanded(
                    child: switch (_state) {
                      MunicipalResolutionDetailsViewState.loading =>
                        const GhanaLoadingIndicator(),
                      MunicipalResolutionDetailsViewState.loaded =>
                        _DetailsBody(data: _data),
                    },
                  ),
                  if (_state == MunicipalResolutionDetailsViewState.loaded)
                    _ActionBar(data: _data, onArchive: widget.onArchive),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: MunicipalDetailHeader(
              title: _data.isRejected
                  ? 'Rejection Details'
                  : 'Resolution Details',
              referenceId: widget.referenceId,
              onBack: widget.onBack,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Body
// ---------------------------------------------------------------------------

class _DetailsBody extends StatelessWidget {
  const _DetailsBody({required this.data});

  final ResolvedReportItem data;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.xl,
      ),
      children: [
        _SummaryCard(data: data),
        const SizedBox(height: AppSpacing.lg),
        _StatsRow(data: data),
        const SizedBox(height: AppSpacing.lg),
        _EvidenceCard(
          photoCount: data.evidencePhotoCount,
          photoUrls: data.evidencePhotoUrls,
          isRejected: data.isRejected,
        ),
        const SizedBox(height: AppSpacing.lg),
        _TimelineCard(data: data),
      ],
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.data});

  final ResolvedReportItem data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'REPORT ${data.referenceId}',
                  style: textTheme.labelSmall?.copyWith(letterSpacing: 0.96),
                ),
              ),
              ReportStatusBadge(status: data.status),
            ],
          ),
          const SizedBox(height: 2),
          Text(data.title, style: textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Row(
            children: [
              Icon(
                AppIcons.location,
                size: AppIconSize.sm,
                color: colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(data.locationLabel, style: textTheme.bodySmall),
              ),
            ],
          ),
          if (ReportLocationMapScreen.valid(data.latitude, data.longitude))
            ReportLocationPreviewAction(
              latitude: data.latitude,
              longitude: data.longitude,
              label: data.title,
            ),
          const SizedBox(height: AppSpacing.md),
          // Duration deliberately not repeated here — it's the first stat
          // in the row directly below this card.
          _LabeledValue(
            label: data.isRejected ? 'REJECTED ON' : 'RESOLVED ON',
            value: formatResolvedDate(data.resolvedDate),
          ),
        ],
      ),
    );
  }
}

class _LabeledValue extends StatelessWidget {
  const _LabeledValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: textTheme.labelSmall?.copyWith(letterSpacing: 0.96)),
        const SizedBox(height: 2),
        Text(value, style: textTheme.titleSmall),
      ],
    );
  }
}

class _StatsRow extends StatelessWidget {
  const _StatsRow({required this.data});

  final ResolvedReportItem data;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _MiniStat(
            icon: AppIcons.eta,
            label: 'DURATION',
            value: '${data.durationDays}d',
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MiniStat(
            icon: AppIcons.analytics,
            label: data.isRejected ? 'REASON' : 'SLA',
            value: data.isRejected
                ? (data.rejectionCategory?.replaceAll('_', ' ').toLowerCase() ??
                      'Not recorded')
                : '${data.slaPercent}%',
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _MiniStat(
            icon: AppIcons.camera,
            label: 'EVIDENCE',
            value: '${data.evidencePhotoCount}',
          ),
        ),
      ],
    );
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    return GlassCard(
      padding: const EdgeInsets.all(AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppIconSize.sm, color: colorScheme.onSurfaceVariant),
          const SizedBox(height: 4),
          Text(value, style: textTheme.titleMedium),
          Text(
            label,
            style: textTheme.labelSmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _EvidenceCard extends StatelessWidget {
  const _EvidenceCard({
    required this.photoCount,
    required this.photoUrls,
    required this.isRejected,
  });

  final int photoCount;
  final List<String> photoUrls;
  final bool isRejected;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isRejected ? 'Submitted Evidence' : 'Verified Evidence',
                  style: textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Text('$photoCount Photos', style: textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          if (photoUrls.isEmpty)
            Text(
              isRejected
                  ? 'No citizen evidence was attached.'
                  : 'No resolution photos were uploaded.',
              style: textTheme.bodyMedium,
            )
          else
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: AppSpacing.sm,
                mainAxisSpacing: AppSpacing.sm,
              ),
              itemCount: photoUrls.length,
              itemBuilder: (_, index) => _VerifiedThumbnail(
                key: ValueKey('municipal-resolution-evidence-$index'),
                url: photoUrls[index],
                onTap: () => EvidenceImageViewer.openGallery(
                  context,
                  photoUrls,
                  initialIndex: index,
                ),
                label: 'Open evidence photo ${index + 1}',
                verified: !isRejected,
              ),
            ),
        ],
      ),
    );
  }
}

class _VerifiedThumbnail extends StatelessWidget {
  const _VerifiedThumbnail({
    super.key,
    required this.url,
    required this.onTap,
    required this.label,
    required this.verified,
  });

  final String url;
  final VoidCallback onTap;
  final String label;
  final bool verified;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        borderRadius: AppComponentRadius.inputField,
        child: AspectRatio(
          aspectRatio: 1,
          child: Stack(
            children: [
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: AppComponentRadius.inputField,
                  child: Image.network(
                    url,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => ColoredBox(
                      color: colorScheme.surfaceContainer,
                      child: Icon(
                        AppIcons.imageUnavailable,
                        size: AppIconSize.lg,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
              if (verified)
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.success,
                      borderRadius: AppRadius.allXs,
                    ),
                    child: Text(
                      'VERIFIED',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        // White on green is 3.30:1 at caption size.
                        color: AppSemanticColors.of(
                          context,
                        ).onFillFor(AppColors.success),
                        fontWeight: AppFontWeight.semiBold,
                        fontSize: 9,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TimelineCard extends StatelessWidget {
  const _TimelineCard({required this.data});

  final ResolvedReportItem data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.isRejected ? 'Rejection Record' : 'Resolution Timeline',
            style: textTheme.titleSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 22,
                height: 22,
                margin: const EdgeInsets.only(top: 2),
                decoration: BoxDecoration(
                  color: data.status.color,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  data.status.icon,
                  size: AppIconSize.sm,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpacing.sm,
                      children: [
                        Text(
                          data.isRejected ? 'Rejected' : 'Resolved',
                          style: textTheme.titleSmall,
                        ),
                        Text(
                          '${formatResolvedDate(data.resolvedDate)} · '
                          '${data.resolvedTimeLabel}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                    Text(data.resolutionNote, style: textTheme.bodySmall),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Outcome actions
// ---------------------------------------------------------------------------

class _ActionBar extends StatelessWidget {
  const _ActionBar({required this.data, this.onArchive});

  final ResolvedReportItem data;
  final VoidCallback? onArchive;

  Future<void> _shareSummary(BuildContext context) async {
    final outcome = await PublicCaseShare.share(
      PublicCaseSummary(
        reference: data.referenceId,
        title: data.title,
        status: data.status.name,
        locality: data.locationLabel,
        resolvedAt: data.resolvedDate,
      ),
    );
    if (!context.mounted) return;
    final message = PublicCaseShare.outcomeMessage(outcome);
    if (message.isNotEmpty) {
      showAppMessage(
        context,
        message,
        tone: outcome == PublicShareOutcome.failed
            ? AppMessageTone.error
            : AppMessageTone.success,
        action: outcome == PublicShareOutcome.failed
            ? SnackBarAction(
                label: 'Copy',
                onPressed: () async {
                  final copied = await PublicCaseShare.copy(
                    PublicCaseSummary(
                      reference: data.referenceId,
                      title: data.title,
                      status: data.status.name,
                      locality: data.locationLabel,
                      resolvedAt: data.resolvedDate,
                    ),
                  );
                  if (!context.mounted) return;
                  showAppMessage(
                    context,
                    PublicCaseShare.outcomeMessage(copied),
                    tone: copied == PublicShareOutcome.failed
                        ? AppMessageTone.error
                        : AppMessageTone.success,
                  );
                },
              )
            : null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: semantic.glassBorder)),
      ),
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: OutlinedButton(
                onPressed: null,
                child: const Tooltip(
                  message: 'Archiving is not available in this release.',
                  child: Text('Archive Report'),
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          SizedBox(
            width: double.infinity,
            child: PressScale(
              child: FilledButton.icon(
                onPressed: () => _shareSummary(context),
                icon: const Icon(AppIcons.share, size: AppIconSize.sm + 2),
                label: const Text('Share Summary'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
