import 'package:flutter/material.dart';

import '../../../models/report_status.dart';
import '../../../utils/civic_date.dart';
import '../../../utils/report_deadline.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/api_client.dart';

/// A maintenance task's lifecycle state — what Dashboard/Assigned Tasks list
/// by, what Update Progress writes to, and what Task Details/Task Completed
/// both read back. One enum shared by every screen in the flow, replacing
/// four previously-separate, disconnected notions of "status" (a private
/// enum on Dashboard, a raw `String` on Assigned Tasks, a hardcoded label on
/// Task Details, another private enum on Update Progress) that had no way to
/// agree with each other.
///
/// Not simply [ReportStatus] (the citizen-facing report pipeline shared
/// across Citizen/Municipal/Ministry) — a task can be marked [failed]
/// (attempted, couldn't complete), which has no equivalent report-facing
/// state; [ReportStatus.rejected] means something different (the report
/// itself was invalid/duplicate). Colors are still deliberately the same
/// [AppColors] tokens [ReportStatus] uses for the states that do overlap
/// (assigned/inProgress/resolved), so the two read as the same visual
/// language even though they're separate types.
enum MaintenanceTaskStatus {
  assigned('Assigned', AppColors.statusAssigned),
  inProgress('In Progress', AppColors.statusInProgress),
  pendingApproval('Awaiting Confirmation', AppColors.statusPendingApproval),
  completed('Completed', AppColors.statusResolved),
  failed('Failed', AppColors.statusRejected);

  const MaintenanceTaskStatus(this.label, this.color);

  final String label;
  final Color color;

  /// The same stage as every other role sees it.
  ReportStatus get reportStatus => switch (this) {
    assigned => ReportStatus.assigned,
    inProgress => ReportStatus.inProgress,
    pendingApproval => ReportStatus.pendingApproval,
    completed => ReportStatus.resolved,
    failed => ReportStatus.rejected,
  };

  /// Text color for [color] rendered on its own low-alpha tint (badges) —
  /// mirrors [ReportStatus.badgeTextColor] exactly for the three states
  /// this shares the same underlying [AppColors] token with.
  Color badgeTextColor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      MaintenanceTaskStatus.assigned =>
        isDark ? const Color(0xFFC4B5FD) : const Color(0xFF7C3AED),
      MaintenanceTaskStatus.inProgress =>
        isDark ? const Color(0xFF7DD3FC) : const Color(0xFF0284C7),
      MaintenanceTaskStatus.pendingApproval =>
        isDark
            ? AppColors.statusPendingApprovalTextDark
            : AppColors.statusPendingApprovalTextLight,
      MaintenanceTaskStatus.completed => AppColors.statusResolved,
      MaintenanceTaskStatus.failed => AppColors.statusRejected,
    };
  }
}

/// One assigned maintenance task, threaded by [id] through the whole MNT
/// flow (Dashboard/Assigned Tasks list it → Task Details shows it → Update
/// Progress mutates its status/notes → Task Completed reads back the same
/// record) via [MaintenanceTaskDirectory] — replacing the previous four
/// screens' four independent hardcoded mock values (different titles,
/// different fake IDs, no shared identity), where tapping any task always
/// landed on the same static "Broken Street Light"/"#TASK-8821" regardless
/// of which one was tapped.
class MaintenanceTask {
  const MaintenanceTask({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.locationLabel,
    required this.latitude,
    required this.longitude,
    required this.status,
    required this.eta,
    required this.distanceLabel,
    required this.teamNote,
    required this.teamId,
    this.apiId,
    this.teamName,
    this.reportPhotoCount = 0,
    this.reportPhotoUrls = const [],
    this.resolutionPhotoUrls = const [],
    this.completionNotes,
    this.progressNotes,
    this.progressPercent,
    this.fieldIssueNotes,
    this.completedAtLabel,
    this.completedWeekday,
    this.createdAt,
    this.reviewedAt,
    this.assignedAt,
    this.deadline,
    this.startedAt,
    this.completionSubmittedAt,
    this.approvedAt,
    this.sendBackReason,
    this.sendBackCount = 0,
    this.lastCompletionPhotoCount,
    this.maintenanceContactPublicId,
    this.maintenanceContactName,
  });

  final String id;
  final String? apiId;
  final String title;
  final String description;
  final String category;
  final String locationLabel;
  final double latitude;
  final double longitude;

  final MaintenanceTaskStatus status;

  /// The [MaintenanceTeam.teamId] (see the Admin module's own
  /// `admin_maintenance_team_data.dart`) this task was assigned to — a
  /// Municipal Officer assigns a report to a whole team, not individual
  /// technicians, so every member of that team sees this same task.
  final String teamId;
  final String? teamName;

  /// Short field-facing label — e.g. "On site", "Today 2:30 PM".
  final String eta;

  final String distanceLabel;

  /// Short crew-status note shown on the Assigned Tasks card, e.g. "Team
  /// active - 2 members" or a scheduled time.
  final String teamNote;

  /// How many photos the citizen attached to the original report — shown
  /// as a placeholder-illustrated count on Task Details (no real photo
  /// storage/CDN yet), distinct from the completion evidence a technician
  /// captures in Update Progress.
  final int reportPhotoCount;
  final List<String> reportPhotoUrls;
  final List<String> resolutionPhotoUrls;

  /// Set once [status] reaches [MaintenanceTaskStatus.completed] or
  /// [MaintenanceTaskStatus.failed] — the work notes entered on Update
  /// Progress, read back verbatim on Task Completed.
  final String? completionNotes;
  final String? progressNotes;

  /// Server-kept share of the work done, 0 to 100, or null when not recorded.
  final int? progressPercent;

  /// A recorded obstacle keeps the server task open and editable.
  final String? fieldIssueNotes;

  /// Set alongside [completionNotes] — a display-ready timestamp label
  /// (mock data has no real clock to derive this from).
  final String? completedAtLabel;

  /// Preview-only day index, from 0 (Monday) to 6 (Sunday). The live
  /// dashboard derives the current week's counts from [approvedAt].
  final int? completedWeekday;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final DateTime? assignedAt;

  /// Null when the API doesn't send deadlines yet.
  final ReportDeadline? deadline;
  final DateTime? startedAt;
  final DateTime? completionSubmittedAt;
  final DateTime? approvedAt;
  final String? sendBackReason;
  final int sendBackCount;

  /// How many of the last [resolutionPhotoUrls] came with the newest
  /// completion. Null for one sent before the API recorded it.
  final int? lastCompletionPhotoCount;
  final String? maintenanceContactPublicId;
  final String? maintenanceContactName;

  bool get needsEvidence =>
      status != MaintenanceTaskStatus.completed &&
      status != MaintenanceTaskStatus.failed &&
      status != MaintenanceTaskStatus.pendingApproval;

  /// Whether this task's own fields mention [query] — used by Assigned
  /// Tasks' search field.
  bool matches(String query) {
    final normalizedQuery = query.toLowerCase().trim();
    if (normalizedQuery.isEmpty) return true;
    return [
      id,
      title,
      ?teamName,
      locationLabel,
      category,
      eta,
      distanceLabel,
      teamNote,
      status.label,
    ].any((value) => value.toLowerCase().contains(normalizedQuery));
  }

  MaintenanceTask copyWith({
    MaintenanceTaskStatus? status,
    String? completionNotes,
    String? progressNotes,
    int? progressPercent,
    String? fieldIssueNotes,
    String? completedAtLabel,
    int? completedWeekday,
    List<String>? resolutionPhotoUrls,
    DateTime? completionSubmittedAt,
    bool clearSendBack = false,
  }) {
    return MaintenanceTask(
      id: id,
      apiId: apiId,
      title: title,
      description: description,
      category: category,
      locationLabel: locationLabel,
      latitude: latitude,
      longitude: longitude,
      status: status ?? this.status,
      eta: eta,
      distanceLabel: distanceLabel,
      teamNote: teamNote,
      teamId: teamId,
      teamName: teamName,
      reportPhotoCount: reportPhotoCount,
      reportPhotoUrls: reportPhotoUrls,
      resolutionPhotoUrls: resolutionPhotoUrls ?? this.resolutionPhotoUrls,
      completionNotes: completionNotes ?? this.completionNotes,
      progressNotes: progressNotes ?? this.progressNotes,
      progressPercent: progressPercent ?? this.progressPercent,
      fieldIssueNotes: fieldIssueNotes ?? this.fieldIssueNotes,
      completedAtLabel: completedAtLabel ?? this.completedAtLabel,
      completedWeekday: completedWeekday ?? this.completedWeekday,
      createdAt: createdAt,
      reviewedAt: reviewedAt,
      assignedAt: assignedAt,
      deadline: deadline,
      startedAt: startedAt,
      completionSubmittedAt:
          completionSubmittedAt ?? this.completionSubmittedAt,
      approvedAt: approvedAt,
      sendBackReason: clearSendBack ? null : sendBackReason,
      sendBackCount: sendBackCount,
      // Photos passed here replace the list, so they are all from now.
      lastCompletionPhotoCount:
          resolutionPhotoUrls?.length ?? lastCompletionPhotoCount,
      maintenanceContactPublicId: maintenanceContactPublicId,
      maintenanceContactName: maintenanceContactName,
    );
  }

  factory MaintenanceTask.fromApi(Map<String, dynamic> json) {
    final status = json['status'] as String?;
    if (![
      'ASSIGNED',
      'IN_PROGRESS',
      'PENDING_APPROVAL',
      'RESOLVED',
    ].contains(status)) {
      throw const FormatException('Unsupported maintenance status');
    }
    final failed = (json['maintenanceFailureNotes'] as String?)?.trim();
    final createdAt = DateTime.tryParse(json['createdAt'] as String? ?? '');
    final updatedAt = DateTime.tryParse(json['updatedAt'] as String? ?? '');
    final lastChangeAt = updatedAt ?? createdAt;
    final photos = (json['photoUrls'] as List? ?? const <dynamic>[])
        .whereType<String>()
        .map(ApiClient.assetUrl)
        .toList();
    final resolutionPhotos =
        (json['resolutionPhotoUrls'] as List? ?? const <dynamic>[])
            .whereType<String>()
            .map(ApiClient.assetUrl)
            .toList();
    return MaintenanceTask(
      apiId: json['id'] as String?,
      id: json['publicReference'] as String? ?? json['id'] as String,
      title: json['title'] as String? ?? 'Untitled task',
      description: (json['description'] as String?)?.trim() ?? '',
      category: json['category'] as String? ?? 'General',
      locationLabel: json['location'] as String? ?? 'Location unavailable',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0,
      status: switch (status) {
        'RESOLVED' => MaintenanceTaskStatus.completed,
        'IN_PROGRESS' => MaintenanceTaskStatus.inProgress,
        'PENDING_APPROVAL' => MaintenanceTaskStatus.pendingApproval,
        'ASSIGNED' => MaintenanceTaskStatus.assigned,
        _ => throw const FormatException('Unsupported maintenance status'),
      },
      eta: switch (status) {
        'ASSIGNED' => 'Awaiting dispatch',
        'PENDING_APPROVAL' => 'Awaiting municipal confirmation',
        'RESOLVED' => 'Completed',
        _ => 'Work underway',
      },
      distanceLabel: 'Open map for directions',
      teamNote: lastChangeAt == null
          ? 'Update time not recorded'
          : 'Updated ${formatCivicTimestamp(lastChangeAt)}',
      teamId: json['assignedTeamId'] as String? ?? 'unassigned-team',
      teamName: json['assignedTeamName'] as String?,
      reportPhotoCount: photos.length,
      reportPhotoUrls: photos,
      resolutionPhotoUrls: resolutionPhotos,
      completionNotes: json['resolutionNotes'] as String?,
      progressNotes: (json['maintenanceProgressNotes'] as String?)?.trim(),
      progressPercent: _progressPercentFrom(json['progressPercent']),
      fieldIssueNotes: failed?.isNotEmpty == true ? failed : null,
      completedAtLabel: status == 'PENDING_APPROVAL'
          ? formatCivicTimestamp(
              DateTime.tryParse(json['completionSubmittedAt'] as String? ?? ''),
            )
          : status == 'RESOLVED'
          ? formatCivicTimestamp(
              DateTime.tryParse(json['approvedAt'] as String? ?? ''),
            )
          : updatedAt == null
          ? null
          : formatCivicTimestamp(updatedAt),
      createdAt: createdAt,
      reviewedAt: DateTime.tryParse(json['reviewedAt'] as String? ?? ''),
      assignedAt: DateTime.tryParse(json['assignedAt'] as String? ?? ''),
      deadline: ReportDeadline.fromApi(json),
      startedAt: DateTime.tryParse(json['startedAt'] as String? ?? ''),
      completionSubmittedAt: DateTime.tryParse(
        json['completionSubmittedAt'] as String? ?? '',
      ),
      approvedAt: DateTime.tryParse(json['approvedAt'] as String? ?? ''),
      sendBackReason: json['sendBackReason'] as String?,
      sendBackCount: (json['sendBackCount'] as num?)?.toInt() ?? 0,
      lastCompletionPhotoCount: (json['lastCompletionPhotoCount'] as num?)
          ?.toInt(),
      maintenanceContactPublicId:
          (json['maintenanceContact'] as Map<String, dynamic>?)?['publicId']
              as String?,
      maintenanceContactName:
          (json['maintenanceContact'] as Map<String, dynamic>?)?['fullName']
              as String?,
    );
  }
}

List<int> maintenanceWeeklyCompletionCounts(
  Iterable<MaintenanceTask> tasks, {
  required DateTime now,
}) {
  final today = now.toUtc();
  final midnight = DateTime.utc(today.year, today.month, today.day);
  final monday = midnight.subtract(
    Duration(days: today.weekday - DateTime.monday),
  );
  final counts = List<int>.filled(7, 0);
  for (final task in tasks) {
    if (task.status != MaintenanceTaskStatus.completed) continue;
    final approvedAt = task.approvedAt?.toUtc();
    if (approvedAt != null) {
      if (!approvedAt.isBefore(monday) && !approvedAt.isAfter(today)) {
        counts[approvedAt.weekday - DateTime.monday] += 1;
      }
    } else {
      final previewDay = task.completedWeekday;
      if (task.apiId == null &&
          previewDay != null &&
          previewDay >= 0 &&
          previewDay < counts.length) {
        counts[previewDay] += 1;
      }
    }
  }
  return List<int>.unmodifiable(counts);
}

/// Placeholder content matching the approved MNT-00x designs, used until the
/// Cloud Firestore-backed task assignment service is wired up. Five tasks —
/// enough to give Dashboard's weekly-completion chart and Assigned Tasks'
/// status filter real variety, rather than the 2-5 disconnected entries
/// the four screens each hardcoded separately before.
List<MaintenanceTask> mockMaintenanceTasks() {
  return const [
    MaintenanceTask(
      id: 'MNT-1001',
      title: 'Broken Street Light at Main Ave',
      description:
          'Light flickers and creates safety hazard for pedestrians and '
          'vehicles at night.',
      category: 'Street Lighting',
      locationLabel: '242 Main Avenue, Central District',
      latitude: 6.6885,
      longitude: -1.6244,
      status: MaintenanceTaskStatus.inProgress,
      eta: 'On site',
      distanceLabel: '1.2 km',
      teamNote: 'Team active - 2 members',
      teamId: 'TEAM-0001',
      reportPhotoCount: 2,
    ),
    MaintenanceTask(
      id: 'MNT-1002',
      title: 'Pothole Repair Request',
      description:
          'Deep pothole spanning both lanes, drivers swerving to avoid it.',
      category: 'Road Repair',
      locationLabel: 'Elm Street & 4th Cross',
      latitude: 6.6961,
      longitude: -1.6172,
      status: MaintenanceTaskStatus.assigned,
      eta: 'Today 2:30 PM',
      distanceLabel: '3.8 km',
      teamNote: 'Today, 2:30 PM',
      teamId: 'TEAM-0001',
      reportPhotoCount: 1,
    ),
    MaintenanceTask(
      id: 'MNT-1003',
      title: 'Oak St Pothole',
      description: 'Shallow pothole reported near the downtown crossing.',
      category: 'Road Repair',
      locationLabel: '1242 Oak Street, Downtown',
      latitude: 6.6801,
      longitude: -1.6265,
      status: MaintenanceTaskStatus.assigned,
      eta: 'Tomorrow 9:00 AM',
      distanceLabel: '2.1 km',
      teamNote: 'Tomorrow, 9:00 AM',
      teamId: 'TEAM-0001',
      reportPhotoCount: 1,
    ),
    MaintenanceTask(
      id: 'MNT-1004',
      title: 'Hydrant Maintenance',
      description: 'Routine inspection and valve service for fire hydrant.',
      category: 'Utilities',
      locationLabel: 'West Park Perimeter',
      latitude: 6.6878,
      longitude: -1.6321,
      status: MaintenanceTaskStatus.completed,
      eta: 'Completed',
      distanceLabel: '0.9 km',
      teamNote: 'Closed out',
      teamId: 'TEAM-0001',
      completionNotes:
          'Valve serviced and pressure-tested. No leaks found; hydrant '
          'returned to full service.',
      completedAtLabel: 'Oct 10, 11:15 AM',
      completedWeekday: 4,
    ),
    MaintenanceTask(
      id: 'MNT-1005',
      title: 'Street Light Follow-up',
      description: 'Second visit to confirm the earlier ballast repair held.',
      category: 'Street Lighting',
      locationLabel: 'Maple Ave & 5th Crossing',
      latitude: 6.6999,
      longitude: -1.6211,
      status: MaintenanceTaskStatus.completed,
      eta: 'Completed',
      distanceLabel: '1.6 km',
      teamNote: 'Closed out',
      teamId: 'TEAM-0001',
      completionNotes:
          'Ballast replacement confirmed stable. Light cycling normally '
          'across three consecutive nights.',
      completedAtLabel: 'Oct 12, 07:40 PM',
      completedWeekday: 2,
    ),
  ];
}

int? _progressPercentFrom(Object? value) =>
    value is int && value >= 0 && value <= 100 ? value : null;
