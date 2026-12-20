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
    this.teamName,
    this.actorRole,
  });

  final String kind;
  final DateTime at;
  final int? progressPercent;
  final String? note;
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
          note: text(item['note']),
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
    'COMPLETION_SUBMITTED' => 'Work finished, awaiting approval',
    'SENT_BACK' => 'Sent back to the team',
    'RESOLVED' => 'Resolved',
    'REJECTED' => 'Not accepted',
    _ => 'Status updated',
  };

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

/// The full, ordered history of one report, shared by every view that shows
/// it. Closed it shows the latest step; tapped it opens to every step,
/// oldest first. Shows nothing until a non-empty history has loaded.
class ReportHistoryCard extends StatefulWidget {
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
  State<ReportHistoryCard> createState() => _ReportHistoryCardState();
}

class _ReportHistoryCardState extends State<ReportHistoryCard> {
  List<JourneyStep> _steps = const [];
  bool _open = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(ReportHistoryCard old) {
    super.didUpdateWidget(old);
    if (old.reportId != widget.reportId || old.reloadKey != widget.reloadKey)
      _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final loader =
        widget.loader ?? ReportHistoryCard.debugLoader ?? _loadFromApi;
    List<JourneyStep> steps;
    try {
      steps = await loader(widget.reportId);
    } catch (_) {
      steps = const [];
    }
    if (!mounted || request != _request) return;
    setState(() => _steps = steps);
  }

  @override
  Widget build(BuildContext context) => JourneyHistoryView(
    steps: _steps,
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
    final count = steps.length == 1 ? '1 step' : '${steps.length} steps';
    return Container(
      key: const ValueKey('report-history-card'),
      margin: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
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
                            '${latest.title} · ${formatCivicTimestamp(latest.at)} · $count',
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
                          _StepRow(step: steps[i], last: i == steps.length - 1),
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

class _StepRow extends StatelessWidget {
  const _StepRow({required this.step, required this.last});

  final JourneyStep step;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>()!;
    final dot = switch (step.kind) {
      'RESOLVED' => semantic.success,
      'REJECTED' || 'SENT_BACK' || 'FIELD_ISSUE' => semantic.warning,
      _ => last ? colors.primary : colors.onSurfaceVariant,
    };
    final meta = [formatCivicTimestamp(step.at), ?step.by].join(' · ');
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: AppSpacing.lg,
            child: Column(
              children: [
                const SizedBox(height: AppSpacing.xs + 2),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
                ),
                if (!last)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.only(top: AppSpacing.xs),
                      color: semantic.glassBorder,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    step.title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: AppFontWeight.medium,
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
              ),
            ),
          ),
        ],
      ),
    );
  }
}
