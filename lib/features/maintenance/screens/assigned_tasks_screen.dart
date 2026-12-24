import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../utils/report_deadline.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/deadline_tag.dart';
import '../../../widgets/report_location_map_screen.dart';
import '../../../widgets/report_rows.dart';
import '../models/maintenance_task.dart';
import '../services/maintenance_task_directory.dart';
import '../widgets/maintenance_assignment_notice.dart';
import '../widgets/maintenance_scaffold.dart';
import '../widgets/returned_work_notice.dart';
import '../../../widgets/service_problem_view.dart';
import '../../../services/startup_connection.dart';

/// MNT-002 — Maintenance Team Assigned Tasks.
class AssignedTasksScreen extends StatefulWidget {
  const AssignedTasksScreen({
    super.key,
    this.refreshTasks,
    this.onNavigateToDashboard,
    this.onNavigateToProfile,
    this.onNavigateToTeam,
    this.onNotificationsTap,
    this.onOpenTaskDetails,
    this.onUpdateTask,
    this.initialState = AppScreenState.success,
  });

  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToProfile;
  final VoidCallback? onNavigateToTeam;

  /// Opens Maintenance Notifications — wired to the header's bell icon.
  final VoidCallback? onNotificationsTap;

  /// Opens Task Details for the tapped task, by [MaintenanceTask.id].
  final ValueChanged<String>? onOpenTaskDetails;

  /// Opens Update Progress from the pane beside the list.
  final ValueChanged<String>? onUpdateTask;
  final AppScreenState initialState;

  /// Optional data source override for hosted previews and deterministic checks.
  final Future<void> Function()? refreshTasks;

  @override
  State<AssignedTasksScreen> createState() => _AssignedTasksScreenState();
}

class _AssignedTasksScreenState extends State<AssignedTasksScreen> {
  late AppScreenState _state = widget.initialState;
  bool _manualRefresh = false;
  String _query = '';
  _TaskFilter _filter = _TaskFilter.all;

  @override
  Widget build(BuildContext context) {
    return MaintenanceScaffold(
      selectedTab: MaintenanceTab.tasks,
      onNotificationsTap: widget.onNotificationsTap,
      onTabSelected: (tab) {
        if (tab == MaintenanceTab.dashboard) {
          widget.onNavigateToDashboard?.call();
        }
        if (tab == MaintenanceTab.profile) widget.onNavigateToProfile?.call();
        if (tab == MaintenanceTab.team) widget.onNavigateToTeam?.call();
      },
      body: GhanaRefreshIndicator(
        onRefresh: _reload,
        // The header paints on top of this body (a later sibling in
        // MaintenanceScaffold's own Stack), so without this the pull
        // indicator would grow in from behind it.
        topOffset: MaintenanceScaffold.contentPadding(context).top,
        child: ListenableBuilder(
          listenable: Listenable.merge([
            MaintenanceTaskDirectory.instance.tasks,
            MaintenanceTaskDirectory.instance.loading,
            MaintenanceTaskDirectory.instance.error,
            MaintenanceTaskDirectory.instance.profile,
            StartupConnection.instance.unreachable,
          ]),
          builder: (context, _) => _buildBody(
            context,
            MaintenanceTaskDirectory.instance.tasks.value,
          ),
        ),
      ),
    );
  }

  /// From a button: the page or the message bar says how it went.
  Future<void> _retry() => refreshOrSay(context, _reload, retry: _retry);

  Future<void> _reload() async {
    if (_manualRefresh) return;
    setState(() {
      _manualRefresh = true;
      if (MaintenanceTaskDirectory.instance.nothingLoaded) {
        _state = AppScreenState.error;
      }
    });
    try {
      await (widget.refreshTasks ??
          MaintenanceTaskDirectory.instance.refresh)();
      if (mounted) setState(() => _state = AppScreenState.success);
    } catch (_) {
      // Tasks loaded before stay on screen; the message bar says the rest.
      if (mounted && !MaintenanceTaskDirectory.instance.hasLiveSnapshot) {
        setState(() => _state = AppScreenState.error);
      }
      rethrow;
    } finally {
      if (mounted) setState(() => _manualRefresh = false);
    }
  }

  Widget _buildBody(BuildContext context, List<MaintenanceTask> tasks) {
    final directory = MaintenanceTaskDirectory.instance;
    final chrome = MaintenanceScaffold.contentPadding(context);
    if (directory.loading.value &&
        !directory.hasLiveSnapshot &&
        !_manualRefresh) {
      return const GhanaLoadingIndicator();
    }
    if (directory.unassigned && !directory.nothingLoaded) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          chrome.top + AppSpacing.md,
          AppSpacing.md,
          chrome.bottom + AppSpacing.md,
        ),
        children: [MaintenanceAssignmentNotice(onRetry: _retry)],
      );
    }
    Widget message(Widget message) =>
        ReportListMessage(chrome: chrome, message: message);
    final state = directory.nothingLoaded ? AppScreenState.error : _state;
    // A failed task has its own read-only record.
    final shown = [
      for (final task in tasks)
        if (task.status != MaintenanceTaskStatus.failed) task,
    ];
    return switch (state) {
      AppScreenState.loading => const GhanaLoadingIndicator(),
      AppScreenState.error => message(
        LoadFailedMessage(
          title: 'Unable to load tasks',
          message: 'Try again. No maintenance work has been changed.',
          onRetry: _retry,
        ),
      ),
      AppScreenState.offline => message(
        AppStateMessage(
          icon: AppIcons.offline,
          title: 'Offline',
          message: 'Reconnect to view the latest assigned work.',
          primaryActionLabel: 'Retry',
          onPrimaryAction: _retry,
        ),
      ),
      AppScreenState.permission => message(
        AppStateMessage(
          icon: AppIcons.permissionDenied,
          title: 'Permission required',
          message: 'Maintenance team access is required for this screen.',
          primaryActionLabel: 'Retry',
          onPrimaryAction: _retry,
        ),
      ),
      AppScreenState.empty || AppScreenState.disabled || AppScreenState.success
          when state == AppScreenState.empty || shown.isEmpty =>
        message(
          AppStateMessage(
            icon: AppIcons.task,
            title: 'No assigned tasks',
            message: 'Work assigned to your team appears here.',
            primaryActionLabel: 'Refresh',
            onPrimaryAction: _retry,
          ),
        ),
      _ => _buildTasks(shown, chrome, state != AppScreenState.disabled),
    };
  }

  Widget _buildTasks(
    List<MaintenanceTask> tasks,
    EdgeInsets chrome,
    bool enabled,
  ) {
    final browser = ReportBrowser<_TaskFilter>(
      screenKey: 'maintenance-tasks',
      searchLabel: 'Search my tasks',
      query: _query,
      onQueryChanged: (value) => setState(() => _query = value),
      filters: [
        for (final filter in _TaskFilter.values)
          if (!filter.needsDeadlines ||
              tasks.any((task) => task.deadline != null))
            ReportFilter(
              filter,
              filter.label,
              tasks.where(filter.matches).length,
            ),
      ],
      filter: _filter,
      onFilterChanged: (value) => setState(() => _filter = value),
      rows: (query) => [
        for (final task in tasks)
          if (_filter.matches(task) && task.matches(query))
            ReportRowData(
              id: task.id,
              title: task.title,
              statusLabel: task.status.label,
              statusColor: task.status.color,
              photo: task.reportPhotoUrls.firstOrNull,
              icon: task.status.reportStatus.icon,
              place: recordedText(task.locationLabel),
              when: _taskWhen(task),
              overdue: task.deadline?.overdue ?? false,
            ),
      ],
      noMatches: 'No matching tasks',
      onClear: () => setState(() {
        _query = '';
        _filter = _TaskFilter.all;
      }),
      onOpen: widget.onOpenTaskDetails,
      rowKey: 'maintenance-task-card-',
      paneKey: 'maintenance-tasks-pane-',
      chrome: chrome,
      enabled: enabled,
      detailBuilder: (id, padding) => _TaskPane(
        task: tasks.firstWhere((task) => task.id == id),
        padding: padding,
        onUpdate: !enabled || widget.onUpdateTask == null
            ? null
            : () => widget.onUpdateTask!(id),
      ),
    );
    return enabled ? browser : Opacity(opacity: 0.5, child: browser);
  }
}

enum _TaskFilter {
  all('All'),
  dueThisWeek('Due this week'),
  overdue('Overdue'),
  assigned('New', MaintenanceTaskStatus.assigned),
  inProgress('Active', MaintenanceTaskStatus.inProgress),
  pendingApproval(
    'Awaiting Confirmation',
    MaintenanceTaskStatus.pendingApproval,
  ),
  completed('Completed', MaintenanceTaskStatus.completed);

  const _TaskFilter(this.label, [this.status]);

  final String label;
  final MaintenanceTaskStatus? status;

  /// Shown only when the API sends deadlines.
  bool get needsDeadlines => this == dueThisWeek || this == overdue;

  bool matches(MaintenanceTask task) => switch (this) {
    all => true,
    dueThisWeek => task.deadline?.isDueThisWeek() ?? false,
    overdue => task.deadline?.overdue ?? false,
    _ => task.status == status,
  };
}

bool _isReturned(MaintenanceTask task) =>
    task.status == MaintenanceTaskStatus.inProgress &&
    (task.sendBackReason ?? '').isNotEmpty;

/// The one thing a crew needs next to the place.
String? _taskWhen(MaintenanceTask task) {
  final deadline = task.deadline?.label();
  if (_isReturned(task)) {
    return deadline != null && deadline.overdue ? deadline.text : 'sent back';
  }
  if (deadline != null) return deadline.text;
  if (task.status == MaintenanceTaskStatus.completed &&
      task.approvedAt != null) {
    return 'done ${civicDayWord(task.approvedAt!)}';
  }
  if (task.status == MaintenanceTaskStatus.pendingApproval &&
      task.completionSubmittedAt != null) {
    return 'sent ${civicDayWord(task.completionSubmittedAt!)}';
  }
  if (task.assignedAt != null) {
    return 'assigned ${civicDayWord(task.assignedAt!)}';
  }
  // The preview tasks carry a written time instead of real dates.
  return task.apiId == null ? task.eta : null;
}

/// Figma 59:1797, without the citizen card: crews can't see who reported it.
/// Photos and notes go through Update Progress, so the pane links there.
class _TaskPane extends StatelessWidget {
  const _TaskPane({required this.task, required this.padding, this.onUpdate});

  final MaintenanceTask task;
  final EdgeInsets padding;
  final VoidCallback? onUpdate;

  @override
  Widget build(BuildContext context) {
    final waiting = task.status == MaintenanceTaskStatus.pendingApproval;
    final done = task.status == MaintenanceTaskStatus.completed;
    final returned = _isReturned(task);
    final address = recordedText(task.locationLabel);
    final overdue = task.deadline?.overdue ?? false;
    final dueAt = task.deadline?.dueAt;
    // The tag says it when it is late, the date says it when it isn't.
    final when = dueAt != null
        ? 'due ${formatDeadline(dueAt)}'
        : returned || overdue
        ? null
        : _taskWhen(task);
    final mapped = ReportLocationMapScreen.valid(task.latitude, task.longitude);
    return ReportPane(
      padding: padding,
      actions: [
        if (mapped)
          PressScale(
            child: OutlinedButton(
              onPressed: () => ReportLocationMapScreen.open(
                context,
                latitude: task.latitude,
                longitude: task.longitude,
                label: address ?? task.title,
              ),
              child: const Text('Open in map'),
            ),
          ),
        if (!waiting && !done)
          PressScale(
            child: FilledButton(
              onPressed: onUpdate,
              child: Text(returned ? 'Fix and resend' : 'Update progress'),
            ),
          ),
      ],
      children: [
        if (returned) ReturnedWorkNotice(reason: task.sendBackReason!),
        ReportSummaryCard(
          title: task.title,
          description: task.description,
          statusLabel: task.status.label,
          statusColor: task.status.color,
          facts: [task.id, task.category, recordedText(task.teamName)],
        ),
        PaneCard(
          icon: AppIcons.location,
          title: 'Location',
          children: [
            PaneLead(address ?? 'No address was recorded. Use the map.'),
            if (overdue) DeadlineTag(deadline: task.deadline),
            if (task.apiId == null || when != null)
              PaneFacts([
                // Real tasks have no distance, only a hint to open the map.
                if (task.apiId == null) '${task.distanceLabel} away',
                if (when != null) sentenceStart(when),
              ]),
          ],
        ),
        if (waiting)
          PaneCard(
            icon: AppIcons.statusPendingApproval,
            title: 'Sent for approval',
            children: [
              Text(
                "You can't update it until the officer responds.",
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ],
          ),
      ],
    );
  }
}
