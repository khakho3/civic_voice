import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/report_status.dart';
import '../../../models/team_availability.dart';
import '../../../services/app_haptics.dart';
import '../../../utils/report_deadline.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/deadline_field.dart';
import '../../../widgets/focused_search.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_rows.dart';
import '../../admin/models/admin_maintenance_team_data.dart';
import '../../admin/services/admin_maintenance_team_directory.dart';
import '../services/municipal_report_directory.dart';
import '../widgets/municipal_record.dart';

enum MunicipalAssignTeamViewState {
  loading,
  loaded,
  empty,
  assigned,
  error,
  offline,
  permissionDenied,
  disabled,
}

/// Who gets the job (Figma 58:772). The team is told at once, so it asks
/// first. For a job a team already has, it moves the job to another one.
class MunicipalAssignTeamScreen extends StatefulWidget {
  const MunicipalAssignTeamScreen({
    super.key,
    this.referenceId = 'REQ-8421',
    this.status = ReportStatus.underReview,
    this.initialState = MunicipalAssignTeamViewState.loaded,
    this.onBack,
    this.onBackToList,
    this.onBackToReport,
  });

  final String referenceId;
  final ReportStatus status;
  final MunicipalAssignTeamViewState initialState;

  /// To the checklist, or to the job when its team is being changed.
  final VoidCallback? onBack;

  /// To Incoming Reports, or Active Reports when the team was changed.
  final VoidCallback? onBackToList;
  final VoidCallback? onBackToReport;

  @override
  State<MunicipalAssignTeamScreen> createState() =>
      _MunicipalAssignTeamScreenState();
}

class _MunicipalAssignTeamScreenState extends State<MunicipalAssignTeamScreen>
    with MunicipalRecord<MunicipalAssignTeamScreen> {
  late MunicipalAssignTeamViewState _state = widget.initialState;
  String _query = '';
  bool _availableOnly = false;
  String? _selectedId;
  DeadlinePick _deadline = DeadlinePick.none;
  bool _assigning = false;
  bool _confirming = false;
  String? _error;

  /// Whether a team had the job when this opened, and which. Kept, so the page
  /// that says it is done tells what was done.
  late final bool _changing;
  late final String? _oldTeamId, _oldTeam;
  String get _oldName => _oldTeam ?? 'The team';

  /// Kept for the page that says it is done.
  ({MaintenanceTeam team, DateTime? dueAt})? _done;

  @override
  String get referenceId => widget.referenceId;
  @override
  ReportStatus get openedStatus => widget.status;

  static MaintenanceTeamDirectory get _directory =>
      MaintenanceTeamDirectory.instance;

  @override
  void initState() {
    super.initState();
    _changing = _teamHasJob;
    _oldTeamId = report.assignedTeamId;
    _oldTeam = report.teamName;
    _directory.teams.addListener(_teamsChanged);
    // The list wasn't read at sign-in, so read it now.
    if (live && _state == MunicipalAssignTeamViewState.loading) _reload();
  }

  @override
  void dispose() {
    _directory.teams.removeListener(_teamsChanged);
    super.dispose();
  }

  bool get _teamHasJob =>
      report.status == ReportStatus.assigned ||
      report.status == ReportStatus.inProgress;

  void _teamsChanged() {
    if (!mounted) return;
    setState(() {
      if ((_state == MunicipalAssignTeamViewState.empty ||
              _state == MunicipalAssignTeamViewState.loading) &&
          _directory.teams.value.isNotEmpty) {
        _state = MunicipalAssignTeamViewState.loaded;
      }
    });
  }

  /// Whether the API knows deadlines; an older one ignores them.
  bool get _hasDeadlines => report.deadline != null;

  static bool _offDuty(MaintenanceTeam team) =>
      team.availability == TeamAvailability.offDuty;

  List<MaintenanceTeam> _found(String query) {
    final wanted = query.trim().toLowerCase();
    return _directory.teams.value
        .where(
          (team) =>
              !(_changing &&
                  (team.teamId == _oldTeamId || team.name == _oldTeam)) &&
              (wanted.isEmpty ||
                  team.name.toLowerCase().contains(wanted) ||
                  (team.leadName?.toLowerCase().contains(wanted) ?? false)),
        )
        .toList();
  }

  MaintenanceTeam? get _selected {
    for (final team in _directory.teams.value) {
      if (team.teamId == _selectedId && !_offDuty(team)) return team;
    }
    return null;
  }

  bool get _usable =>
      _state == MunicipalAssignTeamViewState.loaded &&
      !_assigning &&
      _error == null;

  void _select(MaintenanceTeam team) {
    if (!_usable || _offDuty(team)) return;
    AppHaptics.activate();
    setState(() => _selectedId = team.teamId);
  }

  Future<void> _assign() async {
    final team = _selected;
    if (team == null || !_usable || _confirming || !_deadline.ready()) return;
    final dueAt = _hasDeadlines ? _deadline.dueAt() : null;
    _confirming = true;
    final confirmed = await showConfirmDialog(
      context,
      title: _changing ? 'Move to ${team.name}?' : 'Assign ${team.name}?',
      message: _changing
          ? '$_oldName is told to stop and its progress is cleared. '
                '${team.name} starts fresh.${_due(dueAt)}'
          : 'They are told about $referenceId now.${_due(dueAt)}',
      confirmLabel: _changing ? 'Move' : 'Assign',
    );
    _confirming = false;
    if (!mounted || !confirmed) return;
    setState(() => _assigning = true);
    try {
      await MunicipalReportDirectory.instance.assignTeamOnServer(
        referenceId,
        team.teamId,
        team.name,
        dueAt: dueAt,
      );
      if (!mounted) return;
      setState(() {
        _assigning = false;
        _done = (team: team, dueAt: dueAt);
        _state = MunicipalAssignTeamViewState.assigned;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _assigning = false;
        _error = refusedMessage(error) ?? ReportNotSavedCard.unconfirmed;
      });
    }
  }

  static String _due(DateTime? dueAt) =>
      dueAt == null ? '' : ' Due ${formatDeadline(dueAt)}.';

  Future<void> _reload() async {
    try {
      await MunicipalReportDirectory.instance.refresh();
      await _directory.refreshForMunicipal();
      if (!mounted) return;
      setState(() {
        _error = null;
        _state = _directory.teams.value.isEmpty
            ? MunicipalAssignTeamViewState.empty
            : MunicipalAssignTeamViewState.loaded;
      });
    } catch (_) {
      if (mounted) setState(() => _state = MunicipalAssignTeamViewState.error);
    }
  }

  Widget? get _view {
    switch (_state) {
      case MunicipalAssignTeamViewState.loading:
        return const GhanaLoadingIndicator();
      case MunicipalAssignTeamViewState.assigned:
        final done = _done;
        return ReportDone(
          title: _changing ? 'Team changed' : 'Team assigned',
          message:
              '${done?.team.name ?? 'The team'} has this report now.'
              '${_due(done?.dueAt)}',
          reference: 'Report $referenceId',
          actions: [
            ReportAction(
              _changing ? 'Back to active reports' : 'Back to incoming reports',
              onPressed: widget.onBackToList,
            ),
          ],
          children: [
            if (done != null)
              ReportTeamCard(
                team: done.team.name,
                person: done.team.leadName,
                phone: done.team.leadPhone,
                role: 'Team lead',
              ),
          ],
        );
      case MunicipalAssignTeamViewState.error:
        return ReportStateView.failed(
          title: "Couldn't load the teams",
          onRetry: _reload,
        );
      case MunicipalAssignTeamViewState.permissionDenied:
        return ReportStateView.denied(
          actionLabel: 'Go back',
          onLeave: widget.onBack,
        );
      default:
        break;
    }
    if (live) {
      if ((report.status != ReportStatus.underReview && !_teamHasJob) ||
          !report.reviewedByCurrentUser) {
        return ReportStateView(
          icon: AppIcons.permissionDenied,
          title: "You can't assign this report",
          message:
              'Only the officer reviewing it can, before the work is sent in.',
          actionLabel: 'Back to the report',
          onAction: widget.onBackToReport,
        );
      }
      if (!_teamHasJob && report.verifiedAt == null) {
        return ReportStateView(
          icon: AppIcons.team,
          title: 'Finish the checklist first',
          message: 'A team can be assigned once the required checks are saved.',
          actionLabel: 'Open the checklist',
          onAction: widget.onBack,
        );
      }
    }
    if (_state == MunicipalAssignTeamViewState.empty) {
      return ReportStateView(
        icon: AppIcons.team,
        title: 'No teams yet',
        message:
            'Ask an administrator to create a maintenance team for your '
            'assembly.',
        // Trying again can't help until a team exists, so the way out leads.
        actionLabel: _changing
            ? 'Back to active reports'
            : 'Back to incoming reports',
        onAction: widget.onBackToList,
        secondLabel: 'Try again',
        onSecond: _reload,
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    final teams = _found(_query)
        .where(
          (team) =>
              !_availableOnly ||
              team.availability == TeamAvailability.available,
        )
        .toList();
    // Once a team has the job the checklist is over, so Back skips it and
    // shows the report as it stands now.
    final checklistOver =
        _state == MunicipalAssignTeamViewState.assigned &&
        !_changing &&
        widget.onBackToReport != null;
    final page = ReportPage(
      title: _changing ? 'Change team' : 'Assign a team',
      onBack: checklistOver ? widget.onBackToReport : widget.onBack,
      state: _view,
      main: [
        if (_state == MunicipalAssignTeamViewState.offline)
          const ReportOfflineNotice(),
        if (_state == MunicipalAssignTeamViewState.disabled)
          const PaneCard(
            icon: AppIcons.warning,
            title: 'No longer open for assignment',
            children: [],
          ),
        if (_error != null)
          ReportNotSavedCard(message: _error!, onReload: _reload),
        ReportHead(
          title: report.title,
          facts: [
            report.referenceId,
            report.category.label,
            recordedText(report.locationLabel),
          ],
          description: _changing ? '$_oldName has it now.' : null,
        ),
        if (_hasDeadlines)
          CompactCard(
            child: DeadlineField(
              value: _deadline,
              enabled: _usable,
              note: _changing && report.deadline?.dueAt != null
                  ? "$_oldName's deadline is removed."
                  : null,
              onChanged: (value) => setState(() => _deadline = value),
            ),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchTriggerField(
              hintText: 'Search maintenance teams',
              query: _query,
              enabled: _usable,
              onClear: () => setState(() => _query = ''),
              onOpen: () async {
                final value = await showFocusedSearch(
                  context,
                  screenKey: 'municipal-assign-team',
                  hintText: 'Search maintenance teams',
                  initialQuery: _query,
                  results: (query) => [
                    for (final team in _found(query))
                      FocusedSearchResult(
                        title: team.name,
                        subtitle: _teamLine(team),
                        onSelected: _offDuty(team) ? null : () => _select(team),
                      ),
                  ],
                );
                if (mounted && value != null) setState(() => _query = value);
              },
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final (label, value) in const [
                  ('All', false),
                  ('Available', true),
                ])
                  CivicFilterChip(
                    label: label,
                    selected: _availableOnly == value,
                    onTap: !_usable
                        ? null
                        : () {
                            AppHaptics.activate();
                            setState(() => _availableOnly = value);
                          },
                  ),
              ],
            ),
          ],
        ),
        if (teams.isEmpty)
          const PaneFacts(['No teams to show.'])
        else
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, team) in teams.indexed) ...[
                if (index > 0)
                  const SizedBox(height: AppSpacing.sm + AppSpacing.xs),
                _TeamRow(
                  key: ValueKey('assign-team-${team.teamId}'),
                  team: team,
                  selected: team.teamId == selected?.teamId,
                  onTap: _usable && !_offDuty(team)
                      ? () => _select(team)
                      : null,
                ),
              ],
            ],
          ),
      ],
      actions: [
        ReportAction(
          _changing
              ? selected == null
                    ? 'Change team'
                    : 'Move to ${selected.name}'
              : selected == null
              ? 'Assign team'
              : 'Assign ${selected.name}',
          busy: _assigning,
          busyLabel: _changing ? 'Changing team' : 'Assigning',
          onPressed: selected != null && _usable && _deadline.ready()
              ? _assign
              : null,
        ),
      ],
    );
    return PopScope(
      canPop: !checklistOver,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) widget.onBackToReport?.call();
      },
      child: page,
    );
  }
}

/// "Lead: Kofi Boateng · Busy · 3 open jobs", or "Off duty until 5 Jan".
String _teamLine(MaintenanceTeam team) => [
  team.leadName == null ? 'No lead set' : 'Lead: ${team.leadName}',
  team.availabilityLabel,
].join(' · ');

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    super.key,
    required this.team,
    required this.selected,
    required this.onTap,
  });

  final MaintenanceTeam team;
  final bool selected;

  /// Null when the team can't be picked.
  final VoidCallback? onTap;

  static const double _tile = 44;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: onTap != null,
      child: PressScale(
        enabled: onTap != null,
        child: Opacity(
          opacity: onTap == null && !selected ? 0.7 : 1,
          child: Material(
            color: selected ? paleGold(context) : theme.colorScheme.surface,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: AppRadius.allMd,
              side: BorderSide(
                color: selected
                    ? theme.colorScheme.primary
                    : semantic.glassBorder,
                width: selected ? 2 : 1,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm + AppSpacing.xs),
                child: Row(
                  children: [
                    Container(
                      width: _tile,
                      height: _tile,
                      decoration: BoxDecoration(
                        color: paleGold(context),
                        borderRadius: AppRadius.allMd,
                      ),
                      child: Icon(
                        AppIcons.team,
                        size: AppIconSize.md,
                        color: semantic.actionText,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(team.name, style: theme.textTheme.labelLarge),
                          PaneFacts([_teamLine(team)]),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    _RadioMark(selected: selected),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Only a mark: the whole row is the control.
class _RadioMark extends StatelessWidget {
  const _RadioMark({required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppSemanticColors.of(context).actionText
        : Theme.of(context).colorScheme.outline;
    return Container(
      width: AppIconSize.md,
      height: AppIconSize.md,
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 2),
      ),
      child: selected
          ? DecoratedBox(
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            )
          : null,
    );
  }
}
