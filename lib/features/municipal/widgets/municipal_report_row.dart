import '../../../utils/civic_date.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/report_rows.dart';
import '../models/incoming_report.dart';

/// A staff report as one list row. Pass what differs from the usual place and
/// received time.
ReportRowData municipalRow(
  IncomingReportItem report, {
  String? place,
  String? when,
}) => ReportRowData.of(
  report.status,
  id: report.referenceId,
  title: report.title,
  photo: report.photoUrl,
  place: place ?? recordedText(report.locationLabel),
  when:
      when ??
      (report.createdAt == null
          ? recordedText(report.timeAgo)
          : formatCivicWhen(report.createdAt!)),
);
