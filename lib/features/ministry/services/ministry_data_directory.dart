import 'dart:math' as math;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/ghana_assemblies_data.dart';
import '../../../models/region.dart';
import '../../../services/api_client.dart';
import '../../municipal/models/incoming_report.dart';
import '../../municipal/services/municipal_report_directory.dart';
import '../models/ministry_dashboard_data.dart';
import '../models/ministry_report_insights_data.dart';
import '../models/ministry_reports_data.dart';
import '../models/municipal_performance_data.dart';
import '../../../services/report_rows.dart';
import 'ministry_analytics.dart';

/// National, read-only Ministry projection built from the same live reports
/// the operational modules update. This prevents dashboard, analytics,
/// reports, and performance screens from drifting into separate datasets.
///
/// A [loaded] state, including an empty report list, is a complete server
/// response. [unavailable] means that no such response has been confirmed.
/// [failed] retains the most recent confirmed snapshot when one exists.
enum MinistryDataDirectoryState { unavailable, loading, loaded, failed }

class MinistryDataDirectory {
  MinistryDataDirectory._({
    bool Function()? firebaseAvailable,
    Future<String?> Function()? tokenProvider,
    Future<List<Map<String, dynamic>>> Function(String token)? reportsFetcher,
    Future<List<Map<String, dynamic>>> Function(String token)? contactsFetcher,
    ValueNotifier<List<IncomingReportItem>>? reportsNotifier,
    void Function(bool hasLiveSnapshot)? sourceSnapshotPublisher,
  }) : _firebaseAvailable =
           firebaseAvailable ?? (() => Firebase.apps.isNotEmpty),
       _tokenProvider = tokenProvider ?? _firebaseIdToken,
       _reportsFetcher =
           reportsFetcher ??
           ((token) => ApiClient.instance.listReports(idToken: token)),
       _contactsFetcher =
           contactsFetcher ??
           ((token) => ApiClient.instance.listMinistryMunicipalContacts(
             idToken: token,
           )),
       _reportsNotifier =
           reportsNotifier ?? MunicipalReportDirectory.instance.reports,
       _sourceSnapshotPublisher =
           sourceSnapshotPublisher ??
           ((hasLiveSnapshot) =>
               MunicipalReportDirectory.instance.hasLiveSnapshot =
                   hasLiveSnapshot);

  static final instance = MinistryDataDirectory._();

  static Future<String?> _firebaseIdToken() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return null;
    return currentUser.getIdToken();
  }

  /// Isolated request hooks for deterministic directory tests. Production
  /// always uses Firebase plus the approved Ministry endpoints; this
  /// constructor cannot provide a production fallback dataset.
  @visibleForTesting
  factory MinistryDataDirectory.forTesting({
    required bool Function() firebaseAvailable,
    required Future<String?> Function() tokenProvider,
    required Future<List<Map<String, dynamic>>> Function(String token)
    reportsFetcher,
    required Future<List<Map<String, dynamic>>> Function(String token)
    contactsFetcher,
    required ValueNotifier<List<IncomingReportItem>> reportsNotifier,
  }) => MinistryDataDirectory._(
    firebaseAvailable: firebaseAvailable,
    tokenProvider: tokenProvider,
    reportsFetcher: reportsFetcher,
    contactsFetcher: contactsFetcher,
    reportsNotifier: reportsNotifier,
    sourceSnapshotPublisher: (_) {},
  );

  final bool Function() _firebaseAvailable;
  final Future<String?> Function() _tokenProvider;
  final Future<List<Map<String, dynamic>>> Function(String token)
  _reportsFetcher;
  final Future<List<Map<String, dynamic>>> Function(String token)
  _contactsFetcher;
  final ValueNotifier<List<IncomingReportItem>> _reportsNotifier;
  final void Function(bool hasLiveSnapshot) _sourceSnapshotPublisher;

  final ValueNotifier<int> revision = ValueNotifier(0);
  final ValueNotifier<bool> loading = ValueNotifier(false);
  final ValueNotifier<String?> error = ValueNotifier(null);
  final ValueNotifier<MinistryDataDirectoryState> state = ValueNotifier(
    MinistryDataDirectoryState.unavailable,
  );
  final Map<String, List<MinistryOfficerContact>> _contacts = {};

  /// This provenance belongs specifically to a complete Ministry refresh.
  /// A local report mutation or a partial list must not establish it.
  bool hasLiveSnapshot = false;

  /// A session generation fences in-flight reads after [clearSession].
  int _sessionRevision = 0;

  /// Last-started read wins. A later read or session clear prevents older
  /// responses from changing reports, contacts, state, errors, or loading.
  int _refreshRevision = 0;

  List<IncomingReportItem> get reports => _reportsNotifier.value;

  bool _isCurrent(int session, int refresh) =>
      session == _sessionRevision && refresh == _refreshRevision;

  void _publishFailure(int session, int refresh, Object exception) {
    if (!_isCurrent(session, refresh)) return;
    // The screens keep the last snapshot through a failure, but not once the
    // server says this account may not read it.
    if (exception is ApiException &&
        (exception.statusCode == 401 || exception.statusCode == 403)) {
      hasLiveSnapshot = false;
      _sourceSnapshotPublisher(false);
    }
    error.value = exception.toString();
    state.value = hasLiveSnapshot
        ? MinistryDataDirectoryState.failed
        : MinistryDataDirectoryState.unavailable;
  }

  /// [quiet] keeps what is on screen, without a loader or an error.
  Future<void> refresh({bool quiet = false}) async {
    if (quiet && (loading.value || !hasLiveSnapshot)) return;
    final session = _sessionRevision;
    final refresh = ++_refreshRevision;
    if (!quiet) {
      loading.value = true;
      state.value = MinistryDataDirectoryState.loading;
      error.value = null;
    }
    try {
      if (!_firebaseAvailable()) {
        throw StateError('Ministry data is unavailable without Firebase');
      }
      final token = await _tokenProvider();
      if (!_isCurrent(session, refresh)) return;
      if (token == null) throw StateError('A signed-in supervisor is required');
      final results = await Future.wait([
        _reportsFetcher(token),
        _contactsFetcher(token),
      ]);
      // Parse both endpoint responses before publishing either one. A report
      // list and its municipal contacts are one Ministry snapshot.
      final fetchedReports = parseReportRows(
        results[0],
        IncomingReportItem.fromApi,
      );
      final fetchedContacts = <String, List<MinistryOfficerContact>>{};
      for (final json in results[1]) {
        final region = _regionFromName(json['region'] as String?);
        final assembly = json['assembly'] as String?;
        final phone = json['phone'] as String?;
        if (region == null || assembly == null || phone == null) continue;
        fetchedContacts
            .putIfAbsent(_key(region, assembly), () => [])
            .add(
              MinistryOfficerContact(
                publicId: json['publicId'] as String? ?? 'Municipal Officer',
                name: json['fullName'] as String? ?? 'Municipal Officer',
                phone: phone,
              ),
            );
      }
      if (!_isCurrent(session, refresh)) return;
      _contacts
        ..clear()
        ..addAll(fetchedContacts);
      hasLiveSnapshot = true;
      _sourceSnapshotPublisher(true);
      // The report notifier is the shared projection's visible publication
      // point. Update contacts first so synchronous listeners never observe
      // new reports paired with contacts from the previous snapshot.
      _reportsNotifier.value = fetchedReports;
      state.value = MinistryDataDirectoryState.loaded;
      error.value = null;
      revision.value++;
    } catch (exception) {
      if (!quiet) _publishFailure(session, refresh, exception);
      rethrow;
    } finally {
      if (!quiet && _isCurrent(session, refresh)) loading.value = false;
    }
  }

  void clearSession() {
    ++_sessionRevision;
    ++_refreshRevision;
    _reportsNotifier.value = const <IncomingReportItem>[];
    _sourceSnapshotPublisher(false);
    hasLiveSnapshot = false;
    _contacts.clear();
    error.value = null;
    loading.value = false;
    state.value = MinistryDataDirectoryState.unavailable;
    revision.value++;
  }

  MinistryDashboardData get dashboard {
    final statusCounts = <ReportStatus, int>{
      for (final status in ReportStatus.values) status: _countStatus(status),
    };
    return MinistryDashboardData(
      stats: MinistryDashboardStats(
        statusCounts: statusCounts,
        activeMunicipalities: _assemblyGroups().length,
      ),
      reportStatistics: _dashboardReportStatistics(),
      insights: QuickInsights(statusCounts: statusCounts),
      topMunicipalities: regionalLeaders.take(3).toList(),
    );
  }

  MinistryReportsData get reportOverview => MinistryReportsData(
    reports: [
      for (final report in reports)
        ReportSummaryItem(
          title: report.title,
          municipality: _assemblyLabel(report.region, report.assembly),
          region: report.region,
          category: report.category.label,
          status: report.status,
          dateLabel: report.timeAgo,
          apiId: report.apiId,
          referenceId: report.referenceId,
          createdAt: report.createdAt,
          description: report.description,
        ),
    ],
  );

  /// Home's list, by share of reports resolved.
  List<RegionalLeaderItem> get regionalLeaders {
    final leaders = [
      for (final items in _assemblyGroups().values)
        RegionalLeaderItem(
          name: _assemblyLabel(items.first.region, items.first.assembly),
          region: items.first.region!,
          resolvedPercent: _percent(
            items.where((r) => r.status == ReportStatus.resolved).length,
            items.length,
          ),
          responseTimeLabel: _averageResponse(items),
        ),
    ];
    return leaders
      ..sort((a, b) => b.resolvedPercent.compareTo(a.resolvedPercent));
  }

  /// Every assembly with a report or an officer. Contacts must be reachable
  /// even before their assembly receives its first report.
  List<AssemblyArea> assemblies({DateTime? asOf}) {
    final now = asOf ?? DateTime.now();
    final groups = _assemblyGroups();
    final areas = <AssemblyArea>[];
    for (final key in {...groups.keys, ..._contacts.keys}) {
      final split = key.indexOf('|');
      final region = _regionFromName(key.substring(0, split));
      if (region == null) continue;
      areas.add(
        assemblyArea(
          region: region,
          name: _assemblyLabel(region, key.substring(split + 1)),
          reports: groups[key] ?? const [],
          officers: _contacts[key] ?? const [],
          asOf: now,
        ),
      );
    }
    return areas;
  }

  MinistryReportInsightsData get insights => _buildInsights(reports);

  MinistryReportInsightsData insightsFor({
    required InsightsDateRange dateRange,
    required InsightsCategoryFilter category,
    required InsightsStatusFilter status,
  }) {
    final days = switch (dateRange) {
      InsightsDateRange.allTime => null,
      InsightsDateRange.last7Days => 7,
      InsightsDateRange.last30Days => 30,
      InsightsDateRange.last90Days => 90,
    };
    final period = days == null ? reports : _reportsSince(days);
    final source = period.where((report) {
      final categoryMatches =
          category == InsightsCategoryFilter.all ||
          report.category.name == category.name;
      final statusMatches =
          status == InsightsStatusFilter.all ||
          report.status.name == status.name;
      return categoryMatches && statusMatches;
    }).toList();
    return _buildInsights(source);
  }

  MinistryReportInsightsData _buildInsights(List<IncomingReportItem> source) {
    final statusCounts = <ReportStatus, int>{
      for (final status in ReportStatus.values)
        status: source.where((report) => report.status == status).length,
    };
    if (source.isEmpty) {
      return MinistryReportInsightsData(
        categoryPeakLabel: '',
        categoryPeakCount: 0,
        resolutionPercent: 0,
        statusCounts: statusCounts,
        criticalInsights: const [],
        strategicFocusText: '',
      );
    }
    final groups = <String, int>{};
    for (final report in source) {
      groups.update(
        report.category.label,
        (value) => value + 1,
        ifAbsent: () => 1,
      );
    }
    final sorted = groups.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final peak = sorted.first;
    final resolution = _percent(
      source.where((r) => r.status == ReportStatus.resolved).length,
      source.length,
    );
    final backlog =
        statusCounts[ReportStatus.submitted]! +
        statusCounts[ReportStatus.underReview]! +
        statusCounts[ReportStatus.assigned]! +
        statusCounts[ReportStatus.inProgress]! +
        statusCounts[ReportStatus.pendingApproval]!;
    return MinistryReportInsightsData(
      categoryPeakLabel: peak.key,
      categoryPeakCount: peak.value,
      resolutionPercent: resolution,
      statusCounts: statusCounts,
      criticalInsights: [
        CriticalInsightItem(
          icon: AppIcons.focusArea,
          tint: AppColors.warning,
          title: '${peak.key} has the highest report volume',
          subtitle: '${peak.value} national reports',
        ),
        CriticalInsightItem(
          icon: AppIcons.pace,
          tint: AppColors.statusResolved,
          title: '$resolution% national resolution rate',
          subtitle:
              '${source.where((r) => r.status == ReportStatus.resolved).length} reports completed',
        ),
        CriticalInsightItem(
          icon: AppIcons.statusUnderReview,
          tint: AppColors.primary,
          title: '$backlog reports are in the open backlog',
          subtitle:
              'Submitted, Under Review, Assigned, In Progress, and Awaiting Confirmation',
        ),
      ],
      strategicFocusText:
          '${peak.key} has the highest report volume in the selected reports.',
    );
  }

  Map<String, List<IncomingReportItem>> _assemblyGroups() {
    final groups = <String, List<IncomingReportItem>>{};
    for (final report in reports) {
      if (report.region == null || report.assembly == null) continue;
      groups
          .putIfAbsent(_key(report.region!, report.assembly!), () => [])
          .add(report);
    }
    return groups;
  }

  List<IncomingReportItem> _reportsSince(int days) {
    final boundary = DateTime.now().subtract(Duration(days: days));
    return reports
        .where((report) => _after(report.createdAt, boundary))
        .toList();
  }

  int _countStatus(ReportStatus status) =>
      reports.where((r) => r.status == status).length;
  int _percent(num value, num total) =>
      total == 0 ? 0 : ((value / total) * 100).round().clamp(0, 100);
  bool _after(DateTime? value, DateTime boundary) =>
      value != null && value.isAfter(boundary);

  ReportStatistics _dashboardReportStatistics() {
    const monthCount = 6;
    final now = DateTime.now().toUtc();
    final counts = List<int>.filled(monthCount, 0);
    for (final report in reports) {
      final date = report.createdAt?.toUtc();
      if (date == null || date.isAfter(now)) continue;
      final distance = (now.year - date.year) * 12 + now.month - date.month;
      if (distance >= 0 && distance < monthCount) {
        counts[monthCount - 1 - distance]++;
      }
    }
    return ReportStatistics(
      months: List.generate(monthCount, (index) {
        final start = DateTime.utc(
          now.year,
          now.month - monthCount + 1 + index,
        );
        return (
          label: _monthLabel(start.month),
          year: start.year,
          count: counts[index],
        );
      }),
    );
  }

  String _monthLabel(int month) => const [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ][month - 1];

  String _averageResponse(Iterable<IncomingReportItem> items) {
    final hours = <int>[];
    for (final report in items) {
      if (report.createdAt == null) continue;
      // Response time is submission to first review; unreviewed reports
      // have no response yet.
      final end = report.reviewedAt;
      if (end != null) {
        hours.add(math.max(0, end.difference(report.createdAt!).inHours));
      }
    }
    if (hours.isEmpty) return 'Pending';
    return '${(hours.reduce((a, b) => a + b) / hours.length).round()}h';
  }

  String _assemblyLabel(Region? region, String? assembly) {
    if (assembly == null || assembly.trim().isEmpty) {
      return 'Assembly unassigned';
    }
    if (region != null) {
      for (final item in ghanaAssemblies[region] ?? const []) {
        if (item.name == assembly) return item.fullName;
      }
    }
    return assembly;
  }

  String _key(Region region, String assembly) => '${region.name}|$assembly';
  Region? _regionFromName(String? value) {
    for (final region in Region.values) {
      if (region.name == value) return region;
    }
    return null;
  }
}
