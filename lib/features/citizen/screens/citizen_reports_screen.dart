import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../utils/civic_date.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/report_rows.dart';
import '../models/civic_report.dart';
import '../services/report_crud_service.dart';
import '../widgets/civic_app_chrome.dart';
import 'citizen_tab_routes.dart';
import 'create_report_screen.dart';
import 'report_tracking_screen.dart';

enum _ReportFilter {
  all('All'),
  active('Active'),
  resolved('Resolved'),
  rejected('Rejected');

  const _ReportFilter(this.label);

  final String label;

  bool matches(ReportStatus status) => switch (this) {
    all => true,
    active =>
      status != ReportStatus.resolved && status != ReportStatus.rejected,
    resolved => status == ReportStatus.resolved,
    rejected => status == ReportStatus.rejected,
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
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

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
      return switch (service.load.value) {
        ReportsLoad.loading => Padding(
          padding: chrome,
          child: const GhanaLoadingIndicator(label: 'Loading reports…'),
        ),
        ReportsLoad.failed => ReportListMessage(
          chrome: chrome,
          message: AppStateMessage(
            icon: AppIcons.warning,
            badgeColor: AppColors.error,
            primaryActionColor: AppColors.error,
            title: 'Unable to load reports',
            message: 'Your reports could not be loaded. Try again.',
            primaryActionLabel: 'Retry',
            onPrimaryAction: service.refresh,
          ),
        ),
        ReportsLoad.idle => ReportListMessage(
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
          ReportFilter(
            filter,
            filter.label,
            reports.where((report) => filter.matches(report.status)).length,
          ),
      ],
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
