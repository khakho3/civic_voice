import '../../../core/widgets/ghana_refresh_indicator.dart';
import 'package:flutter/material.dart';

import '../../../widgets/search_filter_list.dart';
import '../../../widgets/focused_search.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/report_status.dart';
import '../../../models/team_availability.dart';
import '../../../services/api_client.dart';
import '../models/team_data.dart';
import '../../../widgets/glass_card.dart';
import '../../../widgets/text_filter_chips.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/busy_indicator.dart';
import '../../admin/models/admin_maintenance_team_data.dart';
import '../../admin/services/admin_maintenance_team_directory.dart';
import '../services/municipal_report_directory.dart';
import '../widgets/municipal_detail_header.dart';
import '../widgets/officer_contact_row.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/status_badge.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';
import '../../../widgets/app_message.dart';
import '../../../utils/report_deadline.dart';
import '../../../widgets/deadline_field.dart';

/// MUN-005 — Assign Maintenance Team.
///
/// Approved states (Figma "05 - Assigned Team" section): Default, Loading,
/// Empty ("No Teams Available"), Success ("Team Assigned"), Error
/// ("Assignment Failed"), Offline, Permission, Disabled.
///
/// Unlike Report Review/Verification, this screen has a single failure
/// point (the assignment submission, not a separate report-load failure),
/// so the approved "Error" state maps to that submission failure here.
///
/// No bottom navigation — a drill-down detail screen reached from
/// Verification's "Assign Maintenance Team" action, not a tab destination.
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

class MunicipalAssignTeamScreen extends StatefulWidget {
  const MunicipalAssignTeamScreen({
    super.key,
    this.referenceId = 'REQ-8421',
    this.status = ReportStatus.underReview,
    this.initialState = MunicipalAssignTeamViewState.loaded,
    this.onBack,
    this.onNavigateToDashboard,
  });

  final String referenceId;
  final ReportStatus status;
  final MunicipalAssignTeamViewState initialState;

  /// Pops one level — wired to the header's back arrow, and to
  /// Permission's single "Back" action (see below).
  final VoidCallback? onBack;

  /// Returns all the way to the Dashboard tab. Used by Empty/Assigned/Error.
  /// Deliberately *not* used by Permission here: unlike Report
  /// Review/Verification's Permission state, the approved MUN-005 frame
  /// shows a single "Back" action rather than "Return to Dashboard" — this
  /// screen is reached mid-flow from Verification, so returning to the
  /// report it's about is more useful than jumping to Dashboard.
  final VoidCallback? onNavigateToDashboard;

  @override
  State<MunicipalAssignTeamScreen> createState() =>
      _MunicipalAssignTeamScreenState();
}

class _MunicipalAssignTeamScreenState extends State<MunicipalAssignTeamScreen> {
  late MunicipalAssignTeamViewState _state = widget.initialState;
  late final AssignTeamData _data;
  final _searchController = TextEditingController();
  TeamFilter _filter = TeamFilter.all;

  // First team pre-selected, matching every approved frame that shows a
  // selection already made — reads live from MaintenanceTeamDirectory
  // (the same real, Admin-provisioned teams Admin's own Maintenance Teams
  // screen manages) rather than a separate Municipal-only mock list, so
  // assigning here is a real action against a real team.
  String? _selectedTeamId;
  DeadlinePick _deadline = DeadlinePick.none;

  /// Whether the API knows deadlines; an older one ignores them.
  bool _hasDeadlines = false;

  /// Kept for the success message.
  DateTime? _assignedDueAt;
  bool _assigning = false;
  bool _confirming = false;

  /// Server explanation for a refused assignment (wrong assembly, not the
  /// reviewing officer, report already moved). Null for transport failures.
  String? _errorMessage;
  bool _errorNeedsReload = false;

  @override
  void initState() {
    super.initState();
    MaintenanceTeamDirectory.instance.teams.addListener(_teamsChanged);
    final report = MunicipalReportDirectory.instance.byReferenceId(
      widget.referenceId,
    );
    _data = report?.apiId == null
        ? AssignTeamData.mock()
        : AssignTeamData.fromReport(report!);
    _hasDeadlines = report?.deadline != null;
    _searchController.addListener(() => setState(() {}));
    final teams = MaintenanceTeamDirectory.instance.teams.value;
    if (teams.isNotEmpty) _selectedTeamId = teams.first.teamId;
  }

  void _teamsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    MaintenanceTeamDirectory.instance.teams.removeListener(_teamsChanged);
    _searchController.dispose();
    super.dispose();
  }

  /// Real filtering/search — unlike the old static mockup, which showed
  /// every team unchanged regardless of which filter chip was "selected".
  List<MaintenanceTeam> get _visibleTeams {
    var teams = MaintenanceTeamDirectory.instance.teams.value.toList();
    final query = _searchController.text.trim().toLowerCase();
    if (query.isNotEmpty) {
      teams = teams.where((t) => t.name.toLowerCase().contains(query)).toList();
    }
    if (_filter == TeamFilter.available) {
      teams = teams
          .where((t) => t.availability == TeamAvailability.available)
          .toList();
    }
    return teams;
  }

  MaintenanceTeam? get _selectedTeam {
    for (final team in MaintenanceTeamDirectory.instance.teams.value) {
      if (team.teamId == _selectedTeamId) return team;
    }
    return null;
  }

  void _selectTeam(MaintenanceTeam team) {
    if (team.availability == TeamAvailability.offDuty) return;
    setState(() => _selectedTeamId = team.teamId);
  }

  Future<void> _submitAssign() async {
    final team = _selectedTeam;
    if (_assigning ||
        _confirming ||
        team == null ||
        _state != MunicipalAssignTeamViewState.loaded ||
        team.availability == TeamAvailability.offDuty ||
        !_deadline.ready()) {
      return;
    }
    final dueAt = _hasDeadlines ? _deadline.dueAt() : null;
    _confirming = true;
    final confirmed = await showConfirmDialog(
      context,
      title: 'Assign this report?',
      message:
          'Assign ${widget.referenceId} to ${team.name}? This report can no longer be rejected after assignment.'
          '${dueAt == null ? '' : ' Due ${formatDeadline(dueAt)}.'}',
      confirmLabel: 'Assign Team',
    );
    _confirming = false;
    if (!mounted || !confirmed) return;
    setState(() => _assigning = true);
    try {
      await MunicipalReportDirectory.instance.assignTeamOnServer(
        widget.referenceId,
        team.teamId,
        team.name,
        dueAt: dueAt,
      );
      if (mounted) {
        setState(() {
          _assigning = false;
          _assignedDueAt = dueAt;
          _state = MunicipalAssignTeamViewState.assigned;
        });
      }
    } catch (error) {
      if (mounted) {
        final status = error is ApiException ? error.statusCode : null;
        setState(() {
          _assigning = false;
          _errorNeedsReload = status == 409;
          _errorMessage = switch (status) {
            409 =>
              'This report changed since you opened it. Reload to see its '
                  'current status before assigning.',
            400 || 403 || 404 => (error as ApiException).message,
            _ => null,
          };
          _state = MunicipalAssignTeamViewState.error;
        });
      }
    }
  }

  /// "Try again" used to call [_submitAssign] while the screen was still in
  /// the error state, which its guard rejects, so the button did nothing.
  Future<void> _retryAssign() async {
    if (_errorNeedsReload) {
      try {
        await MunicipalReportDirectory.instance.refresh();
      } catch (_) {
        // The reload view below stays in place; the team list reload reports
        // its own failure.
      }
      await _retryLoad();
      if (mounted) {
        setState(() {
          _errorMessage = null;
          _errorNeedsReload = false;
        });
      }
      return;
    }
    setState(() {
      _errorMessage = null;
      _state = MunicipalAssignTeamViewState.loaded;
    });
    await _submitAssign();
  }

  Future<void> _retryLoad() async {
    // Keep the retry view in place; its action owns busy feedback.
    try {
      await MaintenanceTeamDirectory.instance.refreshForMunicipal();
      if (!mounted) return;
      final teams = MaintenanceTeamDirectory.instance.teams.value;
      setState(() {
        _state = teams.isEmpty
            ? MunicipalAssignTeamViewState.empty
            : MunicipalAssignTeamViewState.loaded;
        if (teams.isNotEmpty && _selectedTeamId == null) {
          _selectedTeamId = teams.first.teamId;
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _state = MunicipalAssignTeamViewState.empty);
      showAppMessage(
        context,
        'Could not refresh teams. Check your connection and try again.',
        tone: AppMessageTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final showActionBar =
        _state == MunicipalAssignTeamViewState.loaded ||
        _state == MunicipalAssignTeamViewState.offline ||
        _state == MunicipalAssignTeamViewState.disabled;
    final interactive =
        _state == MunicipalAssignTeamViewState.loaded && !_assigning;
    final selected = _selectedTeam;
    final canAssign =
        interactive &&
        selected != null &&
        selected.availability != TeamAvailability.offDuty &&
        _deadline.ready();
    final deadline = !_hasDeadlines
        ? null
        : DeadlineField(
            value: _deadline,
            enabled: interactive,
            onChanged: (value) => setState(() => _deadline = value),
          );
    // widget.status is fixed at whatever it was when this screen opened, so
    // without this the header would keep showing the pre-assignment status
    // (e.g. "Under Review") even after a team's actually been assigned.
    final effectiveStatus = _state == MunicipalAssignTeamViewState.assigned
        ? ReportStatus.assigned
        : widget.status;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  SizedBox(height: MunicipalDetailHeader.topInset(context)),
                  if (_state == MunicipalAssignTeamViewState.offline)
                    const _OfflineBanner(),
                  Expanded(
                    child: switch (_state) {
                      MunicipalAssignTeamViewState.loading =>
                        const GhanaLoadingIndicator(),
                      MunicipalAssignTeamViewState.loaded => _AssignBody(
                        data: _data,
                        deadline: deadline,
                        teams: _visibleTeams,
                        filter: _filter,
                        onFilterChanged: (filter) =>
                            setState(() => _filter = filter),
                        searchController: _searchController,
                        selected: selected,
                        onSelect: _selectTeam,
                        enabled: true,
                      ),
                      MunicipalAssignTeamViewState.offline => _AssignBody(
                        data: _data,
                        deadline: deadline,
                        teams: _visibleTeams,
                        filter: _filter,
                        onFilterChanged: (filter) =>
                            setState(() => _filter = filter),
                        searchController: _searchController,
                        selected: selected,
                        onSelect: _selectTeam,
                        enabled: true,
                      ),
                      MunicipalAssignTeamViewState.disabled => _AssignBody(
                        data: _data,
                        deadline: deadline,
                        teams: _visibleTeams,
                        filter: _filter,
                        onFilterChanged: null,
                        searchController: _searchController,
                        selected: selected,
                        onSelect: (_) {},
                        enabled: false,
                        disabledCaption:
                            'This report is no longer available for assignment.',
                      ),
                      MunicipalAssignTeamViewState.empty => AppStateMessage(
                        icon: AppIcons.team,
                        title: 'No Teams Available',
                        message:
                            'There are no maintenance teams set up for your '
                            'assembly yet. Ask your Admin to create one '
                            'before you can assign this report.',
                        primaryActionLabel: 'Refresh',
                        onPrimaryAction: _retryLoad,
                        secondaryActionLabel: 'Return to Dashboard',
                        onSecondaryAction: widget.onNavigateToDashboard,
                      ),
                      MunicipalAssignTeamViewState.assigned => Column(
                        children: [
                          Expanded(
                            child: AppStateMessage(
                              icon: AppIcons.success,
                              badgeColor: AppColors.success,
                              title: 'Team Assigned',
                              message:
                                  '${selected?.name ?? 'The maintenance team'} '
                                  'is now assigned to this report.'
                                  '${_assignedDueAt == null ? '' : ' Due ${formatDeadline(_assignedDueAt!)}.'}',
                              primaryActionLabel: 'Return to Dashboard',
                              onPrimaryAction: widget.onNavigateToDashboard,
                            ),
                          ),
                          if (selected?.leadName != null &&
                              selected?.leadPhone != null)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpacing.md,
                                0,
                                AppSpacing.md,
                                AppSpacing.md,
                              ),
                              child: OfficerContactRow(
                                officerName: selected!.leadName!,
                                officerPhone: selected.leadPhone!,
                                label: 'Team Lead',
                                icon: AppIcons.team,
                              ),
                            ),
                        ],
                      ),
                      MunicipalAssignTeamViewState.error => AppStateMessage(
                        icon: AppIcons.warning,
                        badgeColor: AppColors.error,
                        primaryActionColor: AppColors.error,
                        title: 'Assignment Failed',
                        message:
                            _errorMessage ??
                            'We couldn\'t assign this team. Check your '
                                'connection and try again.',
                        primaryActionLabel: _errorNeedsReload
                            ? 'Reload report'
                            : 'Try again',
                        onPrimaryAction: _retryAssign,
                        secondaryActionLabel: 'Back to Report',
                        onSecondaryAction: () => setState(
                          () => _state = MunicipalAssignTeamViewState.loaded,
                        ),
                      ),
                      MunicipalAssignTeamViewState.permissionDenied =>
                        AppStateMessage(
                          icon: AppIcons.permissionDenied,
                          badgeColor: AppColors.primary,
                          title: 'Access Restricted',
                          message:
                              'You do not have permission to assign maintenance '
                              'teams for this district.',
                          primaryActionLabel: 'Back',
                          onPrimaryAction: widget.onBack,
                        ),
                    },
                  ),
                  if (showActionBar)
                    _ActionBar(
                      enabled: canAssign && !_assigning,
                      busy: _assigning,
                      onAssign: _submitAssign,
                    ),
                ],
              ),
            ),
          ),
          Align(
            alignment: Alignment.topCenter,
            child: MunicipalDetailHeader(
              title: 'Assign Team',
              referenceId: widget.referenceId,
              onBack: widget.onBack,
              trailing: ReportStatusBadge(status: effectiveStatus),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Offline banner
// ---------------------------------------------------------------------------

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      color: AppColors.error.withValues(alpha: 0.12),
      child: Row(
        children: [
          const Icon(
            AppIcons.offline,
            size: AppIconSize.sm,
            color: AppColors.error,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              'No internet connection — changes will sync when you\'re '
              'back online',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: AppSemanticColors.of(context).errorText,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Body (Default / Offline / Disabled share this — only `enabled` differs)
// ---------------------------------------------------------------------------

class _AssignBody extends StatelessWidget {
  const _AssignBody({
    required this.data,
    required this.teams,
    required this.filter,
    required this.onFilterChanged,
    required this.searchController,
    required this.selected,
    required this.onSelect,
    required this.enabled,
    this.deadline,
    this.disabledCaption,
  });

  final AssignTeamData data;
  final List<MaintenanceTeam> teams;
  final TeamFilter filter;
  final ValueChanged<TeamFilter>? onFilterChanged;
  final TextEditingController searchController;
  final MaintenanceTeam? selected;
  final ValueChanged<MaintenanceTeam> onSelect;
  final bool enabled;
  final Widget? deadline;
  final String? disabledCaption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    return SearchFilterList(
      header: SearchFilterHeader(
        query: searchController.text,
        onQueryChanged: (value) => searchController.text = value,
        hintText: 'Search teams...',
        screenKey: 'municipal-assign-team',
        results: (query) => [
          for (final item
              in MaintenanceTeamDirectory.instance.teams.value.where(
                (team) =>
                    filter != TeamFilter.available ||
                    team.availability == TeamAvailability.available,
              ))
            if (item.name.toLowerCase().contains(query.toLowerCase()))
              FocusedSearchResult(
                title: item.name,
                subtitle: item.teamId,
                onSelected: enabled ? () => onSelect(item) : null,
              ),
        ],
        enabled: enabled,
        filters: TextFilterChips<TeamFilter>(
          enabled: enabled,
          options: [
            for (final option in TeamFilter.values)
              TextFilterOption(value: option, label: option.label),
          ],
          selected: filter,
          onSelected: (value) {
            if (enabled) onFilterChanged?.call(value);
          },
          padding: EdgeInsets.zero,
        ),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: [
          _ReportSummaryCard(data: data),
          const SizedBox(height: AppSpacing.lg),
          if (disabledCaption != null) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.sm),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainer,
                borderRadius: AppComponentRadius.inputField,
              ),
              child: Text(disabledCaption!, style: textTheme.bodySmall),
            ),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (deadline != null) ...[
            GlassCard(child: deadline!),
            const SizedBox(height: AppSpacing.lg),
          ],
          if (teams.isEmpty)
            Text(
              'No teams match your search.',
              style: textTheme.bodyMedium,
              textAlign: TextAlign.center,
            )
          else
            for (final team in teams) ...[
              _TeamCard(
                team: team,
                selected: selected?.name == team.name,
                enabled:
                    enabled && team.availability != TeamAvailability.offDuty,
                onTap: () => onSelect(team),
              ),
              if (team != teams.last) const SizedBox(height: AppSpacing.sm),
            ],
          if (selected != null) ...[
            const SizedBox(height: AppSpacing.lg),
            _AssignmentSummaryCard(team: selected!),
          ],
        ],
      ),
    );
  }
}

class _ReportSummaryCard extends StatelessWidget {
  const _ReportSummaryCard({required this.data});

  final AssignTeamData data;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(data.title, style: textTheme.headlineSmall),
          const SizedBox(height: AppSpacing.xs),
          Text(data.locationSummary, style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.sm),
          _NeutralTag(label: data.category.label),
          const SizedBox(height: AppSpacing.md),
        ],
      ),
    );
  }
}

class _NeutralTag extends StatelessWidget {
  const _NeutralTag({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        borderRadius: AppRadius.allXl,
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelMedium),
    );
  }
}

class _AvailabilityBadge extends StatelessWidget {
  const _AvailabilityBadge({required this.availability, required this.label});

  final TeamAvailability availability;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = availability.color ?? colorScheme.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        border: Border.all(color: color.withValues(alpha: 0.24)),
        borderRadius: AppRadius.allXl,
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: AppFontWeight.semiBold,
        ),
      ),
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({
    required this.team,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final MaintenanceTeam team;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;

    return Opacity(
      opacity: enabled || selected ? 1 : 0.5,
      child: GlassCard(
        onTap: enabled ? onTap : null,
        border: Border.all(
          color: selected
              ? AppSemanticColors.of(context).actionText
              : semantic.glassBorder,
          width: selected ? 2 : 1,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(team.name, style: textTheme.titleSmall),
                      Text(team.assembly.fullName, style: textTheme.bodySmall),
                    ],
                  ),
                ),
                _AvailabilityBadge(
                  availability: team.availability,
                  label: team.availabilityLabel,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Icon(
                  AppIcons.team,
                  size: AppIconSize.sm,
                  color: colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    '${team.leadName ?? 'No lead set'} · ${team.memberUserIds.length} members',
                    style: textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AssignmentSummaryCard extends StatelessWidget {
  const _AssignmentSummaryCard({required this.team});

  final MaintenanceTeam team;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasLeadContact = team.leadName != null && team.leadPhone != null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.24)),
        borderRadius: AppComponentRadius.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                AppIcons.info,
                size: AppIconSize.md,
                color: AppSemanticColors.of(context).actionText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  'Selected team: ${team.name}. Confirm below to assign this report.',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppSemanticColors.of(context).actionText,
                  ),
                ),
              ),
            ],
          ),
          if (hasLeadContact) ...[
            const SizedBox(height: AppSpacing.sm),
            OfficerContactRow(
              officerName: team.leadName!,
              officerPhone: team.leadPhone!,
              label: 'Team Lead',
              icon: AppIcons.team,
            ),
          ],
        ],
      ),
    );
  }
}

class _ActionBar extends StatelessWidget {
  const _ActionBar({
    required this.enabled,
    required this.onAssign,
    this.busy = false,
  });

  final bool enabled;
  final bool busy;
  final VoidCallback onAssign;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: semantic.glassBorder)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: PressScale(
          child: FilledButton.icon(
            onPressed: enabled ? onAssign : null,
            icon: const Icon(AppIcons.statusAssigned, size: AppIconSize.sm + 2),
            label: BusyLabel(
              busy: busy,
              busyLabel: 'Assign Team',
              child: const Text('Assign Team'),
            ),
          ),
        ),
      ),
    );
  }
}
