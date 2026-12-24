import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../utils/civic_date.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/report_rows.dart';
import '../models/civic_report.dart';
import '../services/report_crud_service.dart';
import '../widgets/civic_app_chrome.dart';
import '../../../widgets/dashboard_stat_card.dart';
import 'citizen_tab_routes.dart';
import 'create_report_screen.dart';
import 'report_tracking_screen.dart';
import '../../../widgets/service_problem_view.dart';
import '../../../services/startup_connection.dart';

/// A chip for each stage, as on the web. The Active total sets [active],
/// which has no chip of its own.
enum _ReportFilter {
  all('All'),
  active('Active'),
  submitted('Submitted', ReportStatus.submitted),
  underReview('Under Review', ReportStatus.underReview),
  assigned('Assigned', ReportStatus.assigned),
  inProgress('In Progress', ReportStatus.inProgress),
  pendingApproval('Awaiting Confirmation', ReportStatus.pendingApproval),
  resolved('Resolved', ReportStatus.resolved),
  rejected('Rejected', ReportStatus.rejected);

  const _ReportFilter(this.label, [this.status]);

  final String label;
  final ReportStatus? status;

  bool matches(ReportStatus other) => switch (this) {
    all => true,
    active => !other.isClosed,
    _ => status == other,
  };
}

class CitizenReportsScreen extends StatefulWidget {
  const CitizenReportsScreen({super.key});

  static const String routeName = '/citizen/reports';

  @override
  State<CitizenReportsScreen> createState() => _CitizenReportsScreenState();
}

class _CitizenReportsScreenState extends State<CitizenReportsScreen> {
  _ReportFilter _filter = _ReportFilter.all;
  String _query = '';

  List<ReportRowData> _rows(List<CivicReport> reports, String query) {
    final term = query.trim().toLowerCase();
    return [
      for (final report in reports)
        if (_filter.matches(report.status) &&
            [
              report.title,
              report.location,
              report.category,
              report.referenceNumber,
            ].any((field) => field.toLowerCase().contains(term)))
          ReportRowData(
            id: report.id,
            title: report.title,
            statusLabel: report.statusLabel,
            // A combined report is closed as a duplicate, not rejected.
            statusColor: report.isCombined
                ? Theme.of(context).colorScheme.onSurfaceVariant
                : report.status.color,
            photo: report.photoPaths.firstOrNull,
            icon: report.status.icon,
            progress: report.status.progressPercent,
            reference: report.referenceNumber.isEmpty
                ? 'Reference pending'
                : report.referenceNumber,
            place: recordedText(report.location),
            when: report.submittedAt == null
                ? recordedText(report.timeLabel)
                : formatCivicWhen(report.submittedAt!),
          ),
    ];
  }

  void _openReport(String id) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: ReportTrackingScreen.routeName),
        builder: (_) => ReportTrackingScreen(reportId: id),
      ),
    );
  }

  void _openDashboard() {
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  void _openCreateReport() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: CreateReportScreen.routeName),
        builder: (_) => const CreateReportScreen(returnToReports: true),
      ),
    );
  }

  void _openAlerts() {
    Navigator.of(context).pushAndRemoveUntil(
      citizenAlertsTabRoute(context),
      (route) => route.isFirst,
    );
  }

  void _openProfile() {
    Navigator.of(context).pushAndRemoveUntil(
      citizenProfileTabRoute(context),
      (route) => route.isFirst,
    );
  }

  @override
  Widget build(BuildContext context) {
    final chrome = civicContentPadding(context);
    final keyboardVisible = SteadyKeyboard.isOpen(context);

    final nav = CivicBottomNav(
      selectedIndex: 1,
      onDestinationSelected: (index) {
        if (index == 0) {
          _openDashboard();
        } else if (index == 2) {
          _openCreateReport();
        } else if (index == 3) {
          _openAlerts();
        } else if (index == 4) {
          _openProfile();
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
            CivicPageBody(
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  ReportCrudService.instance.reports,
                  ReportCrudService.instance.load,
                  StartupConnection.instance.unreachable,
                ]),
                builder: (context, _) => _buildReports(
                  ReportCrudService.instance.reports.value,
                  chrome,
                ),
              ),
            ),
            const Align(
              alignment: Alignment.topCenter,
              child: CivicTopBar(title: 'My Reports', showNotifications: false),
            ),
            if (!keyboardVisible)
              Align(alignment: Alignment.bottomCenter, child: nav),
          ],
        ),
      ),
    );
  }

  Widget _buildReports(List<CivicReport> reports, EdgeInsets chrome) {
    final service = ReportCrudService.instance;
    if (reports.isEmpty) {
      final failed = ReportListMessage(
        chrome: chrome,
        message: LoadFailedMessage(
          title: 'Unable to load reports',
          message: 'Your reports could not be loaded. Try again.',
          onRetry: service.refresh,
        ),
      );
      return switch (service.load.value) {
        ReportsLoad.loading => Padding(
          padding: chrome,
          child: const GhanaLoadingIndicator(label: 'Loading reports…'),
        ),
        ReportsLoad.failed => failed,
        ReportsLoad.idle when service.nothingLoaded => failed,
        _ => ReportListMessage(
          chrome: chrome,
          onRefresh: service.refresh,
          message: AppStateMessage(
            icon: AppIcons.empty,
            badgeColor: AppColors.primary,
            title: 'No reports yet',
            message: 'Reports you submit appear here.',
            primaryActionLabel: 'Create Report',
            onPrimaryAction: _openCreateReport,
          ),
        ),
      };
    }
    return ReportBrowser<_ReportFilter>(
      screenKey: 'citizen-reports',
      searchLabel: 'Search your reports',
      query: _query,
      onQueryChanged: (value) => setState(() => _query = value),
      filters: [
        for (final filter in _ReportFilter.values)
          if (filter != _ReportFilter.active)
            ReportFilter(filter, filter.label),
      ],
      summary: _ReportTotals(
        reports: reports,
        filter: _filter,
        onFilter: (value) => setState(() => _filter = value),
      ),
      filter: _filter,
      onFilterChanged: (value) => setState(() => _filter = value),
      rows: (query) => _rows(reports, query),
      noMatches: 'No matching reports',
      onClear: () => setState(() {
        _query = '';
        _filter = _ReportFilter.all;
      }),
      onOpen: _openReport,
      onRefresh: service.refresh,
      rowKey: 'report-history-card-',
      paneKey: 'reports-tracking-pane-',
      chrome: chrome,
      detailBuilder: (id, padding) => ReportTrackingDetails(
        report: reports.firstWhere((report) => report.id == id),
        padding: padding,
      ),
    );
  }
}

/// My Reports totals in the Maintenance home arrangement (icon, number,
/// label). Each tile also filters the list: Submitted shows everything,
/// Active and Resolved narrow it, and tapping them again clears it.
class _ReportTotals extends StatelessWidget {
  const _ReportTotals({
    required this.reports,
    required this.filter,
    required this.onFilter,
  });

  final List<CivicReport> reports;
  final _ReportFilter filter;
  final ValueChanged<_ReportFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final resolvedCount = reports
        .where((report) => report.status == ReportStatus.resolved)
        .length;
    final activeCount = reports
        .where((report) => !report.status.isClosed)
        .length;
    void toggle(_ReportFilter value) =>
        onFilter(filter == value ? _ReportFilter.all : value);

    Widget tile(Widget child) => Expanded(child: child);

    return IntrinsicHeight(
      child: Row(
        key: const ValueKey('citizen-reports-totals'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          tile(
            DashboardStatCard(
              icon: AppIcons.report,
              label: 'Submitted',
              value: '${reports.length}',
              accentColor: Theme.of(context).colorScheme.primary,
              selected: filter == _ReportFilter.all,
              onTap: () => onFilter(_ReportFilter.all),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          tile(
            DashboardStatCard(
              icon: AppIcons.statusInProgress,
              label: 'Active',
              value: '$activeCount',
              accentColor: semantic.statusInProgress,
              selected: filter == _ReportFilter.active,
              onTap: () => toggle(_ReportFilter.active),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          tile(
            DashboardStatCard(
              icon: AppIcons.statusResolved,
              label: 'Resolved',
              value: '$resolvedCount',
              accentColor: semantic.success,
              selected: filter == _ReportFilter.resolved,
              onTap: () => toggle(_ReportFilter.resolved),
            ),
          ),
        ],
      ),
    );
  }
}
