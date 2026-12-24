import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';

import '../../../widgets/choice_row.dart';
import '../../../widgets/deadline_tag.dart';
import '../../../widgets/civic_bottom_sheet.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../models/report_status.dart';
import '../models/active_report.dart';
import '../models/incoming_report.dart';
import '../services/municipal_report_directory.dart';
import '../../../utils/civic_date.dart';
import '../../../utils/report_deadline.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/report_rows.dart';
import '../widgets/municipal_report_row.dart';
import '../widgets/municipal_scaffold.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/service_problem_view.dart';

/// MUN-006 — Active Reports.
///
/// Approved states (Figma "06 - Active Reports" section): Default, Loading,
/// Empty ("No Active Reports"), Error ("Failed to Load Reports"), Offline.
///
/// A bottom-nav tab destination ([MunicipalTab.active]) like Dashboard/Inbox
/// — this is fundamentally a browsable list (search/filter/sort/tap-through),
/// the same shape as MUN-002 Incoming Reports, so it gets the same
/// [MunicipalScaffold] shell with persistent chrome. The approved frames show
/// a back-arrow header instead, but that reads as a stray leftover from a
/// detail-screen template (the same category of mockup slip already
/// corrected in [ActiveReportItem.mock] — Figma frame chrome, not app
/// content, so more prone to copy/paste drift) rather than a deliberate
/// "hide the tab bar when you tap this tab" instruction: [MunicipalTab] was
/// itself confirmed against an approved frame showing all four destinations
/// together, and reusing a persistent nav icon to trigger a chrome-free
/// drill-down would be inconsistent with how every other list screen in this
/// module behaves. "Active Reports" is shown via [MunicipalScaffold]'s
/// header title rather than an in-content heading — only the Dashboard tab
/// shows the CivicVoice brand mark there; every other tab shows its own
/// screen title. The approved frame's "DOWNTOWN ZONE" subtitle wasn't
/// carried over: it's not backed by any real scoping/filtering, and a
/// single-line header keeps this consistent with every other tab (none of
/// which show a subtitle).
enum MunicipalActiveReportsViewState { loading, loaded, empty, error, offline }

class MunicipalActiveReportsScreen extends StatefulWidget {
  const MunicipalActiveReportsScreen({
    super.key,
    this.initialState = MunicipalActiveReportsViewState.loaded,
    this.onNavigateToDashboard,
    this.onNavigateToInbox,
    this.onNavigateToResolvedReports,
    this.onProfileTap,
    this.onNotificationsTap,
    this.onReportTap,
  });

  final MunicipalActiveReportsViewState initialState;

  /// Wired by the app shell so the bottom nav can switch tabs, and to
  /// Empty's "Return to Dashboard" action.
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToInbox;

  /// Wired to the bottom nav's "Resolved" tab, and to Empty's "View
  /// History" action — both the same destination now that MUN-008
  /// Resolved Reports exists, so one callback covers both rather than
  /// keeping a separately named one that did the identical thing.
  final VoidCallback? onNavigateToResolvedReports;

  /// Opens MUN-009 Municipal Profile — wired to the header's profile
  /// avatar, now that it exists.
  final VoidCallback? onProfileTap;

  /// Opens Municipal Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Opens the tapped report's full detail (Report Progress — every report
  /// listed here is already past triage, so Report Review's Verify/Reject
  /// decision doesn't apply).
  final ValueChanged<IncomingReportItem>? onReportTap;

  @override
  State<MunicipalActiveReportsScreen> createState() =>
      _MunicipalActiveReportsScreenState();
}

class _MunicipalActiveReportsScreenState
    extends State<MunicipalActiveReportsScreen> {
  late MunicipalActiveReportsViewState _state = widget.initialState;

  static List<IncomingReportItem> _activeReportsFromDirectory() =>
      MunicipalReportDirectory.instance.reports.value
          .where(
            (r) =>
                r.status == ReportStatus.assigned ||
                r.status == ReportStatus.inProgress ||
                r.status == ReportStatus.pendingApproval,
          )
          .toList();

  /// Reads the live directory once per screen instance (same reactivity
  /// level as MaintenanceTeamDirectory's own consumers elsewhere) — only
  /// reports a team has actually taken on show up here, per the real
  /// Inbox/Active split.
  List<IncomingReportItem> _data = _activeReportsFromDirectory();
  String _query = '';
  ActiveReportFilter _filter = ActiveReportFilter.all;
  ActiveReportSort _sort = ActiveReportSort.mostRecent;

  @override
  void initState() {
    super.initState();
    MunicipalReportDirectory.instance.reports.addListener(_directoryChanged);
    MunicipalReportDirectory.instance.loading.addListener(_directoryChanged);
  }

  void _directoryChanged() {
    if (mounted) setState(() => _data = _activeReportsFromDirectory());
  }

  @override
  void dispose() {
    MunicipalReportDirectory.instance.reports.removeListener(_directoryChanged);
    MunicipalReportDirectory.instance.loading.removeListener(_directoryChanged);
    super.dispose();
  }

  bool _inFilter(IncomingReportItem report, ActiveReportFilter filter) =>
      filter.matches(report.status, report.deadline);

  List<IncomingReportItem> _found(String query) {
    final term = query.trim().toLowerCase();
    final reports = [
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
    return switch (_sort) {
      ActiveReportSort.mostRecent => reports,
      ActiveReportSort.highestProgress =>
        reports..sort(
          (a, b) =>
              (b.progressPercent ?? -1).compareTo(a.progressPercent ?? -1),
        ),
      ActiveReportSort.lowestProgress =>
        reports..sort(
          (a, b) =>
              (a.progressPercent ?? 101).compareTo(b.progressPercent ?? 101),
        ),
    };
  }

  IncomingReportItem? _byId(String id) =>
      _data.where((report) => report.referenceId == id).firstOrNull;

  void _open(String id) {
    final report = _byId(id);
    if (report != null) widget.onReportTap?.call(report);
  }

  Future<void> _showSortMenu() async {
    final selected = await showCivicBottomSheet<ActiveReportSort>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final option in ActiveReportSort.values)
              ChoiceRow(
                label: option.label,
                selected: option == _sort,
                onTap: () => Navigator.of(context).pop(option),
              ),
          ],
        ),
      ),
    );
    if (selected != null) setState(() => _sort = selected);
  }

  Future<void> _retryLoad() async {
    // Keep the retry view in place; its action owns busy feedback.
    try {
      await MunicipalReportDirectory.instance.refresh();
      if (mounted) {
        setState(() {
          _data = _activeReportsFromDirectory();
          _state = MunicipalActiveReportsViewState.loaded;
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
    if (mounted) setState(() => _data = _activeReportsFromDirectory());
  }

  @override
  Widget build(BuildContext context) {
    final chrome = MunicipalScaffold.contentPadding(context);
    final loading = Padding(
      padding: chrome,
      child: const GhanaLoadingIndicator(label: 'Loading reports…'),
    );
    final failed = ReportListMessage(
      chrome: chrome,
      message: LoadFailedMessage(
        title: 'Failed to Load Reports',
        message:
            'We couldn\'t fetch the latest reports. Check your '
            'connection and try again.',
        onRetry: _retryLoad,
        secondaryActionLabel: 'Return to Dashboard',
        onSecondaryAction: widget.onNavigateToDashboard,
      ),
    );
    return MunicipalScaffold(
      selectedTab: MunicipalTab.active,
      onNotificationsTap: widget.onNotificationsTap,
      onProfileTap: widget.onProfileTap,
      onTabSelected: (tab) {
        if (tab == MunicipalTab.dashboard) widget.onNavigateToDashboard?.call();
        if (tab == MunicipalTab.inbox) widget.onNavigateToInbox?.call();
        if (tab == MunicipalTab.resolved) {
          widget.onNavigateToResolvedReports?.call();
        }
      },
      body: switch (_state) {
        MunicipalActiveReportsViewState.loaded
            when _data.isEmpty && MunicipalReportDirectory.instance.firstLoad =>
          loading,
        MunicipalActiveReportsViewState.loaded
            when _data.isEmpty &&
                MunicipalReportDirectory.instance.nothingLoaded =>
          failed,
        MunicipalActiveReportsViewState.loading => loading,
        MunicipalActiveReportsViewState.error => failed,
        MunicipalActiveReportsViewState.empty => _empty(chrome),
        MunicipalActiveReportsViewState.loaded ||
        MunicipalActiveReportsViewState.offline =>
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
      title: 'No Active Reports',
      message: 'Reports assigned to a maintenance team appear here.',
      primaryActionLabel: 'View History',
      onPrimaryAction: widget.onNavigateToResolvedReports,
      secondaryActionLabel: 'Return to Dashboard',
      onSecondaryAction: widget.onNavigateToDashboard,
    ),
  );

  Widget _list(EdgeInsets chrome) => ReportBrowser<ActiveReportFilter>(
    screenKey: 'municipal-active',
    searchLabel: 'Search active reports',
    query: _query,
    onQueryChanged: (value) => setState(() => _query = value),
    filters: [
      for (final filter in ActiveReportFilter.values)
        if (!filter.needsDeadlines || _data.any((r) => r.deadline != null))
          ReportFilter(
            filter,
            filter.label,
            _data.where((report) => _inFilter(report, filter)).length,
          ),
    ],
    filter: _filter,
    onFilterChanged: (value) => setState(() => _filter = value),
    extra: [
      CivicFilterChip(
        label: _sort.label,
        picker: true,
        selected: _sort != ActiveReportSort.mostRecent,
        onTap: _showSortMenu,
        trailing: const Icon(AppIcons.chevronDown, size: AppIconSize.sm),
      ),
    ],
    rows: (query) => [
      for (final report in _found(query))
        municipalRow(
          report,
          place: recordedText(report.teamName),
          when:
              report.deadline?.label()?.text ??
              (report.updatedAt == null
                  ? report.updatedLabel
                  : formatCivicWhen(report.updatedAt!)),
          overdue: report.deadline?.overdue ?? false,
        ),
    ],
    noMatches: 'No matching active reports',
    onClear: () => setState(() {
      _query = '';
      _filter = ActiveReportFilter.all;
    }),
    onOpen: _open,
    onRefresh: _pullToRefresh,
    notice: _state == MunicipalActiveReportsViewState.offline
        ? const ReportOfflineNotice()
        : null,
    rowKey: 'municipal-active-card-',
    paneKey: 'municipal-active-pane-',
    chrome: chrome,
    detailBuilder: (id, padding) => _ActiveDetail(
      report: _byId(id)!,
      padding: padding,
      onOpen: () => _open(id),
    ),
  );
}

/// Updates and sign-off happen on Report Progress, so the pane opens it
/// rather than copying those flows (Figma 59:949).
class _ActiveDetail extends StatelessWidget {
  const _ActiveDetail({
    required this.report,
    required this.padding,
    required this.onOpen,
  });

  final IncomingReportItem report;
  final EdgeInsets padding;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final team = recordedText(report.teamName);
    final lead = recordedText(report.maintenanceContactName);
    final progress = report.progressPercent;
    final dueAt = report.deadline?.dueAt;
    final updated = report.updatedAt == null
        ? recordedText(report.updatedLabel)
        : '${civicDayWord(report.updatedAt!)} ${formatCivicClock(report.updatedAt!)}';
    return ReportPane(
      padding: padding,
      actions: [
        PressScale(
          child: FilledButton(
            onPressed: onOpen,
            child: Text(
              report.status == ReportStatus.pendingApproval
                  ? 'Review completion'
                  : 'Open progress',
            ),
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
                  report.citizenIsGuest ? 'Guest report' : report.citizenPhone,
                ],
              ),
            ],
          ),
        if (team != null || progress != null)
          PaneCard(
            icon: AppIcons.team,
            title: 'Assigned team',
            children: [
              if (team != null)
                PaneLead(lead == null ? team : '$team · lead $lead'),
              if (progress != null)
                Row(
                  children: [
                    Expanded(
                      child: LinearProgressIndicator(
                        value: progress / 100,
                        minHeight: 6,
                        borderRadius: AppRadius.allXs,
                        semanticsLabel: '${report.title} progress',
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      '$progress%',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              if (report.deadline?.overdue ?? false)
                DeadlineTag(deadline: report.deadline),
              if (dueAt != null || updated != null)
                PaneFacts([
                  if (dueAt != null) 'Due ${formatDeadline(dueAt)}',
                  if (updated != null)
                    '${dueAt == null ? 'Updated' : 'updated'} $updated',
                ]),
            ],
          ),
      ],
    );
  }
}
