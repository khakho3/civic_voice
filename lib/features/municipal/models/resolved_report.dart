import '../../../utils/civic_date.dart';
import '../../../utils/report_text.dart';
import 'incoming_report.dart';
import '../../../models/report_status.dart';

/// A single resolved report shown on MUN-008 Resolved Reports (list card
/// and its Resolution Details drill-down).
class ResolvedReportItem {
  const ResolvedReportItem({
    required this.referenceId,
    required this.title,
    this.latitude,
    this.longitude,
    required this.locationLabel,
    required this.resolvedDate,
    required this.resolvedTimeLabel,
    required this.durationDays,
    required this.slaPercent,
    required this.evidencePhotoCount,
    required this.resolutionNote,
    this.evidencePhotoUrls = const [],
    this.rejectionCategory,
    this.status = ReportStatus.resolved,
    this.description = '',
    this.category,
    this.teamName,
    this.photoUrl,
    this.closedDayRecorded = true,
    this.noteRecorded = true,
    this.report,
  });

  final double? latitude;
  final double? longitude;
  final String referenceId;
  final String title;
  final String locationLabel;

  /// Real [DateTime] (not a fixed string) so "This Week"/"This Month" can
  /// filter against it honestly, and so the mock data doesn't read as
  /// stale if this app is still being tested months after these lines were
  /// written — computed relative to [DateTime.now] in [mock].
  final DateTime resolvedDate;

  /// Time-of-day the resolution was logged, e.g. "2:45 PM" — kept as a
  /// plain string since it's flavor detail, not something anything filters
  /// or sorts on.
  final String resolvedTimeLabel;

  final int durationDays;
  final int slaPercent;
  final int evidencePhotoCount;
  final String resolutionNote;
  final List<String> evidencePhotoUrls;
  final ReportStatus status;
  final String? rejectionCategory;

  final String description;
  final String? category;
  final String? teamName;
  final String? photoUrl;

  /// False when [resolvedDate] is only the closest time on record.
  final bool closedDayRecorded;

  /// False when [resolutionNote] only says that none was written.
  final bool noteRecorded;

  /// The whole report this row stands for. Null in the preview's samples.
  final IncomingReportItem? report;

  /// "fixed 30 Nov" or "rejected 30 Nov". Null when no day was recorded.
  String? get closedOn => closedDayRecorded
      ? '${isRejected ? 'rejected' : 'fixed'} ${civicDayWord(resolvedDate)}'
      : null;

  bool get isRejected => status == ReportStatus.rejected;

  factory ResolvedReportItem.fromReport(IncomingReportItem report) {
    final resolvedAt =
        report.rejectedAt ??
        report.approvedAt ??
        report.updatedAt ??
        DateTime.now();
    final createdAt = report.createdAt ?? resolvedAt;
    final duration = resolvedAt.difference(createdAt).inDays;
    return ResolvedReportItem(
      report: report,
      referenceId: report.referenceId,
      latitude: report.latitude,
      longitude: report.longitude,
      title: report.title,
      locationLabel: report.locationLabel,
      resolvedDate: resolvedAt,
      resolvedTimeLabel: formatCivicTime(resolvedAt),
      durationDays: duration < 1 ? 1 : duration,
      slaPercent: duration <= 3 ? 100 : 0,
      evidencePhotoCount: report.status == ReportStatus.rejected
          ? report.photoUrls.length
          : report.resolutionPhotoUrls.length,
      resolutionNote: report.status == ReportStatus.rejected
          ? report.rejectionReason ?? 'No rejection reason was recorded.'
          : report.resolutionNotes ?? 'No resolution note was provided.',
      evidencePhotoUrls: report.status == ReportStatus.rejected
          ? report.photoUrls
          : report.resolutionPhotoUrls,
      status: report.status,
      rejectionCategory: report.rejectionCategory,
      description: report.description,
      category: report.category.label,
      teamName: report.teamName,
      photoUrl: report.photoUrl,
      closedDayRecorded:
          (report.status == ReportStatus.rejected
              ? report.rejectedAt
              : report.approvedAt) !=
          null,
      noteRecorded:
          recordedText(
            report.status == ReportStatus.rejected
                ? report.rejectionReason
                : report.resolutionNotes,
          ) !=
          null,
    );
  }

  /// Placeholder content matching the approved MUN-008 design, used until
  /// the Cloud Firestore-backed service (Issue 03 dependency) is wired up.
  ///
  /// The approved frame showed three reports with `MUN-002`/`MUN-003`/
  /// `MUN-004` as report references — this project's own screen spec
  /// numbering (MUN-001 through MUN-009), not a report ID format used
  /// anywhere else in the app. Same category of mockup slip already
  /// corrected on Assign Team/Active Reports/Report Progress, so these are
  /// given proper `REQ-` identifiers here too. None of them is the pothole
  /// report followed through the rest of the flow (REQ-8421) — it's still
  /// "In Progress" on Report Progress, not resolved yet, so it wouldn't
  /// belong in this list.
  ///
  /// Two more entries beyond the approved frame's three were added so the
  /// list actually overflows a real device's viewport once the header/stats
  /// chrome collapses — with only three short cards there wasn't enough
  /// content to meaningfully exercise the scroll-collapse behavior at all.
  static List<ResolvedReportItem> mock() {
    final now = DateTime.now();
    return [
      ResolvedReportItem(
        referenceId: 'REQ-8355',
        title: 'Streetlight Outage — 4th Ave',
        locationLabel: '1240 Main St',
        resolvedDate: now.subtract(const Duration(days: 2)),
        resolvedTimeLabel: '2:45 PM',
        durationDays: 2,
        slaPercent: 98,
        evidencePhotoCount: 2,
        resolutionNote: 'Technician completed repair and tested.',
      ),
      ResolvedReportItem(
        referenceId: 'REQ-8244',
        title: 'Pothole Cluster — Elm Rd',
        locationLabel: '88 Elm Rd',
        resolvedDate: now.subtract(const Duration(days: 4)),
        resolvedTimeLabel: '11:20 AM',
        durationDays: 3,
        slaPercent: 95,
        evidencePhotoCount: 2,
        resolutionNote: 'Potholes filled and resurfaced.',
      ),
      ResolvedReportItem(
        referenceId: 'REQ-8201',
        title: 'Graffiti Removal — Bridge',
        locationLabel: 'Riverside Bridge',
        resolvedDate: now.subtract(const Duration(days: 9)),
        resolvedTimeLabel: '9:00 AM',
        durationDays: 1,
        slaPercent: 100,
        evidencePhotoCount: 1,
        resolutionNote: 'Graffiti pressure-washed and surface sealed.',
      ),
      ResolvedReportItem(
        referenceId: 'REQ-8155',
        title: 'Fallen Tree Branch — Oak Park',
        locationLabel: 'Oak Park, North Entrance',
        resolvedDate: now.subtract(const Duration(days: 13)),
        resolvedTimeLabel: '3:30 PM',
        durationDays: 1,
        slaPercent: 100,
        evidencePhotoCount: 2,
        resolutionNote: 'Branch removed and pathway cleared.',
      ),
      ResolvedReportItem(
        referenceId: 'REQ-8092',
        title: 'Broken Sidewalk — 2nd St',
        locationLabel: '412 2nd St',
        resolvedDate: now.subtract(const Duration(days: 20)),
        resolvedTimeLabel: '10:15 AM',
        durationDays: 4,
        slaPercent: 90,
        evidencePhotoCount: 3,
        resolutionNote: 'Sidewalk slab replaced and leveled.',
      ),
    ];
  }
}

/// Filter chips for Closed Reports.
enum ResolvedReportFilter {
  all('All'),
  resolved('Resolved', ReportStatus.resolved),
  rejected('Rejected', ReportStatus.rejected);

  const ResolvedReportFilter(this.label, [this.status]);

  final String label;

  /// Null keeps every closed report.
  final ReportStatus? status;
}
