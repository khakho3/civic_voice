import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../services/api_client.dart';
import '../../../services/kept_read.dart';
import '../widgets/maintenance_scaffold.dart';
import '../widgets/team_status_card.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/stat_cell.dart';

/// One person on the crew's own team (API #17).
class CrewMember {
  const CrewMember({
    required this.publicId,
    required this.fullName,
    required this.isLead,
    required this.canUpdate,
    required this.isYou,
    this.phone,
  });

  final String publicId;
  final String fullName;
  final String? phone;
  final bool isLead;
  final bool canUpdate;
  final bool isYou;

  CrewMember copyWith({bool? canUpdate}) => CrewMember(
    publicId: publicId,
    fullName: fullName,
    phone: phone,
    isLead: isLead,
    canUpdate: canUpdate ?? this.canUpdate,
    isYou: isYou,
  );

  static CrewMember? fromApi(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['publicId'];
    final name = raw['fullName'];
    if (id is! String ||
        !RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(id) ||
        name is! String) {
      return null;
    }
    final phone = raw['phone'];
    return CrewMember(
      publicId: id,
      fullName: name,
      phone: phone is String && phone.trim().isNotEmpty ? phone.trim() : null,
      isLead: raw['isLead'] == true,
      canUpdate: raw['canUpdate'] == true,
      isYou: raw['isYou'] == true,
    );
  }
}

class CrewTeam {
  const CrewTeam({required this.status, required this.members});
  final CrewTeamStatus status;
  final List<CrewMember> members;

  static CrewTeam? fromApi(Map<String, dynamic>? json) {
    final status = CrewTeamStatus.fromApi(json);
    final raw = json?['members'];
    if (status == null || raw is! List) return null;
    final members = raw.map(CrewMember.fromApi).toList();
    if (members.any((m) => m == null)) return null;
    return CrewTeam(status: status, members: members.cast<CrewMember>());
  }
}

typedef CrewTeamLoader = Future<CrewTeam?> Function();
typedef CrewMemberRightsSaver =
    Future<bool> Function(String memberPublicId, bool canUpdate);

Future<CrewTeam?> _loadTeam() async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) return null;
  return CrewTeam.fromApi(await ApiClient.instance.getCrewTeam(idToken: token));
}

Future<bool> _saveRights(String id, bool canUpdate) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) return false;
  final member = await ApiClient.instance.setMemberCanUpdate(
    memberPublicId: id,
    canUpdate: canUpdate,
    idToken: token,
  );
  return member['canUpdate'] == canUpdate;
}

/// The crew's Team tab: team status, every member with Lead / Can update
/// reports / You, and a call button. Read-only for everyone except the
/// admin-set lead, who gets a switch per member to let them update reports.
class TeamScreen extends StatefulWidget {
  const TeamScreen({
    super.key,
    this.onNavigateToDashboard,
    this.onNavigateToTasks,
    this.onNavigateToProfile,
    this.onNotificationsTap,
    this.loader,
    this.saver,
    this.kept,
  });

  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToTasks;
  final VoidCallback? onNavigateToProfile;
  final VoidCallback? onNotificationsTap;
  final CrewTeamLoader? loader;
  final CrewMemberRightsSaver? saver;

  /// What the tab showed last time; the signed-in crew's own by default.
  final KeptRead<CrewTeam>? kept;

  static final _keptTeam = KeptRead<CrewTeam>();

  @override
  State<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends State<TeamScreen> {
  late final KeptRead<CrewTeam> _kept =
      widget.kept ??
      (widget.loader == null ? TeamScreen._keptTeam : KeptRead<CrewTeam>());
  late CrewTeam? _team = _kept.value;
  bool _loading = true;
  bool _refreshFailed = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final ticket = KeptRead.ticket;
    CrewTeam? team;
    try {
      team = await (widget.loader ?? _loadTeam)();
    } catch (_) {
      team = null;
    }
    if (!mounted || ticket != KeptRead.ticket) return;
    if (team != null) _kept.keep(team, ticket);
    setState(() {
      // A failed check leaves the team that is already on screen.
      _refreshFailed = team == null && _team != null;
      _team = team ?? _team;
      _loading = false;
    });
  }

  Future<void> _setRights(CrewMember member, bool canUpdate) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    var ok = false;
    try {
      ok = await (widget.saver ?? _saveRights)(member.publicId, canUpdate);
    } catch (_) {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      if (ok && _team != null) {
        _team = CrewTeam(
          status: _team!.status,
          members: [
            for (final m in _team!.members)
              m.publicId == member.publicId
                  ? m.copyWith(canUpdate: canUpdate)
                  : m,
          ],
        );
        _kept.keep(_team!, KeptRead.ticket);
      } else if (!ok) {
        _error = 'That change could not be saved. Try again.';
      }
    });
  }

  Future<void> _call(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^\d+]'), '');
    try {
      await launchUrl(Uri(scheme: 'tel', path: digits));
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final team = _team;
    final Widget content;
    if (team == null && _loading) {
      content = const Center(
        child: GhanaLoadingIndicator(label: 'Loading your team…'),
      );
    } else if (team == null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Unable to load your team',
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: AppSpacing.sm),
              PressScale(child: FilledButton(onPressed: _load, child: const Text('Try again'))),
            ],
          ),
        ),
      );
    } else {
      final lead = team.status.isLead;
      final intro = lead
          ? null
          : team.status.canUpdate
          ? "Your team lead has let you update this team's reports."
          : "Only your team lead and the members they choose can update this team's reports.";
      content = ListView(
        padding: MaintenanceScaffold.contentPadding(
          context,
        ).add(const EdgeInsets.symmetric(horizontal: AppSpacing.md)),
        children: [
          if (_refreshFailed)
            CompactNotice(
              text: 'Could not refresh. Showing your team as it was.',
              action: 'Try again',
              onAction: _loading ? null : _load,
            ),
          const MaintenanceTeamStatusCard(),
          KeyedSubtree(
            key: const ValueKey('crew-team-totals'),
            child: StatCellGrid(
              columns: 3,
              cells: [
                StatCell(
                  value: '${team.members.length}',
                  label: 'Members',
                  icon: AppIcons.team,
                  accent: theme.colorScheme.primary,
                ),
                StatCell(
                  value:
                      '${team.members.where((m) => m.isLead || m.canUpdate).length}',
                  label: 'Can update',
                  icon: AppIcons.edit,
                  accent: AppSemanticColors.of(context).statusAssigned,
                ),
                StatCell(
                  value: '${team.status.openJobs}',
                  label: 'Open jobs',
                  icon: AppIcons.task,
                  accent: AppSemanticColors.of(context).statusInProgress,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Row(
            children: [
              Text('Members', style: theme.textTheme.titleMedium),
              if (lead)
                const CompactInfo(
                  title: 'Members',
                  message:
                      "You can always update this team's reports. Switch "
                      'members on to let them update reports too.',
                ),
            ],
          ),
          if (intro != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              intro,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          for (final member in team.members)
            ListTile(
              key: ValueKey('crew-member-${member.publicId}'),
              contentPadding: EdgeInsets.zero,
              title: Text(member.fullName),
              subtitle: Wrap(
                spacing: AppSpacing.xs,
                children: [
                  if (member.isLead) const _Tag('Lead', strong: true),
                  if (!member.isLead && member.canUpdate)
                    const _Tag('Can update reports'),
                  if (member.isYou) const _Tag('You'),
                ],
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (member.phone != null && !member.isYou)
                    IconButton(
                      tooltip: 'Call ${member.fullName}',
                      icon: const Icon(AppIcons.phone),
                      onPressed: () => _call(member.phone!),
                    ),
                  if (lead && !member.isLead)
                    Semantics(
                      label: '${member.fullName} can update reports',
                      child: Switch(
                        value: member.canUpdate,
                        onChanged: _saving
                            ? null
                            : (value) => _setRights(member, value),
                      ),
                    ),
                ],
              ),
            ),
          if (_error != null)
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
        ],
      );
    }
    return MaintenanceScaffold(
      selectedTab: MaintenanceTab.team,
      onNotificationsTap: widget.onNotificationsTap,
      onTabSelected: (tab) {
        if (tab == MaintenanceTab.dashboard)
          widget.onNavigateToDashboard?.call();
        if (tab == MaintenanceTab.tasks) widget.onNavigateToTasks?.call();
        if (tab == MaintenanceTab.profile) widget.onNavigateToProfile?.call();
      },
      body: content,
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.strong = false});
  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.xs / 2),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 2,
      ),
      decoration: BoxDecoration(
        color: strong
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.surfaceContainer,
        borderRadius: AppRadius.allXl,
      ),
      child: Text(text, style: theme.textTheme.labelSmall),
    );
  }
}
