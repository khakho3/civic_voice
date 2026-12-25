import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/api_client.dart';
import '../utils/civic_date.dart';

/// One step of a report's journey, as the API's `history` sends it. Entries
/// carry the acting role only, never a person's name.
class JourneyStep {
  const JourneyStep({
    required this.kind,
    required this.at,
    this.progressPercent,
    this.note,
    this.reference,
    this.teamName,
    this.actorRole,
  });

  final String kind;
  final DateTime at;
  final int? progressPercent;
  final String? note;

  /// The report this one was combined with.
  final String? reference;
  final String? teamName;
  final String? actorRole;

  static const kinds = {
    'SUBMITTED',
    'ROUTED',
    'REVIEW_STARTED',
    'ASSIGNED',
    'WORK_STARTED',
    'STAGE',
    'WORK_NOTE',
    'FIELD_ISSUE',
    'COMPLETION_SUBMITTED',
    'SENT_BACK',
    'RESOLVED',
    'REJECTED',
    'TEAM_CHANGED',
    'TAKEN_BACK',
    'COMBINED_INTO',
    'COMBINED_FROM',
    'COMBINE_UNDONE',
    'STATUS',
  };

  /// Checks the API list and keeps its order; malformed entries are dropped.
  static List<JourneyStep> listFrom(Object? raw) {
    if (raw is! List) return const [];
    final steps = <JourneyStep>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final kind = item['kind'];
      final at = item['at'] is String
          ? DateTime.tryParse(item['at'] as String)
          : null;
      if (kind is! String || !kinds.contains(kind) || at == null) continue;
      String? text(Object? value) =>
          value is String && value.trim().isNotEmpty ? value.trim() : null;
      steps.add(
        JourneyStep(
          kind: kind,
          at: at,
          progressPercent: item['progressPercent'] is int
              ? item['progressPercent'] as int
              : null,
          // A combine's note is the other report's number, which its title
          // says.
          note: kind == 'COMBINED_INTO' ? null : text(item['note']),
          reference: kind == 'COMBINED_INTO' ? text(item['note']) : null,
          teamName: text(item['teamName']),
          actorRole: text(item['actorRole']),
        ),
      );
    }
    return steps;
  }

  String get title => switch (kind) {
    'SUBMITTED' => 'Report submitted',
    'ROUTED' => 'Assembly confirmed',
    'REVIEW_STARTED' => 'Review started',
    'ASSIGNED' =>
      teamName == null
          ? 'Assigned to a maintenance team'
          : 'Assigned to $teamName',
    'WORK_STARTED' => 'Work started',
    'STAGE' =>
      progressPercent == null
          ? 'Work progress updated'
          : 'Work $progressPercent% done',
    'WORK_NOTE' => 'Work note',
    'FIELD_ISSUE' => 'Problem on site',
    'COMPLETION_SUBMITTED' => 'Work finished, awaiting confirmation',
    'SENT_BACK' => 'Sent back to the team',
    'RESOLVED' => 'Resolved',
    'REJECTED' => 'Not accepted',
    'TEAM_CHANGED' =>
      teamName == null ? 'Moved to another team' : 'Moved to $teamName',
    'TAKEN_BACK' =>
      teamName == null ? 'Taken back for review' : 'Taken back from $teamName',
    'COMBINED_INTO' =>
      reference == null
          ? 'Combined with another report'
          : 'Combined with $reference',
    'COMBINED_FROM' => 'Another report was combined with this one',
    'COMBINE_UNDONE' => 'No longer combined',
    _ => 'Status updated',
  };

  /// Updates inside a stage (progress, notes, a problem on site, another
  /// report joining) don't move the report on, so they show as a small dot; every other step is a stage
  /// change and gets its own icon (Franz, Dec 20).
  bool get isStage =>
      kind != 'STAGE' &&
      kind != 'WORK_NOTE' &&
      kind != 'FIELD_ISSUE' &&
      kind != 'COMBINED_FROM';

  /// What happened while the work was on, shown under In Progress. Work an
  /// earlier team did belongs to the history, not to the team that has the
  /// job now.
  static List<JourneyStep> workUpdates(List<JourneyStep> steps) => [
    for (final step in steps.skip(
      steps.lastIndexWhere(
            (step) => step.kind == 'TEAM_CHANGED' || step.kind == 'TAKEN_BACK',
          ) +
          1,
    ))
      if (const {
        'STAGE',
        'WORK_NOTE',
        'FIELD_ISSUE',
        'SENT_BACK',
      }.contains(step.kind))
        step,
  ];

  /// Index of the latest stage change, the report's current stage, which is
  /// drawn larger. -1 when there is none.
  static int currentStageIndex(List<JourneyStep> steps) {
    for (var i = steps.length - 1; i >= 0; i--) {
      if (steps[i].isStage) return i;
    }
    return -1;
  }

  IconData get icon => switch (kind) {
    'SUBMITTED' => AppIcons.statusSubmitted,
    'ROUTED' => AppIcons.municipality,
    'REVIEW_STARTED' ||
    'TAKEN_BACK' ||
    'COMBINE_UNDONE' => AppIcons.statusUnderReview,
    'COMBINED_INTO' => AppIcons.report,
    'ASSIGNED' || 'TEAM_CHANGED' => AppIcons.statusAssigned,
    'WORK_STARTED' => AppIcons.statusInProgress,
    'COMPLETION_SUBMITTED' => AppIcons.statusPendingApproval,
    'SENT_BACK' => AppIcons.statusSentBack,
    'RESOLVED' => AppIcons.statusResolved,
    'REJECTED' => AppIcons.statusRejected,
    _ => AppIcons.info,
  };

  /// Ink for the stage icon, matching the status badges.
  Color ink(AppSemanticColors c, ColorScheme scheme) => switch (kind) {
    'SUBMITTED' || 'ROUTED' => c.statusSubmittedText,
    'REVIEW_STARTED' ||
    'TAKEN_BACK' ||
    'COMBINE_UNDONE' => c.statusUnderReviewText,
    'ASSIGNED' || 'TEAM_CHANGED' => c.statusAssignedText,
    'WORK_STARTED' => c.statusInProgressText,
    'COMPLETION_SUBMITTED' => c.statusPendingApprovalText,
    'SENT_BACK' => c.warningText,
    'RESOLVED' => c.statusResolvedText,
    'REJECTED' => c.statusRejectedText,
    _ => scheme.onSurfaceVariant,
  };

  /// Something went wrong here, so its dot is amber.
  bool get needsAttention =>
      kind == 'FIELD_ISSUE' || kind == 'SENT_BACK' || kind == 'REJECTED';

  Color dotColor(AppSemanticColors c, ColorScheme scheme) =>
      needsAttention ? c.warning : scheme.onSurfaceVariant;

  String? get by => switch (actorRole) {
    'CITIZEN' => 'Reporter',
    'MUNICIPAL' => 'Municipal officer',
    'MAINTENANCE' => 'Maintenance team',
    'MINISTRY' => 'Ministry',
    'ADMIN' => 'Admin',
    _ => null,
  };
}

/// Loads a report's history. Tests replace it; failures show no card.
typedef JourneyHistoryLoader =
    Future<List<JourneyStep>> Function(String reportId);

Future<List<JourneyStep>> _loadFromApi(String reportId) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) return const [];
  final report = await ApiClient.instance.getReport(reportId, idToken: token);
  return JourneyStep.listFrom(report['history']);
}

/// Loads one report's history for [builder]. Until it is here, or when it
/// can't be read, the list is empty.
class ReportHistory extends StatefulWidget {
  const ReportHistory({
    super.key,
    required this.reportId,
    required this.builder,
    this.loader,
    this.reloadKey,
  });

  /// Null has no history to load.
  final String? reportId;
  final Widget Function(List<JourneyStep> steps) builder;
  final JourneyHistoryLoader? loader;

  /// Change it (for example the report's updatedAt) to load again.
  final Object? reloadKey;

  @override
  State<ReportHistory> createState() => _ReportHistoryState();
}

class _ReportHistoryState extends State<ReportHistory> {
  List<JourneyStep> _steps = const [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReportHistory old) {
    super.didUpdateWidget(old);
    if (old.reportId != widget.reportId) _steps = const [];
    if (old.reportId != widget.reportId || old.reloadKey != widget.reloadKey) {
      _load();
    }
  }

  Future<void> _load() async {
    final request = ++_request;
    final id = widget.reportId;
    if (id == null) return;
    final loader =
        widget.loader ?? ReportHistoryCard.debugLoader ?? _loadFromApi;
    List<JourneyStep> steps;
    try {
      steps = await loader(id);
    } catch (_) {
      // A failed check leaves the steps that are already on screen.
      steps = _steps;
    }
    if (!mounted || request != _request) return;
    setState(() => _steps = steps);
  }

  @override
  Widget build(BuildContext context) => widget.builder(_steps);
}

/// The full, ordered history of one report, shared by every view that shows
/// it. Closed it shows the latest step; tapped it opens to every step,
/// oldest first. Shows nothing until a non-empty history has loaded.
class ReportHistoryCard extends StatelessWidget {
  const ReportHistoryCard({
    super.key,
    required this.reportId,
    this.loader,
    this.reloadKey,
  });

  final String reportId;
  final JourneyHistoryLoader? loader;

  /// Change it (for example the report's updatedAt) to load again.
  final Object? reloadKey;

  @visibleForTesting
  static JourneyHistoryLoader? debugLoader;

  @override
  Widget build(BuildContext context) => ReportHistory(
    reportId: reportId,
    loader: loader,
    reloadKey: reloadKey,
    builder: (steps) => JourneyHistoryCard(steps: steps),
  );
}

/// [JourneyHistoryView] that opens and closes by itself.
class JourneyHistoryCard extends StatefulWidget {
  const JourneyHistoryCard({super.key, required this.steps});

  final List<JourneyStep> steps;

  @override
  State<JourneyHistoryCard> createState() => _JourneyHistoryCardState();
}

class _JourneyHistoryCardState extends State<JourneyHistoryCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => JourneyHistoryView(
    steps: widget.steps,
    open: _open,
    onToggle: () => setState(() => _open = !_open),
  );
}

/// The card itself, for a history already in hand.
class JourneyHistoryView extends StatelessWidget {
  const JourneyHistoryView({
    super.key,
    required this.steps,
    required this.open,
    required this.onToggle,
  });

  final List<JourneyStep> steps;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    if (steps.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>()!;
    final latest = steps.last;
    final currentStage = JourneyStep.currentStageIndex(steps);
    final count = steps.length == 1 ? '1 step' : '${steps.length} steps';
    return Container(
      key: const ValueKey('report-history-card'),
      // Space above only while there is a card to show.
      margin: const EdgeInsets.only(top: AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppComponentRadius.card,
        border: Border.all(
          color: semantic.glassBorder,
          width: AppDimensions.borderWidthThin,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: open,
            child: InkWell(
              key: const ValueKey('report-history-toggle'),
              borderRadius: AppComponentRadius.card,
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Full history',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: AppFontWeight.semiBold,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xs / 2),
                          Text(
                            '${latest.title} · ${formatCivicMoment(latest.at)} · $count',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AnimatedRotation(
                      turns: open ? 0.5 : 0,
                      duration: AppMotionDuration.moderate,
                      curve: AppMotionCurve.emphasized,
                      child: Icon(
                        AppIcons.chevronDown,
                        size: AppIconSize.md,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          AnimatedSize(
            duration: AppMotionDuration.moderate,
            curve: AppMotionCurve.emphasized,
            alignment: Alignment.topCenter,
            child: open
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      0,
                      AppSpacing.md,
                      AppSpacing.sm,
                    ),
                    child: Column(
                      children: [
                        for (var i = 0; i < steps.length; i++)
                          _StepRow(
                            step: steps[i],
                            last: i == steps.length - 1,
                            current: i == currentStage,
                          ),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

/// Marker column width: the current stage's icon size, so icons, dots and
/// the connecting line share one centre.
const double _markerWidth = AppSpacing.xxl;
const double _iconSize = AppSpacing.xl;

/// One line of a report's journey: a stage with its icon, or an update inside
/// a stage with a small dot. Full history and the Progress card both draw it.
class JourneyRow extends StatelessWidget {
  /// The [current] stage is drawn larger, with a ring.
  const JourneyRow.stage({
    super.key,
    required IconData this.icon,
    required this.ink,
    required this.current,
    required this.last,
    required this.child,
    this.markerKey,
  });

  const JourneyRow.update({
    super.key,
    required this.ink,
    required this.last,
    required this.child,
  }) : icon = null,
       current = false,
       markerKey = null;

  /// Text beside the line, with nothing on it.
  const JourneyRow.plain({super.key, required this.last, required this.child})
    : icon = null,
      ink = null,
      current = false,
      markerKey = null;

  final IconData? icon;
  final Color? ink;
  final bool current;
  final bool last;
  final Key? markerKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final ink = this.ink;
    final size = current ? _markerWidth : _iconSize;
    final marker = ink == null
        ? null
        : icon != null
        ? Container(
            key: markerKey,
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Color.alphaBlend(
                ink.withValues(alpha: 0.14),
                colors.surface,
              ),
              boxShadow: current
                  ? [
                      BoxShadow(
                        color: ink.withValues(alpha: 0.22),
                        spreadRadius: AppSpacing.xs * 0.66,
                      ),
                    ]
                  : null,
            ),
            child: Icon(
              icon,
              size: current ? AppIconSize.md : AppIconSize.sm,
              color: ink,
            ),
          )
        : Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs + 3),
            child: Container(
              key: const ValueKey('journey-sub-dot'),
              width: AppSpacing.sm,
              height: AppSpacing.sm,
              decoration: BoxDecoration(shape: BoxShape.circle, color: ink),
            ),
          );
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: _markerWidth,
            child: Column(
              children: [
                if (marker != null)
                  SizedBox(
                    height: icon == null ? AppSpacing.md : size,
                    child: marker,
                  ),
                if (!last)
                  Expanded(
                    child: Container(width: 2, color: semantic.glassBorder),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                // The first line of text sits level with the icon.
                top: icon == null ? 0 : (size - AppSpacing.lg) / 2,
                bottom: AppSpacing.md,
              ),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.last,
    required this.current,
  });

  final JourneyStep step;
  final bool last;

  /// The latest stage change: drawn larger, title in semibold.
  final bool current;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final meta = [formatCivicMoment(step.at), ?step.by].join(' · ');
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          step.title,
          style: theme.textTheme.bodyMedium?.copyWith(
            fontWeight: current ? AppFontWeight.semiBold : AppFontWeight.medium,
          ),
        ),
        Text(
          meta,
          style: theme.textTheme.labelSmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
        if (step.note != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: colors.surfaceContainer,
              borderRadius: AppComponentRadius.inputField,
            ),
            child: Text(step.note!, style: theme.textTheme.bodySmall),
          ),
        ],
      ],
    );
    return step.isStage
        ? JourneyRow.stage(
            markerKey: ValueKey(
              current ? 'journey-current-stage' : 'journey-stage-${step.kind}',
            ),
            icon: step.icon,
            ink: step.ink(semantic, colors),
            current: current,
            last: last,
            child: text,
          )
        : JourneyRow.update(
            ink: step.dotColor(semantic, colors),
            last: last,
            child: text,
          );
  }
}
