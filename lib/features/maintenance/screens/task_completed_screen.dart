import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/report_detail.dart';
import '../models/maintenance_task.dart';
import '../services/maintenance_task_directory.dart';

/// MNT-005: the end of Update Progress (Figma 59:1730). Work goes to a
/// municipal officer first, so it is "sent", not "completed", until they
/// approve it.
class TaskCompletedScreen extends StatelessWidget {
  const TaskCompletedScreen({
    super.key,
    required this.task,
    required this.onViewTask,
    required this.onBackToTasks,
  });

  final MaintenanceTask task;
  final VoidCallback onViewTask;
  final VoidCallback onBackToTasks;

  @override
  Widget build(BuildContext context) =>
      ValueListenableBuilder<List<MaintenanceTask>>(
        valueListenable: MaintenanceTaskDirectory.instance.tasks,
        builder: (context, _, _) {
          final current =
              MaintenanceTaskDirectory.instance.taskById(task.id) ?? task;
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) onBackToTasks();
            },
            child: ReportPage(
              title: 'Task ${current.id}',
              onBack: onBackToTasks,
              state: _outcome(current),
            ),
          );
        },
      );

  Widget _outcome(MaintenanceTask task) {
    final (title, message) = switch (task.status) {
      MaintenanceTaskStatus.pendingApproval => (
        'Sent for approval',
        "A municipal officer checks it next. You'll be notified if it is sent back.",
      ),
      MaintenanceTaskStatus.completed => (
        'Task completed',
        'An officer approved the work.',
      ),
      MaintenanceTaskStatus.failed => ('Marked as failed', null),
      // A task with no outcome yet must not read as finished.
      _ => (null, null),
    };
    if (title == null) {
      return ReportStateView(
        icon: AppIcons.empty,
        title: 'Not finished yet',
        message: 'Open the task to update it.',
        actionLabel: 'View task',
        onAction: onViewTask,
        secondLabel: 'Back to my tasks',
        onSecond: onBackToTasks,
      );
    }
    final failed = task.status == MaintenanceTaskStatus.failed;
    return ReportDone(
      icon: failed ? AppIcons.close : AppIcons.sent,
      failed: failed,
      title: title,
      message: message,
      reference: 'Task ${task.id}',
      actions: [
        ReportAction(
          'Back to my tasks',
          style: ReportActionStyle.secondary,
          onPressed: onBackToTasks,
        ),
        ReportAction('View task', onPressed: onViewTask),
      ],
    );
  }
}
