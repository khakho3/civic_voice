import 'package:flutter/material.dart';

import 'package:firebase_core/firebase_core.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../models/resolved_report.dart';
import '../../../models/report_status.dart';
import '../services/municipal_report_directory.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/report_rows.dart';
import '../widgets/municipal_scaffold.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/service_problem_view.dart';

/// MUN-008 — Resolved Reports.
///
/// Approved states (Figma "08 Resolved Reports" section): Default, Loading,
/// Empty ("No Resolved Reports Yet"), Offline — no Error state in the
/// approved frames (unlike MUN-006 Active Reports), so none is invented
/// here; a read-only historical list failing to load isn't meaningfully
/// different from it being offline.
///
/// A bottom-nav tab destination ([MunicipalTab.resolved]), matching
/// MUN-006 Active Reports' resolution: the approved frames show a
/// back-arrow header, but every other list screen in this module is a tab
/// root with [MunicipalScaffold]'s persistent glass chrome, and this is
/// the same browsable-list shape. The header's "128 THIS MONTH" subtitle
/// wasn't carried over — it just repeats the "Resolved · 128 · This month"
/// stat card already in the body, and no other tab header shows a
/// subtitle. The frame's kebab (⋮) menu wasn't carried over either, for
/// the same reason: every sibling tab header uses the notification bell,
/// and nothing on this screen needs a menu the bell/visible actions don't
/// already cover.
enum MunicipalResolvedReportsViewState { loading, loaded, empty, offline }

class MunicipalResolvedReportsScreen extends StatefulWidget {
  const MunicipalResolvedReportsScreen({
    super.key,
    this.initialState = MunicipalResolvedReportsViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToInbox,
    this.onNavigateToActiveReports,
    this.onProfileTap,
    this.onReportTap,
    this.onNotificationsTap,
  });

  final MunicipalResolvedReportsViewState initialState;

  /// Wired by the app shell so the bottom nav can switch tabs, and to
  /// Empty's "View Active Reports" action.
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToInbox;
  final VoidCallback? onNavigateToActiveReports;

  /// Opens MUN-009 Municipal Profile — wired to the header's profile
  /// avatar, now that it exists.
  final VoidCallback? onProfileTap;

  final ValueChanged<ResolvedReportItem>? onReportTap;
  final VoidCallback? onNotificationsTap;

  @override
  State<MunicipalResolvedReportsScreen> createState() =>
      _MunicipalResolvedReportsScreenState();
}

class _MunicipalResolvedReportsScreenState
    extends State<MunicipalResolvedReportsScreen> {
  late MunicipalResolvedReportsViewState _state = widget.initialState;
  late List<ResolvedReportItem> _data = _resolvedReports();
  String _query = '';
  ResolvedReportFilter _filter = ResolvedReportFilter.all;

  @override
  void initState() {
    super.initState();
    MunicipalReportDirectory.instance.reports.addListener(_directoryChanged);
    MunicipalReportDirectory.instance.loading.addListener(_directoryChanged);
  }

  void _directoryChanged() {
    if (mounted) setState(() => _data = _resolvedReports());
  }

  @override
  void dispose() {
    MunicipalReportDirectory.instance.reports.removeListener(_directoryChanged);
    MunicipalReportDirectory.instance.loading.removeListener(_directoryChanged);
    super.dispose();
  }

  bool _inFilter(ResolvedReportItem report, ResolvedReportFilter filter) =>
      filter.status == null || report.status == filter.status;

  List<ResolvedReportItem> _found(String query) {
    final term = query.trim().toLowerCase();
    return [
      for (final report in _data)
        if (_inFilter(report, _filter) &&
            [
              report.referenceId,
              report.title,
              report.locationLabel,
              ?report.teamName,
            ].any((field) => field.toLowerCase().contains(term)))
          report,
    ];
  }

  ResolvedReportItem? _byId(String id) =>
      _data.where((report) => report.referenceId == id).firstOrNull;

  void _open(String id) {
    final report = _byId(id);
    if (report != null) widget.onReportTap?.call(report);
  }

  static List<ResolvedReportItem> _resolvedReports() {
    final reports = MunicipalReportDirectory.instance.reports.value;
    final live =
        Firebase.apps.isNotEmpty ||
        MunicipalReportDirectory.instance.hasLiveSnapshot;
    final closed = live
        ? reports
              .where(
                (report) =>
                    report.status == ReportStatus.resolved ||
                    report.status == ReportStatus.rejected,
              )
              .map(ResolvedReportItem.fromReport)
              .toList()
        : [
            ...ResolvedReportItem.mock(),
            ...reports
                .where(
                  (r) =>
                      MunicipalReportDirectory.instance.changedReferences
                          .contains(r.referenceId) &&
                      r.status.isClosed,
                )
                .map(ResolvedReportItem.fromReport),
          ];
    return closed..sort((a, b) => b.resolvedDate.compareTo(a.resolvedDate));
  }

  Future<void> _retryLoad() async {
    // Keep the retry view in place; its action owns busy feedback.
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (mounted) {
        setState(() {
          _data = _resolvedReports();
          _state = MunicipalResolvedReportsViewState.loaded;
        });
      }
    } catch (_) {
      // The page itself says when nothing could be loaded.
    }
  }

  /// Pull-to-refresh's silent counterpart to [_retryLoad] — see
  /// municipal_inbox_screen.dart's identical [_pullToRefresh] for why this
  /// doesn't drop into the full-screen loading state.
  Future<void> _pullToRefresh() async {
    await MunicipalReportDirectory.instance.refresh();
    if (mounted) setState(() => _data = _resolvedReports());
  }

  @override
  Widget build(BuildContext context) {
    final chrome = MunicipalScaffold.contentPadding(context);
    final loading = Padding(
      padding: chrome,
      child: const GhanaLoadingIndicator(label: 'Loading reports…'),
    );
    return MunicipalScaffold(
      selectedTab: MunicipalTab.resolved,
      onNotificationsTap: widget.onNotificationsTap,
      onProfileTap: widget.onProfileTap,
      onTabSelected: (tab) {
        if (tab == MunicipalTab.dashboard) widget.onNavigateToDashboard?.call();
        if (tab == MunicipalTab.inbox) widget.onNavigateToInbox?.call();
        if (tab == MunicipalTab.active) {
          widget.onNavigateToActiveReports?.call();
        }
      },
      body: switch (_state) {
        MunicipalResolvedReportsViewState.loaded
            when _data.isEmpty && MunicipalReportDirectory.instance.firstLoad =>
          loading,
        MunicipalResolvedReportsViewState.loaded
            when _data.isEmpty &&
                MunicipalReportDirectory.instance.nothingLoaded =>
          ReportListMessage(
            chrome: chrome,
            message: LoadFailedMessage(
              title: 'Unable to load reports',
              onRetry: _retryLoad,
            ),
          ),
        MunicipalResolvedReportsViewState.loading => loading,
        MunicipalResolvedReportsViewState.empty => _empty(chrome),
        MunicipalResolvedReportsViewState.loaded ||
        MunicipalResolvedReportsViewState.offline =>
          _data.isEmpty ? _empty(chrome) : _list(chrome),
      },
    );
  }

  Widget _empty(EdgeInsets chrome) => ReportListMessage(
    chrome: chrome,
    onRefresh: _pullToRefresh,
    message: AppStateMessage(
      icon: AppIcons.empty,
      badgeColor: AppColors.primary,
      title: 'No Closed Reports Yet',
      message: 'Resolved and rejected reports will appear here.',
      primaryActionLabel: 'View Active Reports',
      onPrimaryAction: widget.onNavigateToActiveReports,
      secondaryActionLabel: 'Refresh',
      onSecondaryAction: () =>
          refreshOrSay(context, _pullToRefresh, retry: _retryLoad),
    ),
  );

  Widget _list(EdgeInsets chrome) => ReportBrowser<ResolvedReportFilter>(
    screenKey: 'municipal-closed',
    searchLabel: 'Search closed reports',
    query: _query,
    onQueryChanged: (value) => setState(() => _query = value),
    filters: [
      for (final filter in ResolvedReportFilter.values)
        ReportFilter(
          filter,
          filter.label,
          _data.where((report) => _inFilter(report, filter)).length,
        ),
    ],
    filter: _filter,
    onFilterChanged: (value) => setState(() => _filter = value),
    rows: (query) => [
      for (final report in _found(query))
        ReportRowData.of(
          report.status,
          id: report.referenceId,
          title: report.title,
          photo: report.photoUrl,
          place:
              recordedText(report.teamName) ??
              recordedText(report.locationLabel),
          when: report.closedOn,
        ),
    ],
    noMatches: 'No matching closed reports',
    onClear: () => setState(() {
      _query = '';
      _filter = ResolvedReportFilter.all;
    }),
    onOpen: _open,
    onRefresh: _pullToRefresh,
    notice: _state == MunicipalResolvedReportsViewState.offline
        ? const ReportOfflineNotice()
        : null,
    rowKey: 'municipal-closed-card-',
    paneKey: 'municipal-closed-pane-',
    chrome: chrome,
    detailBuilder: (id, padding) => _ClosedDetail(
      report: _byId(id)!,
      padding: padding,
      onOpen: () => _open(id),
    ),
  );
}

class _ClosedDetail extends StatelessWidget {
  const _ClosedDetail({
    required this.report,
    required this.padding,
    required this.onOpen,
  });

  final ResolvedReportItem report;
  final EdgeInsets padding;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final category = recordedText(report.rejectionCategory);
    final line = [?recordedText(report.teamName), ?report.closedOn].join(' · ');
    final photos = report.isRejected
        ? const <String>[]
        : report.evidencePhotoUrls;
    return ReportPane(
      padding: padding,
      actions: [
        PressScale(
          child: FilledButton(
            onPressed: onOpen,
            child: const Text('View details'),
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
            report.category,
          ],
        ),
        if (report.noteRecorded || line.isNotEmpty || category != null)
          PaneCard(
            icon: report.status.icon,
            title: report.isRejected
                ? 'Why it was rejected'
                : 'How it was fixed',
            children: [
              if (report.isRejected && category != null)
                PaneLead(sentenceStart(category.toLowerCase())),
              if (report.noteRecorded)
                Text(
                  report.resolutionNote,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              if (photos.isNotEmpty) PanePhotos(photos: photos),
              if (line.isNotEmpty) PaneFacts([sentenceStart(line)]),
            ],
          ),
      ],
    );
  }
}
