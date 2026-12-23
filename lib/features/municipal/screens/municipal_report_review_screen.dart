import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/report_status.dart';
import '../../../utils/report_steps.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_rows.dart';
import '../models/incoming_report.dart';
import '../services/municipal_report_directory.dart';
import '../widgets/duplicate_suggestions_panel.dart';
import '../widgets/municipal_record.dart';
import '../widgets/reject_report_sheet.dart';

enum MunicipalReportReviewViewState {
  loading,
  loaded,
  noEvidence,
  offline,
  error,
  permissionDenied,
  rejected,
}

/// A report before a team has it (Figma 46:3). The officer starts the review,
/// then rejects it here or goes on to the checks.
class MunicipalReportReviewScreen extends StatefulWidget {
  const MunicipalReportReviewScreen({
    super.key,
    this.referenceId = 'REQ-8421',
    this.status = ReportStatus.submitted,
    this.initialState = MunicipalReportReviewViewState.loaded,
    this.onBack,
    this.onBackToInbox,
    this.onOpenVerification,
  });

  final String referenceId;
  final ReportStatus status;
  final MunicipalReportReviewViewState initialState;
  final VoidCallback? onBack;
  final VoidCallback? onBackToInbox;

  /// Opens the checklist.
  final VoidCallback? onOpenVerification;

  @override
  State<MunicipalReportReviewScreen> createState() =>
      _MunicipalReportReviewScreenState();
}

class _MunicipalReportReviewScreenState
    extends State<MunicipalReportReviewScreen>
    with MunicipalRecord<MunicipalReportReviewScreen> {
  late MunicipalReportReviewViewState _state = widget.initialState;
  bool _busy = false;
  String? _error;
  RejectDecision? _decision;

  @override
  String get referenceId => widget.referenceId;
  @override
  ReportStatus get openedStatus => widget.status;

  /// Claims the report for this officer. Only when they press Start review,
  /// never on open.
  Future<void> _startReview() async {
    if (_busy) return;
    setState(() => _busy = true);
    String? failure;
    try {
      await MunicipalReportDirectory.instance.claimReviewOnServer(referenceId);
    } catch (error) {
      // Someone else may have started it: then the page says who.
      try {
        await MunicipalReportDirectory.instance.refresh();
      } catch (_) {}
      if (!report.hasReviewer) {
        failure = refusedMessage(error) ?? ReportNotSavedCard.unconfirmed;
      }
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = failure;
    });
  }

  Future<void> _reject() async {
    final decision = await showRejectReportSheet(context, initial: _decision);
    if (!mounted || decision == null || _busy) return;
    setState(() {
      _decision = decision;
      _busy = true;
    });
    try {
      await MunicipalReportDirectory.instance.rejectOnServer(
        referenceId,
        decision.reason,
        decision.category,
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _state = MunicipalReportReviewViewState.rejected;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = refusedMessage(error) ?? ReportNotSavedCard.unconfirmed;
      });
    }
  }

  Future<void> _reload() async {
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (!mounted) return;
      setState(() {
        _error = null;
        _state =
            MunicipalReportDirectory.instance.byReferenceId(referenceId) == null
            ? MunicipalReportReviewViewState.error
            : MunicipalReportReviewViewState.loaded;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _state = MunicipalReportReviewViewState.error);
      }
    }
  }

  List<ReportAction> get _actions {
    final pending =
        report.status == ReportStatus.submitted ||
        report.status == ReportStatus.underReview;
    if (!pending || !report.canCurrentOfficerReview) return const [];
    final enabled =
        !_busy &&
        _error == null &&
        _state != MunicipalReportReviewViewState.offline;
    if (live && !report.hasReviewer) {
      return [
        ReportAction(
          'Start review',
          busy: _busy,
          busyLabel: 'Starting review',
          onPressed: enabled ? _startReview : null,
        ),
      ];
    }
    return [
      ReportAction(
        'Reject',
        style: ReportActionStyle.destructive,
        busy: _busy,
        busyLabel: 'Rejecting report',
        onPressed: enabled ? _reject : null,
      ),
      ReportAction(
        'Verify report',
        onPressed: enabled ? () => widget.onOpenVerification?.call() : null,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final wide =
        MediaQuery.sizeOf(context).width >=
        ReportDetail.breakpoint + 2 * AppSpacing.xl;
    final head = ReportHead.of(report);
    final photos = _state == MunicipalReportReviewViewState.noEvidence
        ? const <String>[]
        : report.photoUrls;
    final open =
        report.status == ReportStatus.submitted ||
        report.status == ReportStatus.underReview;
    return ReportPage(
      title: 'Report $referenceId',
      onBack: widget.onBack,
      state: switch (_state) {
        MunicipalReportReviewViewState.loading => const GhanaLoadingIndicator(),
        MunicipalReportReviewViewState.error => ReportStateView.failed(
          onRetry: _reload,
        ),
        MunicipalReportReviewViewState.permissionDenied =>
          ReportStateView.denied(onLeave: widget.onBackToInbox),
        MunicipalReportReviewViewState.rejected => ReportRejected(
          referenceId: referenceId,
          onLeave: widget.onBackToInbox,
        ),
        _ => null,
      },
      main: [
        if (_state == MunicipalReportReviewViewState.offline)
          const ReportOfflineNotice(),
        if (_error != null)
          ReportNotSavedCard(message: _error!, onReload: _reload),
        // On a phone what the report is comes first.
        if (!wide) head,
        if (report.combinedInto != null)
          PaneCard(
            icon: AppIcons.report,
            title: 'Combined with ${report.combinedInto}',
            children: [
              Text(
                'Its reporter follows that report.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
        // These two can turn out empty, so they bring their own gap.
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CitizenCard.full(report),
            if (report.hasReviewer) ...[
              const SizedBox(height: AppSpacing.md),
              _Ownership(report: report),
            ],
            if (live && open)
              DuplicateSuggestionsPanel(
                reportId: report.apiId!,
                canAct:
                    report.status == ReportStatus.underReview &&
                    report.canCurrentOfficerReview,
                onCombined: _reload,
                wrap: (child) => Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.md),
                  child: PaneCard(
                    icon: AppIcons.copy,
                    title: 'Possible duplicates',
                    info:
                        'Nearby reports that may be the same issue. Nothing '
                        'is combined unless you choose it.',
                    children: [child],
                  ),
                ),
              ),
          ],
        ),
        if (wide) head,
        ReportConfidenceCard(report.confidence),
      ],
      side: [
        ReportPhotosCard(photos, title: 'Evidence'),
        ReportPlaceCard(
          place: report.locationLabel,
          latitude: report.latitude,
          longitude: report.longitude,
        ),
        ReportJourney(
          steps: reportSteps(status: report.status, times: report.stageTimes),
          historyId: report.apiId,
          reloadKey: report.updatedAt,
        ),
      ],
      actions: _actions,
    );
  }
}

/// Who is reviewing it.
class _Ownership extends StatelessWidget {
  const _Ownership({required this.report});

  final IncomingReportItem report;

  @override
  Widget build(BuildContext context) {
    final since = report.reviewedAt;
    return PaneCard(
      icon: AppIcons.municipalOfficer,
      title: 'Review ownership',
      children: [
        Text(
          report.reviewedByCurrentUser
              ? 'You are reviewing this report.'
              : '${report.reviewerName ?? 'Another officer'} is reviewing this '
                    'report. You can view it.',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        if (since != null) PaneFacts(['Since ${civicMomentWord(since)}']),
      ],
    );
  }
}
