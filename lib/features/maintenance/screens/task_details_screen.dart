import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/report_status.dart';
import '../../../utils/report_steps.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/app_message.dart';
import '../../../widgets/report_deadline_card.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_location_map_screen.dart';
import '../../../widgets/report_rows.dart';
import '../models/maintenance_task.dart';
import '../services/maintenance_task_directory.dart';
import '../widgets/maintenance_task_access.dart';
import '../widgets/team_status_card.dart';

/// MNT-003: one job for the crew (Figma 59:1564, 59:1611). Where it is comes
/// before how far it has come.
class TaskDetailsScreen extends StatelessWidget {
  const TaskDetailsScreen({
    super.key,
    required this.task,
    this.onBack,
    this.onUpdateProgress,
  });

  final MaintenanceTask task;
  final VoidCallback? onBack;
  final VoidCallback? onUpdateProgress;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<List<MaintenanceTask>>(
        valueListenable: MaintenanceTaskDirectory.instance.tasks,
        builder: (context, _, _) => _page(
          context,
          MaintenanceTaskDirectory.instance.taskById(task.id) ?? task,
        ),
      );

  Widget _page(BuildContext context, MaintenanceTask task) {
    final pending = task.status == MaintenanceTaskStatus.pendingApproval;
    final inProgress = task.status == MaintenanceTaskStatus.inProgress;
    final completed = task.status == MaintenanceTaskStatus.completed;
    final failed = task.status == MaintenanceTaskStatus.failed;
    final sentBack = task.sendBackReason?.trim() ?? '';
    final problem = task.fieldIssueNotes?.trim() ?? '';
    final located =
        ReportLocationMapScreen.valid(task.latitude, task.longitude) &&
        !(task.latitude == 0 && task.longitude == 0);
    return ReportPage(
      title: 'Task ${task.id}',
      onBack: onBack,
      main: [
        ReportHead(
          title: task.title,
          place: task.locationLabel,
          statusLabel: task.status.label,
          statusColor: task.status.color,
          description: task.description,
          facts: [
            task.category,
            recordedText(
              MaintenanceTaskDirectory.instance.teamForTask(task)?.name ??
                  task.teamName,
            ),
          ],
        ),
        if (pending)
          const ReportNoticeCard(
            icon: AppIcons.statusPendingApproval,
            title: 'Sent for approval',
            message: "You can't update it until the officer responds.",
          ),
        if (inProgress && sentBack.isNotEmpty)
          ReportNoticeCard(
            icon: AppIcons.statusSentBack,
            title: task.sendBackCount > 1
                ? 'Sent back ${task.sendBackCount} times'
                : 'Sent back to you',
            message: sentBack,
            next: 'Fix it, then submit it again.',
          ),
        if (task.deadline?.label() != null)
          ReportDeadlineCard(deadline: task.deadline!),
        ReportPlaceCard(
          place: task.locationLabel,
          latitude: located ? task.latitude : null,
          longitude: located ? task.longitude : null,
          onDirections: () => _directions(context, task, located: located),
          onOpenMap: () => _openMap(context, task),
        ),
        ReportJourney(
          steps: reportSteps(
            status: _reportStatus(task.status),
            times: {
              ReportStatus.submitted: task.createdAt,
              ReportStatus.underReview: task.reviewedAt,
              ReportStatus.assigned: task.assignedAt,
              ReportStatus.inProgress: task.startedAt,
              ReportStatus.pendingApproval: task.completionSubmittedAt,
              ReportStatus.resolved: task.approvedAt,
            },
            note: inProgress ? task.progressNotes : null,
            rejectedLabel: 'Marked as failed',
          ),
          percent: completed ? null : task.progressPercent,
          historyId: task.apiId,
          reloadKey: task.status,
        ),
      ],
      side: [
        if (problem.isNotEmpty)
          PaneCard(
            icon: AppIcons.warning,
            title: inProgress ? 'Problem on site' : 'Earlier problem on site',
            children: [PaneLead(problem)],
          ),
        ReportPhotosCard(
          task.reportPhotoUrls,
          empty: 'The reporter sent no photos.',
        ),
        ?_work(task),
      ],
      actions: [
        if (pending)
          const ReportAction('Waiting for approval', onPressed: null)
        else if (!completed && !failed)
          ReportAction('Update progress', onPressed: onUpdateProgress),
      ],
      // Only the team lead and the members they choose can update a task; the
      // rest of the crew read why instead of finding a dead button.
      actionsGate: pending ? null : (buttons) => CrewUpdateGate(child: buttons),
    );
  }

  /// The photos and notes the team sent in. Work that came back is only the
  /// earlier attempt, so it says so.
  Widget? _work(MaintenanceTask task) {
    final open =
        task.status == MaintenanceTaskStatus.assigned ||
        task.status == MaintenanceTaskStatus.inProgress;
    final photos = open
        ? task.resolutionPhotoUrls
        : splitCompletionPhotos(
            task.resolutionPhotoUrls,
            task.sendBackCount,
            task.lastCompletionPhotoCount,
          ).current;
    if (open && photos.isEmpty) return null;
    final completed = task.status == MaintenanceTaskStatus.completed;
    return FinishedWorkCard(
      title: open
          ? 'Earlier submission'
          : completed
          ? 'Resolution'
          : 'Finished work',
      photos: photos,
      notes: task.completionNotes,
      before: open ? null : task.reportPhotoUrls.firstOrNull,
      detail: completed && task.approvedAt != null
          ? 'Closed ${civicMomentWord(task.approvedAt!)}'
          : null,
    );
  }

  void _openMap(BuildContext context, MaintenanceTask task) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        // Membership is checked again, as on the task itself.
        builder: (context) => MaintenanceTaskAccess(
          taskId: task.id,
          onBack: () => Navigator.of(context).maybePop(),
          builder: (_, current) => ReportLocationMapScreen(
            latitude: current.latitude,
            longitude: current.longitude,
            label: current.locationLabel,
          ),
        ),
      ),
    );
  }

  /// Hands the place to the phone's own maps app. Apple's link opens that
  /// app's chooser; Android offers every app that handles `geo:`.
  Future<void> _directions(
    BuildContext context,
    MaintenanceTask task, {
    required bool located,
  }) async {
    final place = Uri.encodeComponent(task.locationLabel);
    final point = '${task.latitude},${task.longitude}';
    final uri = Uri.parse(
      defaultTargetPlatform == TargetPlatform.iOS
          ? located
                ? 'https://maps.apple.com/?ll=$point&q=$place'
                : 'https://maps.apple.com/?q=$place'
          : located
          ? 'geo:$point?q=$point($place)'
          : 'geo:0,0?q=$place',
    );
    var launched = false;
    try {
      launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      showAppMessage(
        context,
        'Could not open a maps app on this device.',
        tone: AppMessageTone.error,
      );
    }
  }
}

ReportStatus _reportStatus(MaintenanceTaskStatus status) => switch (status) {
  MaintenanceTaskStatus.assigned => ReportStatus.assigned,
  MaintenanceTaskStatus.inProgress => ReportStatus.inProgress,
  MaintenanceTaskStatus.pendingApproval => ReportStatus.pendingApproval,
  MaintenanceTaskStatus.completed => ReportStatus.resolved,
  MaintenanceTaskStatus.failed => ReportStatus.rejected,
};
