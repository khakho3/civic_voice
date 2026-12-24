import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/report_status.dart';
import '../models/incoming_report.dart';
import '../services/municipal_report_directory.dart';
import '../../../utils/civic_date.dart';
import '../../../utils/report_confidence.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/report_rows.dart';
import '../widgets/municipal_report_row.dart';
import '../widgets/municipal_scaffold.dart';
import '../../../widgets/app_state_message.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/service_problem_view.dart';

/// MUN-002 — Incoming Reports (Figma section "02 - Incoming Messages").
///
/// Approved states: Default, Empty, Offline, No-Results, Permission,
/// Loading, Error — no Success/Disabled, matching MUN-001's reasoning (a
/// read-only list has no completable action to confirm).
///
/// Default/Empty/No-Results/Loading share one page shell (search, category
/// chips) and only swap the list area — Error/Offline/Permission replace
/// the whole body in a bordered card, confirmed against this screen's
/// approved frames (unlike MUN-001, which was flat/unbordered before being
/// retrofitted to match this same pattern). The screen title itself lives
/// in [MunicipalScaffold]'s header, not in this body content.
enum MunicipalInboxViewState {
  loading,
  loaded,
  empty,
  noResults,
  error,
  offline,
  permissionDenied,
}

class MunicipalInboxScreen extends StatefulWidget {
  const MunicipalInboxScreen({
    super.key,
    this.initialState = MunicipalInboxViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToActiveReports,
    this.onNavigateToResolvedReports,
    this.onProfileTap,
    this.onNotificationsTap,
    this.onReportTap,
  });

  /// Testing hook: defaults to the normal loaded view. Pass a different
  /// value to preview another approved state until this screen is wired to
  /// a live Cloud Firestore stream (Issue 03 dependency).
  final MunicipalInboxViewState initialState;

  /// Wired by the app shell so the bottom nav can actually switch screens
  /// now that both MUN-001 and MUN-002 exist.
  final VoidCallback? onNavigateToDashboard;

  /// Wired by the app shell so the bottom nav's "Active" tab can switch to
  /// MUN-006 Active Reports, now that it exists.
  final VoidCallback? onNavigateToActiveReports;

  /// Wired by the app shell so the bottom nav's "Resolved" tab can switch
  /// to MUN-008 Resolved Reports, now that it exists.
  final VoidCallback? onNavigateToResolvedReports;

  /// Opens MUN-009 Municipal Profile — wired to the header's profile
  /// avatar, now that it exists.
  final VoidCallback? onProfileTap;

  /// Opens Municipal Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Wired by the app shell to navigate to MUN-003 Report Review.
  final ValueChanged<IncomingReportItem>? onReportTap;

  @override
  State<MunicipalInboxScreen> createState() => _MunicipalInboxScreenState();
}

class _MunicipalInboxScreenState extends State<MunicipalInboxScreen> {
  late MunicipalInboxViewState _state = widget.initialState;
  String _query = '';
  ReportCategory? _selectedCategory;
  // Only new/reviewed-but-unassigned reports belong in the Inbox — once a
  // team is assigned, a report only shows on Active Reports (see
  // MunicipalReportDirectory.assignTeam).
  static List<IncomingReportItem> _inboxReportsFromDirectory() =>
      MunicipalReportDirectory.instance.reports.value
          .where(
            (r) =>
                r.status == ReportStatus.submitted ||
                r.status == ReportStatus.underReview,
          )
          .toList();

  late List<IncomingReportItem> _reports =
      widget.initialState == MunicipalInboxViewState.empty
      ? const []
      : _inboxReportsFromDirectory();

  @override
  void initState() {
    super.initState();
    MunicipalReportDirectory.instance.reports.addListener(_directoryChanged);
    MunicipalReportDirectory.instance.loading.addListener(_directoryChanged);
    if (widget.initialState == MunicipalInboxViewState.noResults) {
      // Deliberately matches nothing in the mock dataset, exactly like the
      // approved No-Results reference frame.
      _query = 'Pothole on Main St';
    }
  }

  void _directoryChanged() {
    if (mounted) setState(() => _reports = _inboxReportsFromDirectory());
  }

  @override
  void dispose() {
    MunicipalReportDirectory.instance.reports.removeListener(_directoryChanged);
    MunicipalReportDirectory.instance.loading.removeListener(_directoryChanged);
    super.dispose();
  }

  /// The categories in use, in the usual order.
  List<ReportCategory> get _categories => [
    for (final category in ReportCategory.values)
      if (_reports.any((report) => report.category == category)) category,
  ];

  List<IncomingReportItem> _found(String query) {
    final term = query.trim().toLowerCase();
    return [
      for (final report in _reports)
        if ((_selectedCategory == null ||
                report.category == _selectedCategory) &&
            '${report.title} ${report.referenceId} ${report.description} ${report.locationLabel}'
                .toLowerCase()
                .contains(term))
          report,
    ];
  }

  IncomingReportItem? _byId(String id) =>
      _reports.where((report) => report.referenceId == id).firstOrNull;

  void _open(String id) {
    final report = _byId(id);
    if (report != null) widget.onReportTap?.call(report);
  }

  void _clearFilters() => setState(() {
    _query = '';
    _selectedCategory = null;
  });

  Future<void> _retry() async {
    // Keep the retry view in place; its action owns busy feedback.
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (mounted) {
        setState(() {
          _reports = _inboxReportsFromDirectory();
          _state = MunicipalInboxViewState.loaded;
        });
      }
    } catch (_) {
      // The page itself says when nothing could be loaded.
    }
  }

  /// Pull-to-refresh's silent counterpart to [_retry] — re-fetches and
  /// updates the list in place without dropping into the full-screen
  /// loading state, since GhanaRefreshIndicator's own bar is already the
  /// loading affordance here; a network failure just leaves the list as it
  /// was (GhanaRefreshIndicator swallows the exception itself).
  Future<void> _pullToRefresh() async {
    await MunicipalReportDirectory.instance.refresh();
    if (mounted) setState(() => _reports = _inboxReportsFromDirectory());
  }

  @override
  Widget build(BuildContext context) {
    final chrome = MunicipalScaffold.contentPadding(context);
    final loading = Padding(
      padding: chrome,
      child: const GhanaLoadingIndicator(label: 'Loading reports…'),
    );
    final failed = Padding(
      padding: MunicipalScaffold.contentPadding(context),
      child: LoadFailedMessage(
        title: 'Unable to load reports',
        message: 'Refresh the inbox or try again in a few minutes.',
        onRetry: _retry,
        bordered: true,
      ),
    );
    return MunicipalScaffold(
      selectedTab: MunicipalTab.inbox,
      onNotificationsTap: widget.onNotificationsTap,
      onProfileTap: widget.onProfileTap,
      onTabSelected: (tab) {
        if (tab == MunicipalTab.dashboard) widget.onNavigateToDashboard?.call();
        if (tab == MunicipalTab.active) {
          widget.onNavigateToActiveReports?.call();
        }
        if (tab == MunicipalTab.resolved) {
          widget.onNavigateToResolvedReports?.call();
        }
      },
      body: switch (_state) {
        MunicipalInboxViewState.loaded
            when _reports.isEmpty &&
                MunicipalReportDirectory.instance.firstLoad =>
          loading,
        MunicipalInboxViewState.loaded
            when _reports.isEmpty &&
                MunicipalReportDirectory.instance.nothingLoaded =>
          failed,
        MunicipalInboxViewState.loading => loading,
        MunicipalInboxViewState.loaded ||
        MunicipalInboxViewState.empty ||
        MunicipalInboxViewState.noResults =>
          _reports.isEmpty
              ? ReportListMessage(
                  chrome: chrome,
                  onRefresh: _pullToRefresh,
                  message: const AppStateMessage(
                    icon: AppIcons.inbox,
                    title: 'No incoming reports',
                    message: 'New reports in your assembly appear here.',
                  ),
                )
              : ReportBrowser<ReportCategory?>(
                  screenKey: 'municipal-inbox',
                  searchLabel: 'Search incoming reports',
                  query: _query,
                  onQueryChanged: (value) => setState(() => _query = value),
                  filters: [
                    ReportFilter(null, 'All new', _reports.length),
                    for (final category in _categories)
                      ReportFilter(category, category.label),
                  ],
                  filter: _selectedCategory,
                  onFilterChanged: (value) =>
                      setState(() => _selectedCategory = value),
                  rows: (query) => [
                    for (final report in _found(query)) municipalRow(report),
                  ],
                  noMatches: 'No matching reports',
                  onClear: _clearFilters,
                  onOpen: _open,
                  onRefresh: _pullToRefresh,
                  rowKey: 'municipal-inbox-card-',
                  paneKey: 'municipal-inbox-pane-',
                  chrome: chrome,
                  detailBuilder: (id, padding) => _InboxDetail(
                    report: _byId(id)!,
                    padding: padding,
                    onReview: () => _open(id),
                  ),
                ),
        MunicipalInboxViewState.error => failed,
        MunicipalInboxViewState.offline => Padding(
          padding: MunicipalScaffold.contentPadding(context),
          child: AppStateMessage(
            icon: AppIcons.offline,
            badgeColor: AppColors.error,
            title: 'You\'re offline',
            message:
                'Check your connection and retry loading incoming reports.',
            primaryActionLabel: 'Retry connection',
            onPrimaryAction: _retry,
            primaryActionColor: AppColors.error,
            bordered: true,
          ),
        ),
        MunicipalInboxViewState.permissionDenied => Padding(
          padding: MunicipalScaffold.contentPadding(context),
          child: AppStateMessage(
            icon: AppIcons.permissionDenied,
            badgeColor: AppColors.primary,
            title: 'Access Restricted',
            message:
                'You do not have permission to view incoming reports for this '
                'municipality.',
            primaryActionLabel: 'Request Access',
            // No access-request workflow is specified in Issue 03 —
            // placeholder pending spec.
            onPrimaryAction: null,
            secondaryActionLabel: 'Return to Dashboard',
            onSecondaryAction: widget.onNavigateToDashboard,
            bordered: true,
          ),
        ),
      },
    );
  }
}

/// What the officer needs before opening the review (Figma 58:820). Reject is
/// on the checklist, because the four checks come first.
class _InboxDetail extends StatelessWidget {
  const _InboxDetail({
    required this.report,
    required this.padding,
    required this.onReview,
  });

  final IncomingReportItem report;
  final EdgeInsets padding;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final confidence = ConfidenceSummary.of(report.confidence);
    return ReportPane(
      padding: padding,
      actions: [
        PressScale(
          child: FilledButton(
            onPressed: onReview,
            child: const Text('Review in full'),
          ),
        ),
      ],
      children: [
        ReportSummaryCard(
          title: report.title,
          description: report.description,
          statusLabel: report.status.label,
          statusColor: report.status.color,
          facts: [
            report.referenceId,
            recordedText(report.locationLabel),
            report.category.label,
            report.createdAt == null
                ? recordedText(report.timeAgo)
                : formatCivicMoment(report.createdAt!),
          ],
        ),
        if (recordedText(report.citizenName) case final name?)
          PaneCard(
            icon: AppIcons.profile,
            title: 'Citizen information',
            children: [
              PanePerson(
                name: name,
                lines: [
                  report.citizenIsGuest
                      ? 'Guest report'
                      : report.citizenPhone ?? 'Phone unavailable',
                  if (report.citizenLowTrust) 'Low-trust account',
                ],
              ),
            ],
          ),
        if (confidence != null)
          PaneCard(
            icon: AppIcons.verify,
            title: 'Confidence signals',
            info: ConfidenceSummary.info,
            children: [
              PaneLead(
                confidence.label,
                color: switch (confidence.tone) {
                  ConfidenceTone.low => semantic.errorText,
                  ConfidenceTone.moderate => semantic.warningText,
                  ConfidenceTone.high => semantic.successText,
                },
              ),
              PaneFacts([confidence.phone]),
            ],
          ),
      ],
    );
  }
}
