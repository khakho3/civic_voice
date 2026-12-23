import '../../../models/report_status.dart';
import '../../../utils/report_deadline.dart';

/// Status-based filter chips for MUN-006 — a strict subset of [ReportStatus]:
/// only statuses relevant once a report has moved past triage into active
/// maintenance work.
enum ActiveReportFilter {
  all('All'),
  dueThisWeek('Due this week'),
  overdue('Overdue'),
  assigned('Assigned', ReportStatus.assigned),
  inProgress('In Progress', ReportStatus.inProgress),
  pendingApproval('Awaiting Confirmation', ReportStatus.pendingApproval);

  const ActiveReportFilter(this.label, [this.status]);

  final String label;

  /// Null for the chips that aren't about a stage.
  final ReportStatus? status;

  /// Shown only when the API sends deadlines.
  bool get needsDeadlines => this == dueThisWeek || this == overdue;

  bool matches(ReportStatus stage, ReportDeadline? deadline) => switch (this) {
    all => true,
    dueThisWeek => deadline?.isDueThisWeek() ?? false,
    overdue => deadline?.overdue ?? false,
    _ => stage == status,
  };
}

enum ActiveReportSort {
  mostRecent('Most Recent'),
  highestProgress('Highest Progress'),
  lowestProgress('Lowest Progress');

  const ActiveReportSort(this.label);

  final String label;
}
