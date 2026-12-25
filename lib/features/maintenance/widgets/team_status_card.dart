import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/api_client.dart';
import '../../../services/kept_read.dart';
import '../../../services/live_reads.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/info_button.dart';

/// The team's status as the server works it out (API #16).
class CrewTeamStatus {
  const CrewTeamStatus({
    required this.name,
    required this.availability,
    required this.openJobs,
    required this.isLead,
    this.canUpdate = false,
    this.offDutyUntil,
  });

  /// Whether the viewer may update the team's reports: the admin-set lead
  /// always can, others once the lead allows them.
  final bool canUpdate;

  final String name;
  final String availability; // AVAILABLE, BUSY or OFF_DUTY
  final int openJobs;
  final bool isLead;
  final DateTime? offDutyUntil;

  static CrewTeamStatus? fromApi(Map<String, dynamic>? json) {
    final availability = json?['availability'];
    if (json == null ||
        json['name'] is! String ||
        !const {'AVAILABLE', 'BUSY', 'OFF_DUTY'}.contains(availability)) {
      return null;
    }
    return CrewTeamStatus(
      name: json['name'] as String,
      availability: availability as String,
      openJobs: json['openJobs'] is int ? json['openJobs'] as int : 0,
      isLead: json['isLead'] == true,
      canUpdate: json['canUpdate'] == true,
      offDutyUntil: DateTime.tryParse(json['offDutyUntil'] as String? ?? ''),
    );
  }

  bool get offDuty => availability == 'OFF_DUTY';

  String get label => switch (availability) {
    'OFF_DUTY' when offDutyUntil != null =>
      'Off duty until ${formatCivicDate(offDutyUntil!.toLocal())}',
    'OFF_DUTY' => 'Off duty',
    'BUSY' when openJobs > 0 =>
      'Busy · $openJobs open ${openJobs == 1 ? 'job' : 'jobs'}',
    'BUSY' => 'Busy',
    _ => 'Available',
  };
}

typedef CrewTeamStatusLoader = Future<CrewTeamStatus?> Function();
typedef CrewTeamStatusSaver =
    Future<CrewTeamStatus?> Function(bool offDuty, DateTime? until);

Future<String?> _token() async =>
    FirebaseAuth.instance.currentUser?.getIdToken();

Future<CrewTeamStatus?> loadCrewTeamStatus() async {
  final token = await _token();
  if (token == null) return null;
  return CrewTeamStatus.fromApi(
    await ApiClient.instance.getTeamStatus(idToken: token),
  );
}

Future<CrewTeamStatus?> _save(bool offDuty, DateTime? until) async {
  final token = await _token();
  if (token == null) return null;
  return CrewTeamStatus.fromApi(
    await ApiClient.instance.setTeamOffDuty(
      offDuty: offDuty,
      until: until,
      idToken: token,
    ),
  );
}

/// The crew's team status, starting from what was shown last time. A page
/// makes one early and waits for it briefly, so the card opens with the page.
class CrewStatusRead extends ChangeNotifier {
  CrewStatusRead([this._loader]) {
    _load();
  }

  static final _kept = KeptRead<CrewTeamStatus>();

  final CrewTeamStatusLoader? _loader;
  final int _ticket = KeptRead.ticket;
  late CrewTeamStatus? _status = _live ? _kept.value : null;
  bool _asking = true;
  bool _disposed = false;

  bool get _live =>
      _loader == null && MaintenanceTeamStatusCard.debugLoader == null;

  CrewTeamStatus? get status => _ticket == KeptRead.ticket ? _status : null;

  /// Nothing to show yet, but there may be soon.
  bool get waiting => _asking && status == null;

  Future<CrewTeamStatus?> _ask() =>
      (_loader ??
      MaintenanceTeamStatusCard.debugLoader ??
      loadCrewTeamStatus)();

  /// Reads it again for a change made elsewhere. What is on screen stays when
  /// that fails, or when [unless] says that a newer change was made here.
  Future<void> again({required bool Function() unless}) async {
    final status = await _ask();
    if (_disposed || _ticket != KeptRead.ticket || unless()) return;
    _asking = false;
    show(status);
  }

  Future<void> _load() async {
    CrewTeamStatus? status;
    var answered = true;
    try {
      status = await _ask();
    } catch (_) {
      // What is on screen was true a moment ago, so it stays.
      answered = false;
    }
    if (_disposed || _ticket != KeptRead.ticket) return;
    _asking = false;
    if (answered) show(status);
    if (!answered) notifyListeners();
  }

  void show(CrewTeamStatus? status) {
    if (_live && status != null) _kept.keep(status, _ticket);
    _status = status;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// Maintenance Home: the team's status for every crew member. Only the team
/// lead can set Off duty (optionally until a date, when it ends by itself)
/// or turn it back. Shows nothing if the status can't be loaded.
class MaintenanceTeamStatusCard extends StatefulWidget {
  const MaintenanceTeamStatusCard({
    super.key,
    this.read,
    this.loader,
    this.saver,
  });

  /// The page's own, when it waits for the status.
  final CrewStatusRead? read;
  final CrewTeamStatusLoader? loader;
  final CrewTeamStatusSaver? saver;

  @visibleForTesting
  static CrewTeamStatusLoader? debugLoader;

  @override
  State<MaintenanceTeamStatusCard> createState() =>
      _MaintenanceTeamStatusCardState();
}

class _MaintenanceTeamStatusCardState extends State<MaintenanceTeamStatusCard>
    with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'team', 'reports'},
    busy: () => _busy,
    read: () => _read.again(unless: () => _busy),
  );

  late final CrewStatusRead _read =
      widget.read ?? CrewStatusRead(widget.loader);
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _read.addListener(_changed);
  }

  @override
  void dispose() {
    _read.removeListener(_changed);
    if (widget.read == null) _read.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  Future<void> _set(bool offDuty, DateTime? until) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    CrewTeamStatus? saved;
    try {
      saved = await (widget.saver ?? _save)(offDuty, until);
    } catch (_) {
      saved = null;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (saved == null) {
        _error = 'The team status could not be saved. Try again.';
      }
    });
    if (saved != null) _read.show(saved);
  }

  Future<void> _askOffDuty() async {
    final now = DateTime.now();
    // The return day is optional: the lead can keep Off duty until they turn it back.
    final chosen = await showDialog<_OffDutyChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Set the team Off duty?'),
        content: const Text(
          "Officers can't assign your team new work while it's Off duty. "
          'You can pick a day it ends by itself, or keep it until you turn it back.',
        ),
        actions: [
          PressScale(child: TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          )),
          PressScale(child: TextButton(
            onPressed: () =>
                Navigator.pop(context, const _OffDutyChoice(pickDate: true)),
            child: const Text('Pick a return day'),
          )),
          PressScale(child: FilledButton(
            onPressed: () =>
                Navigator.pop(context, const _OffDutyChoice(pickDate: false)),
            child: const Text('Until I turn it back'),
          )),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    DateTime? until;
    if (chosen.pickDate) {
      final day = await showDatePicker(
        context: context,
        firstDate: now.add(const Duration(days: 1)),
        lastDate: now.add(const Duration(days: 89)),
        initialDate: now.add(const Duration(days: 1)),
      );
      if (day == null) return;
      until = DateTime(day.year, day.month, day.day, 8);
    }
    await _set(true, until);
  }

  @override
  Widget build(BuildContext context) {
    final status = _read.status;
    if (status == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final semantic = theme.extension<AppSemanticColors>()!;
    final stateColor = switch (status.availability) {
      'BUSY' => semantic.warningText,
      'OFF_DUTY' => colors.onSurfaceVariant,
      _ => semantic.successText,
    };
    return Container(
      key: const ValueKey('maintenance-team-status'),
      margin: const EdgeInsets.only(bottom: AppSpacing.lg),
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: AppComponentRadius.card,
        border: Border.all(
          color: semantic.glassBorder,
          width: AppDimensions.borderWidthThin,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            status.name,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: AppFontWeight.semiBold,
                            ),
                          ),
                        ),
                        if (!status.isLead)
                          const InfoButton(
                            title: 'Team status',
                            message:
                                'Busy and Available update on their own from '
                                'your open jobs. Your team lead can set Off '
                                'duty.',
                          ),
                      ],
                    ),
                    Text(
                      status.label,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: stateColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              if (status.isLead)
                status.offDuty
                    ? PressScale(child: FilledButton(
                        onPressed: _busy ? null : () => _set(false, null),
                        child: const Text('Back on duty'),
                      ))
                    : PressScale(child: OutlinedButton(
                        onPressed: _busy ? null : _askOffDuty,
                        child: const Text('Set Off duty'),
                      )),
            ],
          ),
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              _error!,
              style: theme.textTheme.bodySmall?.copyWith(color: colors.error),
            ),
          ],
        ],
      ),
    );
  }
}

class _OffDutyChoice {
  const _OffDutyChoice({required this.pickDate});
  final bool pickDate;
}

/// The plain message for crew who may not update the team's reports.
const notDelegatedMessage =
    "Only your team lead and the members they choose can update this team's reports. Ask your team lead if you need to.";

/// Shows [child] (the Update Progress action) only when the viewer may
/// update the team's reports, and a short note otherwise. While the answer
/// is unknown the child stays usable: the server checks as well.
class CrewUpdateGate extends StatefulWidget {
  const CrewUpdateGate({
    super.key,
    required this.child,
    this.loader,
    this.centered = false,
  });

  final Widget child;

  /// Centre the note on a full page instead of showing it inline.
  final bool centered;
  final CrewTeamStatusLoader? loader;

  @override
  State<CrewUpdateGate> createState() => _CrewUpdateGateState();
}

class _CrewUpdateGateState extends State<CrewUpdateGate> {
  bool? _canUpdate;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    CrewTeamStatus? status;
    try {
      status =
          await (widget.loader ??
              MaintenanceTeamStatusCard.debugLoader ??
              loadCrewTeamStatus)();
    } catch (_) {
      status = null;
    }
    if (mounted && status != null)
      setState(() => _canUpdate = status!.canUpdate);
  }

  @override
  Widget build(BuildContext context) {
    if (_canUpdate != false) return widget.child;
    final theme = Theme.of(context);
    final note = Container(
      key: const ValueKey('crew-not-delegated'),
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        borderRadius: AppComponentRadius.card,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            AppIcons.permissionDenied,
            size: AppIconSize.md,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(notDelegatedMessage, style: theme.textTheme.bodySmall),
          ),
        ],
      ),
    );
    if (!widget.centered) return note;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: note,
        ),
      ),
    );
  }
}
