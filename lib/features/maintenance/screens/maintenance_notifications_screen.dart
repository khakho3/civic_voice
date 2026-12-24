import 'package:firebase_core/firebase_core.dart';
import '../../../models/app_role.dart';
import '../../../widgets/notification_inbox_panel.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/notification_directory.dart';
import '../../../widgets/detail_header.dart';
import '../../../widgets/notification_list_view.dart';
import '../../admin/services/admin_maintenance_team_directory.dart';
import '../services/maintenance_task_directory.dart';

/// Maintenance notifications for assignments and task-state changes within
/// the signed-in technician's exact team.
class MaintenanceNotificationsScreen extends StatefulWidget {
  const MaintenanceNotificationsScreen({
    super.key,
    this.onBack,
    this.onOpenTask,
  });

  final VoidCallback? onBack;

  /// Opens Task Details for the tapped notification's task.
  final ValueChanged<String>? onOpenTask;

  @override
  State<MaintenanceNotificationsScreen> createState() =>
      _MaintenanceNotificationsScreenState();
}

class _MaintenanceNotificationsScreenState
    extends State<MaintenanceNotificationsScreen> {
  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isEmpty) {
      NotificationDirectory.instance.markAllRead(
      NotificationDirectory.instance.forMaintenance().map((n) => n.id),
    );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: AnimatedBuilder(
              animation: Listenable.merge([
                MaintenanceTaskDirectory.instance.tasks,
                MaintenanceTeamDirectory.instance.teams,
                NotificationDirectory.instance.readIds,
                NotificationDirectory.instance.dismissedIds,
              ]),
              builder: (context, _) {
                final notifications = NotificationDirectory.instance
                    .forMaintenance();
                if (Firebase.apps.isNotEmpty) {
                  return NotificationInboxPanel(role: AppRole.maintenanceTeam, topOffset: DetailHeader.topInset(context), padding: EdgeInsets.fromLTRB(AppSpacing.md, DetailHeader.topInset(context) + AppSpacing.md, AppSpacing.md, AppSpacing.xl));
                }
                return NotificationListView(
                  notifications: notifications,
                  emptyTitle: 'No notifications yet',
                  emptyMessage: 'Team task updates will appear here.',
                  padding: EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    DetailHeader.topInset(context) + AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.xl,
                  ),
                  onTap: (notification) {
                    final taskId = notification.referenceId;
                    if (taskId != null) widget.onOpenTask?.call(taskId);
                  },
                  onClearAll: () => NotificationDirectory.instance.clearAll(
                    notifications.map((n) => n.id),
                  ),
                  onRefresh: MaintenanceTaskDirectory.instance.refresh,
                  topOffset: DetailHeader.topInset(context),
                );
              },
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: DetailHeader(title: 'Notifications', onBack: widget.onBack),
          ),
        ],
      ),
    );
  }
}
