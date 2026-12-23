import '../../../utils/civic_date.dart';
import '../../../models/region.dart';
import '../../../models/report_status.dart';

export '../../../models/report_status.dart';

/// Status chips on the Ministry's report list. Open is every report still
/// being worked on.
enum ReportStatusFilter {
  all('All'),
  open('Open'),
  resolved('Resolved');

  const ReportStatusFilter(this.label);

  final String label;

  bool matches(ReportStatus status) => switch (this) {
    all => true,
    open => status != ReportStatus.resolved && status != ReportStatus.rejected,
    resolved => status == ReportStatus.resolved,
  };
}

/// One read-only report in the Ministry overview.
class ReportSummaryItem {
  const ReportSummaryItem({
    required this.title,
    required this.municipality,
    required this.region,
    required this.category,
    required this.status,
    required this.dateLabel,
    this.apiId,
    this.referenceId,
    this.createdAt,
    this.description,
  });

  /// The report's server id, when it came from the API (for its history).
  final String? apiId;

  final String title;
  final String municipality;
  final Region? region;
  final String category;
  final ReportStatus status;
  final String dateLabel;
  final String? referenceId;
  final DateTime? createdAt;
  final String? description;

  String get key => apiId ?? referenceId ?? title;

  /// The day it was reported.
  String get day => createdAt == null ? dateLabel : formatCivicDay(createdAt!);

  bool matchesSearch(String query) {
    if (query.isEmpty) return true;
    final normalized = query.trim().toLowerCase();
    return (referenceId ?? '').toLowerCase().contains(normalized) ||
        title.toLowerCase().contains(normalized) ||
        municipality.toLowerCase().contains(normalized) ||
        category.toLowerCase().contains(normalized);
  }
}

/// Data backing MIN-004 Reports Overview.
///
/// Production callers must provide this from a genuine report source. Test
/// fixtures are supplied by tests rather than embedded in the module.
class MinistryReportsData {
  const MinistryReportsData({required this.reports});

  final List<ReportSummaryItem> reports;
}
