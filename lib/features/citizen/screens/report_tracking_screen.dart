import '../../../widgets/report_location_map_screen.dart';
import 'package:civic_voice/widgets/journey_history.dart';
import 'package:civic_voice/core/theme/app_map_style.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../utils/civic_date.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/evidence_image_viewer.dart';
import '../../../widgets/pending_coverage_notice.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../services/api_client.dart';
import '../widgets/civic_glass_card.dart';
import '../models/civic_report.dart';
import '../services/report_crud_service.dart';
import '../widgets/civic_app_chrome.dart';
import 'citizen_tab_routes.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';

class ReportTrackingScreen extends StatelessWidget {
  const ReportTrackingScreen({super.key, required this.reportId});

  static const String routeName = '/citizen/report-tracking';

  final String reportId;

  CivicReport? _findReport(List<CivicReport> reports) {
    for (final report in reports) {
      if (report.id == reportId) return report;
    }
    return null;
  }

  void _openDashboard(BuildContext context) {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openReports(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenReportsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  /// Opens Create on top of this screen, so its Back returns here.
  void _openCreateReport(BuildContext context) {
    Navigator.of(context).push(citizenCreateReportTabRoute(context));
  }

  void _openAlerts(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenAlertsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  void _openProfile(BuildContext context) {
    Navigator.of(context).pushAndRemoveUntil(
      citizenProfileTabRoute(context),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 360;
    final horizontalPadding = compact ? AppSpacing.sm : AppSpacing.md;
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

    final nav = CivicBottomNav(
      selectedIndex: 1,
      onDestinationSelected: (index) {
        if (index == 0) {
          _openDashboard(context);
        } else if (index == 1) {
          _openReports(context);
        } else if (index == 2) {
          _openCreateReport(context);
        } else if (index == 3) {
          _openAlerts(context);
        } else if (index == 4) {
          _openProfile(context);
        }
      },
    );
    return Scaffold(
      // See create_report_screen.dart's build() for why this is false and
      // paired with the keyboardVisible-guarded nav below.
      resizeToAvoidBottomInset: false,
      body: CivicNavFrame(
        nav: nav,
        child: Stack(
          children: [
            Positioned.fill(
              child: StreamBuilder<CivicReport?>(
                stream: ReportCrudService.instance.watchReport(reportId),
                initialData: _findReport(
                  ReportCrudService.instance.reports.value,
                ),
                builder: (context, snapshot) {
                  final report = snapshot.data;

                  if (report == null) {
                    return _MissingReportState(
                      horizontalPadding: horizontalPadding,
                      onReports: () => _openReports(context),
                    );
                  }

                  final chromeInset = civicContentPadding(context);

                  return ReportTrackingDetails(
                    report: report,
                    onDeleted: () => _openReports(context),
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      chromeInset.top + AppSpacing.xl,
                      horizontalPadding,
                      chromeInset.bottom + AppSpacing.xl,
                    ),
                  );
                },
              ),
            ),
            Align(
              alignment: Alignment.topCenter,
              child: CivicTopBar(
                title: 'Track Report',
                showNotifications: false,
                onBack: () => Navigator.of(context).maybePop(),
              ),
            ),
            if (!keyboardVisible)
              Align(alignment: Alignment.bottomCenter, child: nav),
          ],
        ),
      ),
    );
  }
}

/// The tracking cards for one report, as a scrollable list. The Track Report
/// screen uses it full width, and My Reports shows it beside the list on wide
/// screens.
class ReportTrackingDetails extends StatelessWidget {
  const ReportTrackingDetails({
    super.key,
    required this.report,
    this.padding = EdgeInsets.zero,
    this.onDeleted,
  });

  final CivicReport report;

  /// Called after the citizen deletes the report. Beside a list the list
  /// itself drops the report, so nothing more is needed there.
  final VoidCallback? onDeleted;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => ListView(
    padding: padding,
    children: [
      _ReportSummaryCard(report: report),
      if (report.status == ReportStatus.submitted &&
          report.hasMunicipalCoverage != true) ...[
        const SizedBox(height: AppSpacing.md),
        PendingCoverageNotice(
          coverageUnknown: report.hasMunicipalCoverage == null,
        ),
      ],
      if (report.combinedInto != null) ...[
        const SizedBox(height: AppSpacing.md),
        _CombinedNotice(original: report.combinedInto!),
        ReportHistoryCard(
          key: const ValueKey('combined-original-history'),
          reportId: report.combinedInto!.id,
          reloadKey: report.combinedInto!.status,
        ),
      ],
      if (report.combinedInto == null) ...[
        const SizedBox(height: AppSpacing.md),
        _CurrentStatusCard(report: report),
      ],
      if (report.status == ReportStatus.inProgress &&
          report.sendBackReason?.trim().isNotEmpty == true) ...[
        const SizedBox(height: AppSpacing.md),
        _SentBackNotice(reason: report.sendBackReason!.trim()),
      ],
      if (report.status == ReportStatus.submitted &&
          report.combinedInto == null) ...[
        const SizedBox(height: AppSpacing.md),
        _SubmittedReportActions(
          key: ValueKey('${report.id}:${report.title}:${report.description}'),
          report: report,
          onDeleted: onDeleted ?? () {},
        ),
      ],
      const SizedBox(height: AppSpacing.md),
      _TrackingProgress(report: report),
      ReportHistoryCard(reportId: report.id, reloadKey: report.status),
      const SizedBox(height: AppSpacing.lg),
      _LatestUpdateCard(report: report),
      const SizedBox(height: AppSpacing.lg),
      _TrackingDetails(report: report),
      const SizedBox(height: AppSpacing.lg),
      _TrackingLocation(report: report),
    ],
  );
}

double _statusProgress(ReportStatus status) {
  return status.progressPercent / 100;
}

class _ReportSummaryCard extends StatelessWidget {
  const _ReportSummaryCard({required this.report});

  final CivicReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return CivicGlassCard(
      borderRadius: AppRadius.allLg,
      backgroundColor: theme.colorScheme.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: AppRadius.allMd,
            ),
            child: Icon(
              AppIcons.report,
              color: AppSemanticColors.of(context).actionText,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  report.referenceNumber,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.secondary,
                    fontWeight: AppFontWeight.semiBold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  report.location,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          _SmallStatusPill(
            status: report.status,
            label: report.statusLabel,
            combined: report.isCombined,
          ),
        ],
      ),
    );
  }
}

class _CurrentStatusCard extends StatelessWidget {
  const _CurrentStatusCard({required this.report});

  final CivicReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = report.status.color;
    final progress = _statusProgress(report.status);
    final percent = (progress * 100).round();

    return CivicGlassCard(
      borderRadius: AppRadius.allLg,
      backgroundColor: theme.colorScheme.surface,
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'CURRENT STATUS',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.secondary,
              fontWeight: AppFontWeight.bold,
              letterSpacing: 0,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  report.status.icon,
                  size: AppIconSize.sm,
                  color: color,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  report.statusLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: AppFontWeight.bold,
                  ),
                ),
              ),
              Text(
                '$percent%',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: AppSemanticColors.of(context).actionText,
                  fontWeight: AppFontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: AppRadius.allXl,
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.primary.withValues(alpha: 0.1),
              valueColor: const AlwaysStoppedAnimation<Color>(
                AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Lets the citizen change or remove a report while nobody has started
/// reviewing it. The server owns the rule and answers 409 once review starts.
class _SubmittedReportActions extends StatefulWidget {
  const _SubmittedReportActions({
    super.key,
    required this.report,
    required this.onDeleted,
  });

  final CivicReport report;
  final VoidCallback onDeleted;

  @override
  State<_SubmittedReportActions> createState() =>
      _SubmittedReportActionsState();
}

class _SubmittedReportActionsState extends State<_SubmittedReportActions> {
  static const _lockedMessage =
      'An officer has started reviewing this report, so it can no longer be changed.';

  late final TextEditingController _title = TextEditingController(
    text: widget.report.title,
  );
  late final TextEditingController _description = TextEditingController(
    text: widget.report.description,
  );
  bool _editing = false;
  bool _busy = false;
  String? _error;

  bool get _dirty =>
      _title.text.trim() != widget.report.title.trim() ||
      _description.text.trim() != widget.report.description.trim();

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  String _messageFor(Object error) {
    if (error is ApiException && error.statusCode == 409) return _lockedMessage;
    return 'That did not go through. Check your connection and try again.';
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    final description = _description.text.trim();
    if (title.length < 3 || title.length > 120) {
      setState(() => _error = 'Use a title of 3 to 120 characters.');
      return;
    }
    if (description.length > 2000) {
      setState(() => _error = 'Keep the description under 2000 characters.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ReportCrudService.instance.updateReport(
        widget.report.id,
        widget.report.copyWith(title: title, description: description),
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _editing = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageFor(error);
      });
    }
  }

  Future<void> _delete() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete this report?',
      message: "It will be removed with its photos and can't be restored.",
      confirmLabel: 'Delete report',
      destructive: true,
      icon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ReportCrudService.instance.deleteReport(widget.report.id);
      if (!mounted) return;
      widget.onDeleted();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _messageFor(error);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CivicGlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Change this report', style: theme.textTheme.titleMedium),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'You can edit or delete it until an officer starts reviewing it.',
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: AppSpacing.md),
          if (_editing) ...[
            TextField(
              key: const ValueKey('citizen-edit-title'),
              controller: _title,
              onChanged: (_) => setState(() {}),
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            TextField(
              key: const ValueKey('citizen-edit-description'),
              controller: _description,
              onChanged: (_) => setState(() {}),
              maxLength: 2000,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
          ],
          if (_error != null) ...[
            Text(
              _error!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
          ],
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: _editing
                ? [
                    PressScale(
                      child: FilledButton(
                        onPressed: _busy || !_dirty ? null : _save,
                        child: Text(_busy ? 'Saving…' : 'Save changes'),
                      ),
                    ),
                    PressScale(
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _editing = false;
                                _error = null;
                              }),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ]
                : [
                    PressScale(
                      child: OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _editing = true),
                        icon: const Icon(Icons.edit_outlined),
                        label: const Text('Edit report'),
                      ),
                    ),
                    PressScale(
                      child: TextButton.icon(
                        onPressed: _busy ? null : _delete,
                        style: TextButton.styleFrom(
                          foregroundColor: theme.colorScheme.error,
                        ),
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Delete report'),
                      ),
                    ),
                  ],
          ),
        ],
      ),
    );
  }
}

class _TrackingProgress extends StatelessWidget {
  const _TrackingProgress({required this.report});

  final CivicReport report;

  static const List<ReportStatus> _steps = [
    ReportStatus.submitted,
    ReportStatus.underReview,
    ReportStatus.assigned,
    ReportStatus.inProgress,
    ReportStatus.pendingApproval,
    ReportStatus.resolved,
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // A combined report shows the original it follows instead (above).
    if (report.isCombined) return const SizedBox.shrink();
    if (report.status == ReportStatus.rejected) {
      return CivicGlassCard(
        borderRadius: AppRadius.allLg,
        backgroundColor: theme.colorScheme.surface,
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              ReportStatus.rejected.icon,
              color: ReportStatus.rejected.color,
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Report rejected',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: AppFontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    report.rejectionReason?.trim().isNotEmpty == true
                        ? 'Reason: ${report.rejectionReason}'
                        : 'This report was reviewed and could not be accepted. '
                              'No further updates will follow.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final currentIndex = _steps.indexOf(report.status);

    return CivicGlassCard(
      borderRadius: AppRadius.allLg,
      backgroundColor: theme.colorScheme.surface,
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Service progress timeline',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: AppFontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          for (var index = 0; index < _steps.length; index++)
            _TimelineStep(
              status: _steps[index],
              complete: index <= currentIndex,
              active: index == currentIndex,
              isLast: index == _steps.length - 1,
              report: report,
            ),
        ],
      ),
    );
  }
}

class _TimelineStep extends StatelessWidget {
  const _TimelineStep({
    required this.status,
    required this.complete,
    required this.active,
    required this.isLast,
    required this.report,
  });

  final ReportStatus status;
  final bool complete;
  final bool active;
  final bool isLast;
  final CivicReport report;

  String get _title {
    return switch (status) {
      ReportStatus.submitted => 'Report submitted',
      ReportStatus.underReview => 'Under review',
      ReportStatus.assigned => 'Assigned',
      ReportStatus.inProgress => 'In progress',
      ReportStatus.pendingApproval => 'Awaiting Confirmation',
      ReportStatus.resolved => 'Resolved',
      ReportStatus.rejected => 'Rejected',
    };
  }

  String get _message {
    return switch (status) {
      ReportStatus.submitted =>
        'Reference ${report.referenceNumber} was received by CivicVoice.',
      ReportStatus.underReview =>
        'A municipal officer is reviewing the report details and evidence.',
      ReportStatus.assigned => 'Field team assignment created for repair work.',
      ReportStatus.inProgress =>
        'The assigned team is actively working on this report.',
      ReportStatus.pendingApproval =>
        'The team finished the work and submitted it. A municipal officer is '
            'confirming it before the report closes.',
      ReportStatus.resolved =>
        'The repair is complete and the report is closed.',
      ReportStatus.rejected =>
        'This report was reviewed and not accepted for action.',
    };
  }

  String get _time {
    if (!complete) return 'Not started';
    final date = switch (status) {
      ReportStatus.submitted => report.submittedAt,
      ReportStatus.underReview => report.reviewedAt,
      ReportStatus.assigned => report.assignedAt,
      ReportStatus.inProgress => report.startedAt,
      ReportStatus.pendingApproval => report.completionSubmittedAt,
      ReportStatus.resolved => report.approvedAt,
      ReportStatus.rejected => report.rejectedAt,
    };
    return formatCivicTimestamp(date, fallback: 'Time not recorded');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = status.color;
    final mutedColor = theme.colorScheme.outline;
    final dotColor = complete ? color : mutedColor;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: dotColor.withValues(alpha: complete ? 0.12 : 0.08),
                  shape: BoxShape.circle,
                  border: Border.all(color: dotColor, width: 2),
                ),
                child: Icon(status.icon, size: AppIconSize.sm, color: dotColor),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 3),
                    color: dotColor.withValues(alpha: complete ? 0.28 : 0.16),
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Opacity(
              opacity: complete ? 1 : 0.48,
              child: Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            _title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: AppFontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        _SmallStatusPill(status: status, label: status.label),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _message,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _time,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.secondary,
                        fontWeight: AppFontWeight.semiBold,
                      ),
                    ),
                    if (status == ReportStatus.inProgress &&
                        complete &&
                        report.progressNotes?.isNotEmpty == true) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        report.progressNotes!,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LatestUpdateCard extends StatelessWidget {
  const _LatestUpdateCard({required this.report});

  final CivicReport report;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final updateText = switch (report.status) {
      ReportStatus.submitted =>
        'Your report was received and is waiting for review.',
      ReportStatus.underReview =>
        'The report details are being verified by the civic team.',
      ReportStatus.assigned =>
        'Your report was assigned to the responsible maintenance team.',
      ReportStatus.inProgress =>
        'Public Works started repair work for this report.',
      ReportStatus.pendingApproval =>
        'Repair work is complete and awaiting municipal confirmation.',
      ReportStatus.resolved => 'The report has been resolved and closed.',
      ReportStatus.rejected when report.isCombined =>
        'An officer found this is the same issue as another report. You get its updates.',
      ReportStatus.rejected =>
        report.rejectionReason?.trim().isNotEmpty == true
            ? 'Rejected: ${report.rejectionReason}'
            : 'This report was reviewed and could not be accepted.',
    };

    return CivicGlassCard(
      borderRadius: AppRadius.allXl,
      backgroundColor: theme.colorScheme.surface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: AppIconSize.xl,
            height: AppIconSize.xl,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: AppRadius.allLg,
            ),
            child: Icon(
              AppIcons.refresh,
              color: AppSemanticColors.of(context).actionText,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Latest update',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  updateText,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.secondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  report.timeLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.secondary,
                    fontWeight: AppFontWeight.semiBold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TrackingDetails extends StatelessWidget {
  const _TrackingDetails({required this.report});

  final CivicReport report;

  @override
  Widget build(BuildContext context) {
    return CivicGlassCard(
      borderRadius: AppRadius.allXl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Report details',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: AppFontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.md),
          _DetailRow(label: 'Category', value: report.category),
          const SizedBox(height: AppSpacing.sm),
          _DetailRow(label: 'Community', value: report.community),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Evidence (${report.photoPaths.length})',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: AppFontWeight.semiBold,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (report.photoPaths.isEmpty)
            Text(
              'No photos attached.',
              style: Theme.of(context).textTheme.bodySmall,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth < 340 ? 2 : 3;
                final gap = AppSpacing.sm * (columns - 1);
                final itemWidth = (constraints.maxWidth - gap) / columns;

                return Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (final path in report.photoPaths)
                      SizedBox(
                        width: itemWidth,
                        child: AspectRatio(
                          aspectRatio: 1,
                          child: ClipRRect(
                            borderRadius: AppRadius.allLg,
                            child: InkWell(
                              key: ValueKey('evidence-photo-$path'),
                              onTap: () => EvidenceImageViewer.openGallery(
                                context,
                                report.photoPaths,
                                initialIndex: report.photoPaths.indexOf(path),
                              ),
                              child: path.startsWith('http')
                                  ? Image.network(
                                      path,
                                      fit: BoxFit.cover,
                                      errorBuilder: _evidenceError,
                                    )
                                  : Image.file(
                                      File(path),
                                      fit: BoxFit.cover,
                                      errorBuilder: _evidenceError,
                                    ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          if (report.description.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            Text(
              report.description,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ],
      ),
    );
  }
}

Widget _evidenceError(
  BuildContext context,
  Object error,
  StackTrace? stackTrace,
) => ColoredBox(
  color: Theme.of(context).colorScheme.surfaceContainerLow,
  child: const Center(child: Icon(AppIcons.imageUnavailable)),
);

class _TrackingLocation extends StatelessWidget {
  const _TrackingLocation({required this.report});

  final CivicReport report;

  @override
  Widget build(BuildContext context) {
    final hasCoordinates = report.latitude != null && report.longitude != null;

    return CivicGlassCard(
      borderRadius: AppRadius.allXl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Location',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: AppFontWeight.bold),
          ),
          const SizedBox(height: AppSpacing.md),
          ClipRRect(
            borderRadius: AppRadius.allLg,
            child: SizedBox(
              height: 160,
              child: hasCoordinates
                  ? GoogleMap(
                      style: AppMapStyle.of(context),
                      initialCameraPosition: CameraPosition(
                        target: LatLng(report.latitude!, report.longitude!),
                        zoom: 15,
                      ),
                      markers: {
                        Marker(
                          markerId: MarkerId(report.id),
                          position: LatLng(report.latitude!, report.longitude!),
                        ),
                      },
                      zoomControlsEnabled: false,
                      myLocationButtonEnabled: false,
                    )
                  : Container(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      alignment: Alignment.center,
                      child: Icon(
                        AppIcons.pinned,
                        color: AppSemanticColors.of(context).actionText,
                        size: AppIconSize.lg,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          _InfoLine(icon: AppIcons.location, label: report.location),
          ReportLocationPreviewAction(
            latitude: report.latitude,
            longitude: report.longitude,
            label: report.location,
          ),
        ],
      ),
    );
  }
}

class _SmallStatusPill extends StatelessWidget {
  const _SmallStatusPill({
    required this.status,
    required this.label,
    this.combined = false,
  });

  final ReportStatus status;
  final String label;

  /// A combined report is closed as a duplicate, not rejected: neutral tone.
  final bool combined;

  @override
  Widget build(BuildContext context) {
    final color = combined
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : status.color;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: AppRadius.allXl,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: AppFontWeight.bold,
        ),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(
          icon,
          size: AppIconSize.sm,
          color: AppSemanticColors.of(context).actionText,
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: Text(
            label.isEmpty ? 'Not provided' : label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      children: [
        Expanded(child: Text(label, style: theme.textTheme.labelMedium)),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(
            value.isEmpty ? 'Not provided' : value,
            textAlign: TextAlign.end,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: AppFontWeight.semiBold,
            ),
          ),
        ),
      ],
    );
  }
}

class _MissingReportState extends StatelessWidget {
  const _MissingReportState({
    required this.horizontalPadding,
    required this.onReports,
  });

  final double horizontalPadding;
  final VoidCallback onReports;

  @override
  Widget build(BuildContext context) {
    final chromeInset = civicContentPadding(context);
    return ListView(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        chromeInset.top + AppSpacing.xl,
        horizontalPadding,
        chromeInset.bottom + AppSpacing.xl,
      ),
      children: [
        CivicGlassCard(
          borderRadius: AppRadius.allXl,
          child: Column(
            children: [
              Icon(
                AppIcons.empty,
                color: AppSemanticColors.of(context).actionText,
                size: AppIconSize.xl,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Report not found',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'This report is not available in local CRUD yet.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: AppSpacing.lg),
              SizedBox(
                width: double.infinity,
                child: PressScale(
                  child: FilledButton(
                    onPressed: onReports,
                    child: const Text('Back to Reports'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The original a combined report now follows (API #20): its reference,
/// status and progress. Nothing about who filed it.
class _CombinedNotice extends StatelessWidget {
  const _CombinedNotice({required this.original});

  final CombinedOriginal original;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final progress = original.progressPercent;
    return CivicGlassCard(
      key: const ValueKey('citizen-combined-notice'),
      borderRadius: AppRadius.allLg,
      backgroundColor: theme.colorScheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Combined with ${original.referenceNumber}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: AppFontWeight.bold,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            'An officer found this is the same issue as '
            '${original.referenceNumber}. You get its updates from now on.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: AppSpacing.sm),
          Row(
            children: [
              Icon(
                original.status.icon,
                color: original.status.color,
                size: 20,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  original.status.label,
                  style: theme.textTheme.titleSmall,
                ),
              ),
              if (progress != null)
                Text('$progress%', style: theme.textTheme.titleSmall),
            ],
          ),
          if (progress != null) ...[
            const SizedBox(height: AppSpacing.xs),
            LinearProgressIndicator(value: progress / 100),
          ],
        ],
      ),
    );
  }
}

/// Shown while a completion the officer sent back is being redone, so the
/// reporter knows why the report went from "awaiting confirmation" back to
/// "in progress". Same wording as the web tracking page.
class _SentBackNotice extends StatelessWidget {
  const _SentBackNotice({required this.reason});

  final String reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    return CivicGlassCard(
      key: const ValueKey('citizen-sent-back-notice'),
      borderRadius: AppRadius.allLg,
      backgroundColor: theme.colorScheme.surface,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(AppIcons.statusSentBack, color: semantic.warningText),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Sent back to the team',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: AppFontWeight.bold,
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'The officer checked the finished work and asked the team '
                  'to do more before closing this report.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Reason: $reason',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
