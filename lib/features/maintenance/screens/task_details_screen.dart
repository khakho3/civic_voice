import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:civic_voice/core/theme/app_map_style.dart';
import 'package:civic_voice/features/maintenance/widgets/team_status_card.dart';
import 'package:civic_voice/widgets/journey_history.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../../widgets/report_location_map_screen.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:civic_voice/core/theme/app_theme.dart';

import '../../../utils/civic_date.dart';

import '../../../models/report_status.dart';
import '../../../widgets/detail_header.dart';
import '../../../widgets/evidence_image_viewer.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/status_badge.dart';
import '../models/maintenance_task.dart';
import '../widgets/returned_work_notice.dart';
import '../services/maintenance_task_directory.dart';
import '../widgets/maintenance_task_access.dart';
import '../../../widgets/app_message.dart';
import '../../../widgets/report_deadline_card.dart';

/// MNT-003 — Maintenance Team Task Details.
///
/// A drill-down reached by tapping a task on Dashboard or Assigned Tasks —
/// same shape as Municipal Officer's own report-handling screens
/// (`MunicipalDetailHeader`, no persistent bottom nav) rather than the
/// 3-tab `NavigationBar` this screen previously kept pinned on itself
/// alongside every other screen in this flow (Update Progress, Task
/// Completed), none of which are tab roots.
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
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: ValueListenableBuilder<List<MaintenanceTask>>(
              valueListenable: MaintenanceTaskDirectory.instance.tasks,
              builder: (context, tasks, _) => _TaskDetailsContent(
                task:
                    MaintenanceTaskDirectory.instance.taskById(task.id) ?? task,
                onUpdateProgress: onUpdateProgress,
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: DetailHeader(
              title: task.title,
              onBack: onBack,
              trailing: Chip(
                label: Text(
                  '#${task.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskDetailsContent extends StatelessWidget {
  const _TaskDetailsContent({
    required this.task,
    required this.onUpdateProgress,
  });

  final MaintenanceTask task;
  final VoidCallback? onUpdateProgress;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final team = MaintenanceTaskDirectory.instance.teamForTask(task);
    final canUpdate = task.needsEvidence;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        DetailHeader.topInset(context) + AppSpacing.md,
        AppSpacing.md,
        bottomInset + AppSpacing.xl,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= maintenanceTaskDetailsSplitWidth;
          final header = <Widget>[
            if (task.sendBackReason?.trim().isNotEmpty == true) ...[
              ReturnedWorkNotice(reason: task.sendBackReason!),
              const SizedBox(height: AppSpacing.md),
            ],
            if (task.fieldIssueNotes != null) ...[
              Text('Previous field issue', style: textTheme.titleSmall),
              Text(task.fieldIssueNotes!),
              const SizedBox(height: AppSpacing.md),
            ],
            Text(task.title, style: textTheme.headlineSmall),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TintedBadge(
                  label: task.status.label,
                  color: task.status.color,
                  textColor: task.status.badgeTextColor(brightness),
                ),
                Text.rich(
                  TextSpan(
                    children: [
                      WidgetSpan(
                        child: Icon(
                          AppIcons.team,
                          size: AppIconSize.sm,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                      TextSpan(
                        text:
                            ' ${task.teamName ?? team?.name ?? 'Unassigned team'}',
                      ),
                    ],
                  ),
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
          ];
          final primary = <Widget>[
            if (task.deadline?.label() != null) ...[
              ReportDeadlineCard(deadline: task.deadline!),
              const SizedBox(height: AppSpacing.lg),
            ],
            Text('Problem Description', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            GlassCard(
              child: Text(
                task.description.trim().isEmpty
                    ? 'No additional description was provided by the reporter.'
                    : task.description,
                style: textTheme.bodyMedium?.copyWith(
                  color: task.description.trim().isEmpty
                      ? colorScheme.onSurfaceVariant
                      : colorScheme.onSurface,
                  fontWeight: task.description.trim().isEmpty
                      ? AppFontWeight.regular
                      : AppFontWeight.semiBold,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Row(
              children: [
                Icon(
                  AppIcons.camera,
                  size: AppIconSize.sm,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    'Report Photos (${task.reportPhotoUrls.length})',
                    style: textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (task.reportPhotoUrls.isEmpty)
              const _NoReportPhotos()
            else
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: AppSpacing.sm,
                  mainAxisSpacing: AppSpacing.sm,
                  childAspectRatio: 4 / 3,
                ),
                itemCount: task.reportPhotoUrls.length,
                itemBuilder: (_, index) => _ReportPhotoTile(
                  url: task.reportPhotoUrls[index],
                  photos: task.reportPhotoUrls,
                  index: index,
                ),
              ),
          ];
          final side = <Widget>[
            Row(
              children: [
                Icon(
                  AppIcons.pinned,
                  size: AppIconSize.sm,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text('Problem Location', style: textTheme.titleSmall),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            _ProblemLocationMap(task: task),
            const SizedBox(height: AppSpacing.lg),
            Text('Task Timeline', style: textTheme.titleSmall),
            const SizedBox(height: AppSpacing.sm),
            _StatusPipeline(task: task),
            if (task.apiId != null)
              ReportHistoryCard(reportId: task.apiId!, reloadKey: task.status),
            if (task.status == MaintenanceTaskStatus.pendingApproval) ...[
              const SizedBox(height: AppSpacing.md),
              const Text(
                'Submitted for approval — Awaiting municipal confirmation. This task is read-only until the officer responds.',
              ),
            ],
            const SizedBox(height: AppSpacing.lg),
            if (canUpdate)
              CrewUpdateGate(
                child: SizedBox(
                  width: double.infinity,
                  child: PressScale(
                    child: FilledButton.icon(
                      onPressed: onUpdateProgress,
                      icon: const Icon(AppIcons.edit),
                      label: const Text('Update Progress'),
                    ),
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.md),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: AppComponentRadius.card,
                ),
                child: Row(
                  children: [
                    Icon(
                      AppIcons.permissionDenied,
                      size: AppIconSize.md,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        task.status == MaintenanceTaskStatus.completed
                            ? 'This task is completed and read-only.'
                            : task.status ==
                                  MaintenanceTaskStatus.pendingApproval
                            ? 'This task is awaiting municipal confirmation and is read-only.'
                            : 'This task was marked failed and is read-only.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ];
          if (!wide) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ...header,
                ...primary,
                const SizedBox(height: AppSpacing.lg),
                ...side,
              ],
            );
          }
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...header,
              Row(
                key: const ValueKey('maintenance-task-details-split'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: primary,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xl),
                  Expanded(
                    flex: 2,
                    child: Column(
                      key: const ValueKey('maintenance-task-details-side'),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: side,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Content width at which Task Details puts the reporter's description and
/// photos beside the location, timeline and action, matching web #48.
const double maintenanceTaskDetailsSplitWidth = 880;

/// Three steps derived from [MaintenanceTask.status] — replacing the
/// previous hardcoded three-step pipeline with fixed fake timestamps that
/// always showed "Work in progress" as the active step regardless of the
/// task's real status (even for a completed or failed task).
class _StatusPipeline extends StatelessWidget {
  const _StatusPipeline({required this.task});

  final MaintenanceTask task;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    final status = task.status;
    final dispatched = status != MaintenanceTaskStatus.assigned;
    final pending = status == MaintenanceTaskStatus.pendingApproval;
    final resolved =
        status == MaintenanceTaskStatus.completed ||
        status == MaintenanceTaskStatus.failed;

    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _PipelineStep(
            label: 'Assignment received by maintenance team',
            timestamp: formatCivicTimestamp(
              task.assignedAt,
              fallback: 'Time not recorded',
            ),
            color: semantic.success,
            icon: ReportStatus.assigned.icon,
            isActive: false,
          ),
          _PipelineStep(
            label: 'Crew dispatched to site',
            timestamp: formatCivicTimestamp(
              task.startedAt,
              fallback: dispatched ? 'Time not recorded' : task.eta,
            ),
            color: dispatched ? semantic.success : AppColors.statusAssigned,
            icon: dispatched
                ? ReportStatus.inProgress.icon
                : ReportStatus.assigned.icon,
            isActive: !dispatched,
          ),
          if (task.sendBackReason?.trim().isNotEmpty == true)
            _PipelineStep(
              label: 'Completion sent back',
              timestamp: 'Time not recorded',
              color: semantic.warning,
              icon: AppIcons.warning,
              isActive: false,
            ),
          _PipelineStep(
            label: status == MaintenanceTaskStatus.failed
                ? 'Work attempted'
                : 'Work in progress',
            timestamp: resolved || pending
                ? 'Work finished'
                : 'Current field status',
            note: task.progressNotes,
            color: resolved ? semantic.success : AppColors.statusInProgress,
            icon: ReportStatus.inProgress.icon,
            isActive: dispatched && !resolved && !pending,
            isLast: !resolved && !pending,
          ),
          if (pending)
            _PipelineStep(
              label: 'Submitted for approval',
              timestamp: formatCivicTimestamp(
                task.completionSubmittedAt,
                fallback: 'Time not recorded',
              ),
              color: AppColors.statusPendingApproval,
              icon: ReportStatus.pendingApproval.icon,
              isActive: true,
              isLast: true,
            ),
          if (resolved)
            _PipelineStep(
              label: status == MaintenanceTaskStatus.completed
                  ? 'Task completed'
                  : 'Task marked failed',
              timestamp: task.completedAtLabel ?? 'Just now',
              color: status == MaintenanceTaskStatus.completed
                  ? semantic.success
                  : semantic.error,
              icon: status == MaintenanceTaskStatus.completed
                  ? ReportStatus.resolved.icon
                  : ReportStatus.rejected.icon,
              isActive: true,
              isLast: true,
            ),
        ],
      ),
    );
  }
}

class _PipelineStep extends StatelessWidget {
  const _PipelineStep({
    required this.label,
    required this.timestamp,
    required this.color,
    required this.icon,
    required this.isActive,
    this.note,
    this.isLast = false,
  });

  final String label;
  final String timestamp;
  final Color color;
  final IconData icon;
  final bool isActive;
  final bool isLast;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              Icon(icon, size: AppIconSize.md, color: color),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: AppDimensions.borderWidthFocused,
                    color: colorScheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: textTheme.bodyMedium?.copyWith(
                      color: isActive ? color : colorScheme.onSurface,
                      fontWeight: isActive
                          ? AppFontWeight.semiBold
                          : AppFontWeight.regular,
                    ),
                  ),
                  Text(
                    timestamp,
                    style: textTheme.bodySmall?.copyWith(
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  if (note?.isNotEmpty == true)
                    Text(note!, style: textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportPhotoTile extends StatelessWidget {
  const _ReportPhotoTile({
    required this.url,
    required this.photos,
    required this.index,
  });
  final List<String> photos;
  final int index;

  final String url;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Material(
        color: colorScheme.surfaceContainerLow,
        borderRadius: AppComponentRadius.card,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('maintenance-report-photo-$url'),
          onTap: () => EvidenceImageViewer.openGallery(
            context,
            photos,
            initialIndex: index,
          ),
          child: Image.network(
            url,
            fit: BoxFit.cover,
            loadingBuilder: (context, child, progress) => progress == null
                ? child
                : Center(
                    child: Icon(
                      Icons.image_outlined,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
            errorBuilder: (_, _, _) => Center(
              child: Icon(
                AppIcons.imageUnavailable,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoReportPhotos extends StatelessWidget {
  const _NoReportPhotos();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return GlassCard(
      child: Row(
        children: [
          Icon(AppIcons.imageUnavailable, color: colorScheme.onSurfaceVariant),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'The reporter did not attach any photos.',
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProblemLocationMap extends StatefulWidget {
  const _ProblemLocationMap({required this.task});

  final MaintenanceTask task;

  @override
  State<_ProblemLocationMap> createState() => _ProblemLocationMapState();
}

class _ProblemLocationMapState extends State<_ProblemLocationMap> {
  /// Apple Maps' web URL doubles as a universal link — iOS offers its
  /// native "Open in ..." chooser for it when other maps apps (Google
  /// Maps, etc.) are installed and registered as handlers, rather than
  /// forcing Apple Maps specifically. Android has no equivalent universal
  /// link, but a bare `geo:` URI is handled the same way by whichever
  /// map app(s) declare themselves a handler for it — straight to Google
  /// Maps on the common case of just one being installed.
  Future<void> _openInMaps(BuildContext context) async {
    final task = widget.task;
    final label = Uri.encodeComponent(task.locationLabel);
    final uri = defaultTargetPlatform == TargetPlatform.iOS
        ? Uri.parse(
            'https://maps.apple.com/?ll=${task.latitude},${task.longitude}&q=$label',
          )
        : Uri.parse(
            'geo:${task.latitude},${task.longitude}?q=${task.latitude},${task.longitude}($label)',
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

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final target = LatLng(task.latitude, task.longitude);

    return GlassCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            height: 176,
            width: double.infinity,
            clipBehavior: Clip.antiAlias,
            decoration: const BoxDecoration(
              borderRadius: BorderRadius.vertical(top: AppRadius.radiusMd),
            ),
            child: Stack(
              children: [
                GoogleMap(
                  style: AppMapStyle.of(context),
                  initialCameraPosition: CameraPosition(
                    target: target,
                    zoom: 16,
                  ),
                  markers: {
                    Marker(
                      markerId: const MarkerId('maintenance-report-location'),
                      position: target,
                      infoWindow: InfoWindow(title: task.locationLabel),
                    ),
                  },
                  liteModeEnabled: true,
                  zoomControlsEnabled: false,
                  myLocationButtonEnabled: false,
                  compassEnabled: false,
                  mapToolbarEnabled: false,
                  scrollGesturesEnabled: false,
                  zoomGesturesEnabled: false,
                  tiltGesturesEnabled: false,
                  rotateGesturesEnabled: false,
                ),
                Positioned(
                  right: AppSpacing.md,
                  bottom: AppSpacing.md,
                  child: PressScale(
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        if (!ReportLocationMapScreen.valid(
                          task.latitude,
                          task.longitude,
                        )) {
                          return;
                        }
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => MaintenanceTaskAccess(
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
                      },
                      icon: const Icon(AppIcons.navigate),
                      label: const Text('View Map'),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      AppIcons.location,
                      size: AppIconSize.md,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            task.locationLabel,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: AppFontWeight.semiBold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Read-only report location from live report data.',
                            style: textTheme.bodySmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                SizedBox(
                  width: double.infinity,
                  child: PressScale(
                    child: OutlinedButton.icon(
                      onPressed: () => _openInMaps(context),
                      icon: const Icon(AppIcons.navigate),
                      label: const Text('Open in Maps'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
