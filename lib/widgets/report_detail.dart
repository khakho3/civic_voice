import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../core/theme/app_map_style.dart';
import '../core/theme/app_theme.dart';
import '../core/widgets/press_scale.dart';
import '../features/municipal/models/incoming_report.dart';
import '../models/report_status.dart';
import '../utils/civic_date.dart';
import '../utils/report_confidence.dart';
import '../utils/report_steps.dart';
import '../utils/report_text.dart';
import 'app_state_message.dart';
import 'busy_indicator.dart';
import 'compact_records.dart';
import 'contact_actions.dart';
import 'detail_header.dart';
import 'evidence_image_viewer.dart';
import 'journey_history.dart';
import 'report_location_map_screen.dart';
import 'report_rows.dart';
import 'motion_feedback.dart';
import 'status_badge.dart';
import 'wide_split_layout.dart';

/// The page around one report, the same for every role (Figma 49:223, 46:3,
/// 58:1254, 59:886, 59:1564): a bar that names it, what it is, what to do
/// about it, then how far it has come. On a wide page [side] (photos, map)
/// sits beside [main]; on a phone it follows. The buttons stay in reach at the
/// bottom.
class ReportPage extends StatelessWidget {
  const ReportPage({
    super.key,
    required this.title,
    required this.onBack,
    this.main = const [],
    this.side = const [],
    this.actions = const [],
    this.note,
    this.trailing,
    this.state,
    this.actionsGate,
  });

  final String title;
  final VoidCallback? onBack;
  final List<Widget> main;
  final List<Widget> side;

  /// The main one last.
  final List<ReportAction> actions;

  /// Said where the buttons would be.
  final String? note;
  final Widget? trailing;

  /// Takes the place of the report: loading, an error, or a result.
  final Widget? state;

  /// Wraps the buttons, for a check that may take their place.
  final Widget Function(Widget buttons)? actionsGate;

  @override
  Widget build(BuildContext context) {
    final top = DetailHeader.topInset(context);
    final bar = state == null && (actions.isNotEmpty || note != null);
    final width = side.isEmpty
        ? ReportDetail.singleWidth
        : ReportDetail.splitWidth;
    final edge = context.isTabletLayout ? AppSpacing.xl : AppSpacing.md;
    return Scaffold(
      body: Column(
        children: [
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child:
                      state ??
                      SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          edge,
                          top + edge,
                          edge,
                          (bar ? 0 : MediaQuery.paddingOf(context).bottom) +
                              AppSpacing.xl,
                        ),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: ReportDetail(main: main, side: side),
                        ),
                      ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: DetailHeader(
                    title: title,
                    onBack: onBack,
                    trailing: trailing,
                  ),
                ),
              ],
            ),
          ),
          if (bar)
            _ActionBar(
              actions: actions,
              note: note,
              maxWidth: width,
              gate: actionsGate,
            ),
        ],
      ),
    );
  }
}

/// The cards of one report, in one or two columns.
class ReportDetail extends StatelessWidget {
  const ReportDetail({super.key, required this.main, this.side = const []});

  final List<Widget> main;
  final List<Widget> side;

  static const double splitWidth = 1132;
  static const double singleWidth = 720;
  static const double breakpoint = 860;

  static List<Widget> _spaced(List<Widget> cards) => [
    for (final (index, card) in cards.indexed) ...[
      if (index > 0) const SizedBox(height: AppSpacing.md),
      card,
    ],
  ];

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(
      maxWidth: side.isEmpty ? singleWidth : splitWidth,
    ),
    child: side.isEmpty
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _spaced(main),
          )
        : WideSplitLayout(
            breakpoint: breakpoint,
            spacing: AppSpacing.md,
            primary: _spaced(main),
            secondary: _spaced(side),
          ),
  );
}

enum ReportActionStyle { primary, secondary, destructive }

/// A button under a report.
@immutable
class ReportAction {
  const ReportAction(
    this.label, {
    required this.onPressed,
    this.style = ReportActionStyle.primary,
    this.busy = false,
    this.busyLabel,
    this.flex = 1,
  });

  final String label;
  final VoidCallback? onPressed;
  final ReportActionStyle style;
  final bool busy;
  final String? busyLabel;

  /// Its share of the row on a phone, for a label longer than its neighbour's.
  final int flex;
}

class _ActionButton extends StatelessWidget {
  const _ActionButton(this.action);

  final ReportAction action;

  @override
  Widget build(BuildContext context) {
    final label = BusyLabel(
      busy: action.busy,
      busyLabel: action.busyLabel ?? action.label,
      child: Text(action.label, textAlign: TextAlign.center),
    );
    final onPressed = action.busy ? null : action.onPressed;
    final error = AppSemanticColors.of(context).errorText;
    return PressScale(
      child: switch (action.style) {
        ReportActionStyle.primary => FilledButton(
          onPressed: onPressed,
          child: label,
        ),
        ReportActionStyle.secondary => OutlinedButton(
          onPressed: onPressed,
          child: label,
        ),
        ReportActionStyle.destructive => OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: error,
            side: onPressed == null ? null : BorderSide(color: error),
          ),
          child: label,
        ),
      },
    );
  }
}

/// The buttons for a report, fixed to the bottom.
class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.actions,
    this.note,
    required this.maxWidth,
    this.gate,
  });

  final List<ReportAction> actions;
  final String? note;
  final double maxWidth;
  final Widget Function(Widget buttons)? gate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = context.isTabletLayout;
    const gap = AppSpacing.sm + AppSpacing.xs;
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final buttons = [for (final action in actions) _ActionButton(action)];
    Widget row(List<Widget> children) => large
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const SizedBox(height: AppSpacing.sm),
                child,
              ],
            ],
          )
        : Row(
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const SizedBox(width: gap),
                Expanded(
                  flex: child is _ActionButton ? child.action.flex : 1,
                  child: child,
                ),
              ],
            ],
          );
    final content = wide
        ? Wrap(
            alignment: WrapAlignment.end,
            spacing: gap,
            runSpacing: AppSpacing.sm,
            children: buttons,
          )
        : buttons.length > 2
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row(buttons.sublist(0, buttons.length - 1)),
              const SizedBox(height: AppSpacing.sm),
              buttons.last,
            ],
          )
        : row(buttons);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          top: BorderSide(color: AppSemanticColors.of(context).glassBorder),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: wide ? AppSpacing.xl : AppSpacing.md,
            vertical: gap,
          ),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (note != null)
                    Text(
                      note!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (note != null && buttons.isNotEmpty)
                    const SizedBox(height: AppSpacing.sm),
                  if (buttons.isNotEmpty) gate?.call(content) ?? content,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Title, place and status. [facts] is one quiet line, each said once; what
/// isn't recorded is left out.
class ReportHead extends StatelessWidget {
  const ReportHead({
    super.key,
    required this.title,
    this.place,
    this.statusLabel,
    this.statusColor,
    this.description,
    this.facts = const [],
    this.action,
  });

  ReportHead.of(IncomingReportItem report, {super.key})
    : title = report.title,
      place = report.locationLabel,
      statusLabel = report.status.label,
      statusColor = report.status.color,
      description = report.description,
      facts = [report.category.label],
      action = null;

  final String title;
  final String? place;
  final String? statusLabel;
  final Color? statusColor;
  final String? description;
  final List<String?> facts;

  /// A button at the top right, beside the title.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final where = recordedText(place);
    final text = description?.trim() ?? '';
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleLarge),
                ),
              ),
              ?action,
            ],
          ),
          if (where != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              where,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (statusLabel != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: ReportStatusPill(
                label: statusLabel!,
                color: statusColor ?? theme.colorScheme.onSurface,
                maxLines: 2,
              ),
            ),
          ],
          if (text.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.sm + AppSpacing.xs),
            Text(text, style: theme.textTheme.bodyMedium),
          ],
          if (facts.any((fact) => fact?.isNotEmpty ?? false)) ...[
            const SizedBox(height: AppSpacing.sm),
            PaneFacts(facts.toSet().toList()),
          ],
        ],
      ),
    );
  }
}

/// Submitted, Under Review and so on, with their times, then the full history
/// when there is one.
class ReportJourney extends StatelessWidget {
  const ReportJourney({
    super.key,
    required this.steps,
    this.percent,
    this.updatedAt,
    this.historyId,
    this.reloadKey,
  });

  final List<ReportStep> steps;

  /// How much of the work the team has recorded. Null leaves the bar out.
  final int? percent;
  final DateTime? updatedAt;

  /// The report whose full history to load.
  final String? historyId;
  final Object? reloadKey;

  /// Older updates are in the full history.
  static const int shownUpdates = 3;

  @override
  Widget build(BuildContext context) => ReportHistory(
    reportId: historyId,
    reloadKey: reloadKey,
    builder: (history) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaneCard(
          icon: AppIcons.eta,
          title: 'Progress',
          children: [
            if (percent != null) ReportPercent(percent!, label: 'Work done'),
            Column(children: _rows(context, history)),
            if (updatedAt != null)
              PaneFacts(['Updated ${civicMomentWord(updatedAt!)}']),
          ],
        ),
        JourneyHistoryCard(steps: history),
      ],
    ),
  );

  /// Every stage with its own icon. What happened while the work was on goes
  /// under In Progress: percentages, notes, problems and work sent back.
  List<Widget> _rows(BuildContext context, List<JourneyStep> history) {
    final colors = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    final updates = JourneyStep.workUpdates(history);
    final earlier = math.max(0, updates.length - shownUpdates);
    return [
      for (final (index, step) in steps.indexed)
        ...() {
          final under = step.status == ReportStatus.inProgress
              ? updates
              : const <JourneyStep>[];
          final last = index == steps.length - 1;
          return [
            MergeSemantics(
              child: JourneyRow.stage(
                markerKey: ValueKey('report-step-${step.status.name}'),
                icon: step.status.icon,
                ink: step.reached
                    ? semantic.foregroundFor(step.status.color)
                    : colors.onSurfaceVariant,
                current: step.current,
                last: last && under.isEmpty,
                child: _StepText(
                  title: step.label,
                  time: step.time,
                  strong: step.reached,
                  note: updates.any((update) => update.note == step.note)
                      ? null
                      : step.note,
                ),
              ),
            ),
            if (under.isNotEmpty) ...[
              if (earlier > 0)
                JourneyRow.plain(
                  last: false,
                  child: Text(
                    '$earlier earlier in Full history',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              for (final update in under.skip(earlier))
                MergeSemantics(
                  child: JourneyRow.update(
                    ink: update.dotColor(semantic, colors),
                    last: last && update == under.last,
                    child: _StepText(
                      title: update.title,
                      time: formatCivicMoment(update.at),
                      note: update.note,
                    ),
                  ),
                ),
            ],
          ];
        }(),
    ];
  }
}

/// A bar with its number beside it.
class ReportPercent extends StatelessWidget {
  const ReportPercent(this.percent, {super.key, required this.label});

  final int percent;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: LinearProgressIndicator(
          value: percent / 100,
          minHeight: 6,
          borderRadius: AppRadius.allXs,
          color: AppColors.primary,
          backgroundColor: AppSemanticColors.of(context).iconBadgeSurface,
          semanticsLabel: label,
        ),
      ),
      const SizedBox(width: AppSpacing.sm),
      Text('$percent%', style: Theme.of(context).textTheme.bodySmall),
    ],
  );
}

class _StepText extends StatelessWidget {
  const _StepText({
    required this.title,
    required this.time,
    this.note,
    this.strong,
  });

  final String title;
  final String time;
  final String? note;

  /// True for a stage the report has reached, false for one still to come.
  /// Null for an update inside a stage.
  final bool? strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: switch (strong) {
            true => theme.textTheme.labelLarge,
            false => muted,
            null => theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface,
            ),
          },
        ),
        Text(time, style: muted),
        if (note != null) Text(note!, style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// Photos as tiles that open full screen. [captions] are drawn on the tiles.
class ReportPhotoTiles extends StatelessWidget {
  const ReportPhotoTiles({
    super.key,
    required this.photos,
    this.captions = const [],
    this.label = 'Report photo',
  });

  final List<String> photos;
  final List<String> captions;
  final String label;

  static const double _gap = AppSpacing.sm + AppSpacing.xs;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + _gap) / (96 + _gap))
            .floor()
            .clamp(1, 8);
        final shown = photos.length.clamp(1, columns);
        final width = ((constraints.maxWidth - _gap * (shown - 1)) / shown)
            .clamp(0.0, 160.0);
        return Wrap(
          spacing: _gap,
          runSpacing: _gap,
          children: [
            for (final (index, photo) in photos.indexed)
              Semantics(
                button: true,
                label: [
                  '$label ${index + 1} of ${photos.length}',
                  if (index < captions.length) captions[index].toLowerCase(),
                ].join(', '),
                excludeSemantics: true,
                child: Material(
                  clipBehavior: Clip.antiAlias,
                  color: paleGold(context),
                  borderRadius: AppRadius.allMd,
                  child: InkWell(
                    onTap: () => EvidenceImageViewer.openGallery(
                      context,
                      photos,
                      initialIndex: index,
                    ),
                    child: SizedBox(
                      width: width,
                      height: width * 5 / 6,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ReportPhoto(photo, size: width),
                          if (index < captions.length)
                            PositionedDirectional(
                              start: AppSpacing.sm,
                              bottom: AppSpacing.sm,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.sm,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: AppRadius.allXl,
                                ),
                                child: Text(
                                  captions[index],
                                  textScaler: TextScaler.noScaling,
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// What the reporter sent.
class ReportPhotosCard extends StatelessWidget {
  const ReportPhotosCard(
    this.photos, {
    super.key,
    this.title = 'Photos',
    this.empty = 'No photos attached.',
  });

  final List<String> photos;
  final String title;
  final String empty;

  @override
  Widget build(BuildContext context) => PaneCard(
    icon: AppIcons.camera,
    title: photos.isEmpty ? title : '$title (${photos.length})',
    children: [
      if (photos.isEmpty)
        PaneFacts([empty])
      else
        ReportPhotoTiles(photos: photos),
    ],
  );
}

/// What the team did, with the photo it started from beside the photos it
/// ended with.
class FinishedWorkCard extends StatelessWidget {
  const FinishedWorkCard({
    super.key,
    required this.title,
    required this.photos,
    this.notes,
    this.before,
    this.detail,
    this.info,
  });

  final String title;
  final List<String> photos;
  final String? notes;
  final String? before;
  final String? detail;
  final String? info;

  @override
  Widget build(BuildContext context) {
    final note = notes?.trim() ?? '';
    final compare = before != null && photos.isNotEmpty;
    return PaneCard(
      icon: AppIcons.statusResolved,
      title: title,
      info: info,
      children: [
        if (note.isNotEmpty) PaneLead(note),
        if (detail?.isNotEmpty ?? false) PaneFacts([detail]),
        if (photos.isEmpty)
          const PaneFacts(['No completion photos.'])
        else
          ReportPhotoTiles(
            label: 'Completion photo',
            photos: [if (compare) before!, ...photos],
            captions: compare
                ? ['Before', for (final _ in photos) 'After']
                : const [],
          ),
      ],
    );
  }
}

/// Where it is, with a still map that opens full screen.
class ReportPlaceCard extends StatelessWidget {
  const ReportPlaceCard({
    super.key,
    required this.place,
    required this.latitude,
    required this.longitude,
    this.detail,
    this.onDirections,
    this.onOpenMap,
  });

  final String? place;
  final double? latitude;
  final double? longitude;
  final String? detail;

  /// For the crew: "Directions" and "Open in map" instead of "View location".
  final VoidCallback? onDirections;

  /// Replaces the usual full-screen map.
  final VoidCallback? onOpenMap;

  @override
  Widget build(BuildContext context) {
    final where = recordedText(place);
    final mapped = ReportLocationMapScreen.valid(latitude, longitude);
    final open = !mapped
        ? null
        : onOpenMap ??
              () => ReportLocationMapScreen.open(
                context,
                latitude: latitude,
                longitude: longitude,
                label: where ?? 'Report pin',
              );
    return PaneCard(
      icon: AppIcons.location,
      title: 'Location',
      children: [
        PaneLead(where ?? 'No address was recorded.'),
        if (detail != null) PaneFacts([detail]),
        if (mapped)
          ReportMapPreview(latitude: latitude!, longitude: longitude!),
        if (onDirections != null)
          Row(
            children: [
              Expanded(
                child: PressScale(
                  child: OutlinedButton(
                    onPressed: onDirections,
                    child: const Text(
                      'Directions',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
              Expanded(
                child: PressScale(
                  child: OutlinedButton(
                    onPressed: open,
                    child: const Text(
                      'Open in map',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ),
            ],
          )
        else if (mapped)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PressScale(
              child: TextButton(
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                onPressed: open,
                child: const Text('View location'),
              ),
            ),
          ),
      ],
    );
  }
}

/// A picture of the pin, not a map to move: the button under it opens that.
class ReportMapPreview extends StatelessWidget {
  const ReportMapPreview({
    super.key,
    required this.latitude,
    required this.longitude,
  });

  final double latitude;
  final double longitude;

  @override
  Widget build(BuildContext context) {
    final target = LatLng(latitude, longitude);
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: AppRadius.allMd,
        child: SizedBox(
          height: 180,
          child: GoogleMap(
            style: AppMapStyle.of(context),
            initialCameraPosition: CameraPosition(target: target, zoom: 16),
            markers: {
              Marker(
                markerId: const MarkerId('report-location'),
                position: target,
              ),
            },
            compassEnabled: false,
            liteModeEnabled: true,
            mapToolbarEnabled: false,
            myLocationButtonEnabled: false,
            rotateGesturesEnabled: false,
            scrollGesturesEnabled: false,
            tiltGesturesEnabled: false,
            zoomControlsEnabled: false,
            zoomGesturesEnabled: false,
          ),
        ),
      ),
    );
  }
}

/// The automatic checks on a report.
class ReportConfidenceCard extends StatelessWidget {
  const ReportConfidenceCard(this.confidence, {super.key});

  final ReportConfidence? confidence;

  @override
  Widget build(BuildContext context) {
    final summary = ConfidenceSummary.of(confidence);
    final semantic = AppSemanticColors.of(context);
    return PaneCard(
      icon: AppIcons.verify,
      title: 'Confidence signals',
      info: summary == null ? null : ConfidenceSummary.info,
      children: [
        if (summary == null)
          const PaneFacts(['No score was recorded.'])
        else ...[
          PaneLead(
            summary.label,
            color: switch (summary.tone) {
              ConfidenceTone.low => semantic.errorText,
              ConfidenceTone.moderate => semantic.warningText,
              ConfidenceTone.high => semantic.successText,
            },
          ),
          PaneFacts([summary.phone]),
          PaneFacts([summary.photo]),
          PaneFacts([summary.people]),
        ],
      ],
    );
  }
}

/// Who is doing the work, and who to call about it. [show] says if there is
/// anything to put in it.
class ReportTeamCard extends StatelessWidget {
  const ReportTeamCard({
    super.key,
    this.team,
    this.person,
    this.phone,
    this.role = 'Contact',
    this.actions = const [],
  });

  final String? team;
  final String? person;
  final String? phone;
  final String role;

  /// The officer's buttons for moving the job.
  final List<Widget> actions;

  static bool show(String? team, String? person) =>
      recordedText(team) != null || recordedText(person) != null;

  @override
  Widget build(BuildContext context) {
    final name = recordedText(team);
    return PaneCard(
      icon: AppIcons.team,
      title: 'Assigned team',
      children: [
        if (name != null) PaneLead(name),
        if (recordedText(person) != null)
          PanePerson(
            name: person!,
            phone: phone,
            lines: [
              ContactActions.reachable(phone)
                  ? role
                  : '$role · no number on file',
            ],
          ),
        if (actions.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: actions,
            ),
          ),
      ],
    );
  }
}

/// Something the reader has to know before anything else.
class ReportNoticeCard extends StatelessWidget {
  const ReportNoticeCard({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.next,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? next;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: paleGold(context),
          borderRadius: AppRadius.allMd,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    icon,
                    size: AppIconSize.md,
                    color: AppSemanticColors.of(context).actionText,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(title, style: theme.textTheme.labelLarge),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(message, style: theme.textTheme.bodyMedium),
              if (next != null) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(
                  next!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A change the server didn't confirm. Nothing can be done until the report
/// is read again.
class ReportNotSavedCard extends StatelessWidget {
  const ReportNotSavedCard({
    super.key,
    required this.message,
    required this.onReload,
    this.busy = false,
  });

  final String message;
  final VoidCallback? onReload;
  final bool busy;

  static const unconfirmed =
      'The change could not be confirmed. Reload the report to check its '
      'current state before trying again.';

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: PaneCard(
      icon: AppIcons.warning,
      title: 'Not saved',
      children: [
        Text(message, style: Theme.of(context).textTheme.bodyMedium),
        _ActionButton(
          ReportAction(
            'Reload report',
            style: ReportActionStyle.secondary,
            busy: busy,
            onPressed: onReload,
          ),
        ),
      ],
    ),
  );
}

/// The page after a step is done: what happened and where to go next.
class ReportDone extends StatelessWidget {
  const ReportDone({
    super.key,
    this.icon,
    this.failed = false,
    required this.title,
    this.message,
    this.reference,
    this.children = const [],
    required this.actions,
  });

  /// Only for an end that isn't a success: sent back, or failed. Without one
  /// the page shows the [SuccessCheck].
  final IconData? icon;
  final bool failed;
  final String title;
  final String? message;

  /// "Report CV-..." or "Task CV-..."
  final String? reference;
  final List<Widget> children;

  /// The main one last.
  final List<ReportAction> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    const gap = SizedBox(height: AppSpacing.sm + AppSpacing.xs);
    return Padding(
      padding: EdgeInsets.only(top: DetailHeader.topInset(context)),
      child: Center(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.xl,
            AppSpacing.lg,
            AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: icon == null
                      ? const SuccessCheck.large()
                      : Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: paleGold(context),
                          ),
                          child: Icon(
                            icon,
                            size: 40,
                            color: failed
                                ? semantic.errorText
                                : semantic.successText,
                          ),
                        ),
                ),
                const SizedBox(height: AppSpacing.md),
                Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                ),
                if (message != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    message!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                if (reference != null) ...[
                  const SizedBox(height: AppSpacing.md),
                  Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surface,
                        borderRadius: AppRadius.allXl,
                        border: Border.all(color: semantic.glassBorder),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        child: Text(
                          reference!,
                          style: theme.textTheme.labelLarge,
                        ),
                      ),
                    ),
                  ),
                ],
                for (final child in children) ...[
                  const SizedBox(height: AppSpacing.md),
                  child,
                ],
                const SizedBox(height: AppSpacing.lg),
                for (final (index, action) in actions.indexed) ...[
                  if (index > 0) gap,
                  _ActionButton(action),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A message in place of the report, under the bar.
class ReportStateView extends StatelessWidget {
  const ReportStateView({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    required this.actionLabel,
    required this.onAction,
    this.secondLabel,
    this.onSecond,
  });

  const ReportStateView.failed({
    super.key,
    this.title = "Couldn't load the report",
    required FutureOr<void> Function()? onRetry,
  }) : icon = AppIcons.warning,
       message = 'Check your connection and try again.',
       actionLabel = 'Try again',
       onAction = onRetry,
       secondLabel = null,
       onSecond = null;

  const ReportStateView.denied({
    super.key,
    this.actionLabel = 'Back to incoming reports',
    required FutureOr<void> Function()? onLeave,
  }) : icon = AppIcons.permissionDenied,
       title = 'Access Restricted',
       message = 'This report is in another assembly.',
       onAction = onLeave,
       secondLabel = null,
       onSecond = null;

  final IconData icon;
  final String title;
  final String? message;
  final String actionLabel;
  final FutureOr<void> Function()? onAction;
  final String? secondLabel;
  final VoidCallback? onSecond;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: DetailHeader.topInset(context)),
    child: Center(
      // Scrolls when the text is large and the screen short.
      child: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: AppStateMessage(
            icon: icon,
            title: title,
            message: message,
            primaryActionLabel: actionLabel,
            onPrimaryAction: onAction,
            secondaryActionLabel: secondLabel,
            onSecondaryAction: onSecond,
          ),
        ),
      ),
    ),
  );
}
