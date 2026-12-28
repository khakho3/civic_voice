import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/report_status.dart';
import '../../../utils/report_steps.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_rows.dart';
import '../models/incoming_report.dart';
import '../models/resolved_report.dart';
import '../models/verification_data.dart';
import '../services/share_report.dart';
import '../widgets/duplicate_suggestions_panel.dart';

enum MunicipalResolutionDetailsViewState { loading, loaded }

/// A closed report (Figma 59:886): how it ended comes before how it got there.
class MunicipalResolutionDetailsScreen extends StatelessWidget {
  const MunicipalResolutionDetailsScreen({
    super.key,
    this.initialState = MunicipalResolutionDetailsViewState.loaded,
    this.onBack,
    this.onBackToClosed,
    this.data,
    this.onReopened,
  });

  final MunicipalResolutionDetailsViewState initialState;
  final VoidCallback? onBack;

  /// To the list of closed reports, wherever this one was opened from.
  final VoidCallback? onBackToClosed;

  /// The report was combined by mistake and is back in review.
  final Future<void> Function()? onReopened;

  /// Null shows a sample.
  final ResolvedReportItem? data;

  /// The preview's closed reports are short, so the rest is made up.
  static IncomingReportItem _sample(
    ResolvedReportItem item,
  ) => IncomingReportItem(
    referenceId: item.referenceId,
    title: item.title,
    description: item.description,
    locationLabel: item.locationLabel,
    category: ReportCategory.infrastructure,
    status: item.status,
    timeAgo: '',
    teamName: item.teamName,
    createdAt: item.resolvedDate.subtract(Duration(days: item.durationDays)),
    approvedAt: item.isRejected ? null : item.resolvedDate,
    rejectedAt: item.isRejected ? item.resolvedDate : null,
    resolutionNotes: item.isRejected ? null : item.resolutionNote,
    rejectionReason: item.isRejected ? item.resolutionNote : null,
    rejectionCategory: item.rejectionCategory,
    resolutionPhotoUrls: item.isRejected ? const [] : item.evidencePhotoUrls,
    photoUrls: item.isRejected ? item.evidencePhotoUrls : const [],
    latitude: item.latitude,
    longitude: item.longitude,
  );

  /// "took 2.5 days", from when it was reported to when it was closed.
  static String? duration(DateTime? from, DateTime? to) {
    if (from == null || to == null || to.isBefore(from)) return null;
    final days = (to.difference(from).inMinutes / (24 * 60) * 10).round() / 10;
    if (days == 1) return 'took 1 day';
    return 'took ${days == days.roundToDouble() ? days.round() : days} days';
  }

  static String? _category(String? value) {
    for (final reason in QuickRejectionReason.values) {
      if (reason.apiValue == value) return reason.label;
    }
    return value == null
        ? null
        : sentenceStart(value.replaceAll('_', ' ').toLowerCase());
  }

  @override
  Widget build(BuildContext context) {
    final item = data ?? ResolvedReportItem.mock().first;
    final report = item.report ?? _sample(item);
    final rejected = report.status == ReportStatus.rejected;
    final closedAt = rejected ? report.rejectedAt : report.approvedAt;
    final closed = closedAt == null
        ? 'Closing time not recorded'
        : '${rejected ? 'Rejected' : 'Closed'} ${civicMomentWord(closedAt)}';
    final photos = splitCompletionPhotos(
      report.resolutionPhotoUrls,
      report.sendBackCount,
      report.lastCompletionPhotoCount,
    );
    return ReportPage(
      title: 'Report ${report.referenceId}',
      onBack: onBack,
      state: initialState == MunicipalResolutionDetailsViewState.loading
          ? const GhanaLoadingIndicator()
          : null,
      main: [
        ReportHead.of(report),
        if (report.apiId != null && report.duplicateOfId != null)
          CombinedNotice(
            reportId: report.apiId!,
            reference: report.combinedInto,
            combinedAt: report.combinedAt,
            onUndone: onReopened,
          ),
        if (rejected)
          PaneCard(
            icon: AppIcons.statusRejected,
            title: 'Why it was rejected',
            children: [
              PaneLead(
                recordedText(report.rejectionReason) ??
                    'No reason was recorded.',
              ),
              PaneFacts([_category(report.rejectionCategory), closed]),
            ],
          )
        else
          FinishedWorkCard(
            title: 'Resolution',
            notes: report.resolutionNotes,
            before: report.photoUrls.firstOrNull,
            photos: photos.current,
            detail: [
              ?recordedText(report.teamName),
              closed,
              ?duration(report.createdAt, report.approvedAt),
            ].join(' · '),
          ),
        if (ReportTeamCard.show(report.teamName, report.maintenanceContactName))
          ReportTeamCard(
            team: report.teamName,
            person: report.maintenanceContactName,
            phone: report.maintenanceContactPhone,
          ),
        ReportJourney(
          steps: reportSteps(status: report.status, times: report.stageTimes),
          historyId: report.apiId,
          reloadKey: report.updatedAt,
        ),
      ],
      side: [
        ReportPhotosCard(report.photoUrls),
        ReportPlaceCard(
          place: report.locationLabel,
          latitude: report.latitude,
          longitude: report.longitude,
        ),
        if (photos.earlier.isNotEmpty)
          FinishedWorkCard(title: 'Earlier submission', photos: photos.earlier),
      ],
      actions: [
        // A rejected report has nothing to show, and one rejected as false
        // has no public page.
        if (!rejected)
          ReportAction(
            'Share',
            style: ReportActionStyle.secondary,
            onPressed: () => shareReport(context, report),
          ),
        ReportAction(
          'Back to closed reports',
          flex: 2,
          onPressed: onBackToClosed,
        ),
      ],
    );
  }
}
