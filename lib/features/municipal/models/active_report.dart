import '../../../models/report_status.dart';

/// Status-based filter chips for MUN-006 — a strict subset of [ReportStatus]:
/// only statuses relevant once a report has moved past triage into active
/// maintenance work.
enum ActiveReportFilter {
  all('All'),
  assigned('Assigned', ReportStatus.assigned),
  inProgress('In Progress', ReportStatus.inProgress),
  pendingApproval('Awaiting Confirmation', ReportStatus.pendingApproval);

  const ActiveReportFilter(this.label, [this.status]);

  final String label;

  /// Null keeps every active report.
  final ReportStatus? status;
}

enum ActiveReportSort {
  mostRecent('Most Recent'),
  highestProgress('Highest Progress'),
  lowestProgress('Lowest Progress');

  const ActiveReportSort(this.label);

  final String label;
}
