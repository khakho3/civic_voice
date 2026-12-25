import 'dart:async';
import 'dart:math' as math;

import '../features/admin/services/admin_maintenance_team_directory.dart';
import '../features/admin/services/admin_overview_directory.dart';
import '../features/admin/services/admin_system_settings_directory.dart';
import '../features/admin/services/admin_user_directory.dart';
import '../features/citizen/services/report_crud_service.dart';
import '../features/maintenance/services/maintenance_task_directory.dart';
import '../features/ministry/services/ministry_data_directory.dart';
import '../features/municipal/services/municipal_report_directory.dart';
import '../models/app_role.dart';
import 'live_reads.dart';
import 'live_updates.dart';
import 'maintenance_status_service.dart';
import 'mock_auth_service.dart';
import 'notification_inbox_directory.dart';
import 'record_freshness.dart';
import 'screen_hold.dart';
import 'service_reach.dart';

/// Keeps the records that several screens share, and the maintenance status
/// and announcement, up to date while the app is open.
///
/// Screens that read a record of their own use `LiveScreen`.
class LiveRecords {
  LiveRecords({
    LiveUpdates? updates,
    MaintenanceStatusService? status,
    this.role = _signedInRole,
    this.superAdmin = _signedInAsSuperAdmin,
    List<LiveRead> Function(AppRole role)? readsFor,
    ScreenHold? hold,
    double Function()? random,
  }) : _updates = updates ?? LiveUpdates.instance,
       _givenStatus = status,
       _readsFor = readsFor ?? forRole,
       _hold = hold ?? ScreenHold.instance,
       _random = random ?? math.Random().nextDouble;

  static AppRole? _signedInRole() => MockAuthService().getCurrentRole();
  static bool _signedInAsSuperAdmin() => MockAuthService().isSuperAdmin;

  final LiveUpdates _updates;
  final MaintenanceStatusService? _givenStatus;
  final AppRole? Function() role;
  final bool Function() superAdmin;
  final List<LiveRead> Function(AppRole role) _readsFor;
  final ScreenHold _hold;
  final double Function() _random;

  MaintenanceStatusService get _status =>
      _givenStatus ?? MaintenanceStatusService.instance;

  List<LiveRead> _reads = const [];
  Object? _session;
  Timer? _poll;
  bool _visible = true, _wasDown = false;
  void Function()? _unsubscribe;

  void start() {
    _unsubscribe = _updates.subscribe(_changed);
    _status.status.addListener(_statusChanged);
    ServiceReach.instance.problem.addListener(_reachChanged);
    _planPoll();
  }

  void dispose() {
    follow(null);
    _unsubscribe?.call();
    _status.status.removeListener(_statusChanged);
    ServiceReach.instance.problem.removeListener(_reachChanged);
    _poll?.cancel();
  }

  /// [session] is different for every sign-in, and null while nobody is
  /// signed in, or a new password has to be set first.
  void follow(Object? session) {
    if (session != _session) {
      for (final read in _reads) {
        read.end();
      }
      final current = session == null ? null : role();
      _reads = current == null ? const [] : _readsFor(current);
      _session = session;
    }
    _updates.follow(session);
  }

  void setVisible(bool visible) {
    _visible = visible;
    _updates.setVisible(visible);
  }

  void _changed(LiveChanges changes) {
    // Without a connection the timer below reads the status.
    if (changes == null ? _updates.live : changes['status'] == true) {
      unawaited(_readStatus());
    }
    // Everything else is refused while CivicVoice is down.
    if (_status.status.value.maintenanceMode && !superAdmin()) return;
    for (final read in _reads) {
      read.hear(changes);
    }
  }

  /// The announcement banner pushes the page down, so it waits a moment for
  /// a finger. Maintenance can't wait for longer than that.
  Future<void> _readStatus() async {
    await _hold.still(atMost: const Duration(seconds: 5));
    // One on its way may have been answered before the change.
    if (_status.reading) await _status.refresh();
    await _status.refresh();
    if (_session == null) return;
    try {
      await AdminSystemSettingsDirectory.instance.refreshSessionTimeout();
    } catch (_) {
      // The timeout that was read before stays.
    }
  }

  void _statusChanged() {
    final down = _status.status.value.maintenanceMode;
    // It is over: don't wait for the next try to go live again.
    if (_wasDown && !down) _updates.wake();
    _wasDown = down;
  }

  void _reachChanged() {
    if (ServiceReach.instance.problem.value == null && !_updates.live) {
      _updates.wake();
    }
  }

  /// The status is the same for everyone, so a change to it arrives live.
  /// Signed out, on the maintenance page, or without a connection, it is
  /// checked about once a minute.
  void _planPoll() {
    _poll = Timer(
      Duration(milliseconds: 65000 + (_random() * 15000).round()),
      () {
        if (_visible && !_updates.live) {
          unawaited(_status.refreshIfOlder(const Duration(minutes: 1)));
        }
        _planPoll();
      },
    );
  }

  /// What a role's screens share, and what each part is about.
  static List<LiveRead> forRole(AppRole role) => [
    LiveRead(
      topics: const {'notifications'},
      busy: () =>
          NotificationInboxDirectory.instance.writing ||
          NotificationInboxDirectory.instance.status == InboxStatus.loading,
      read: NotificationInboxDirectory.instance.check,
    ),
    ...switch (role) {
      AppRole.citizen => [
        LiveRead(
          topics: const {'reports'},
          busy: () =>
              ReportCrudService.instance.load.value == ReportsLoad.loading,
          read: () => RecordFreshness.readFor(role),
        ),
      ],
      AppRole.municipalOfficer => [
        LiveRead(
          topics: const {'reports'},
          busy: () => MunicipalReportDirectory.instance.loading.value,
          read: () => RecordFreshness.readFor(role),
        ),
        LiveRead(
          topics: const {'team', 'reports'},
          read: () async {
            final teams = MaintenanceTeamDirectory.instance;
            if (teams.hasMunicipalSnapshot) await teams.refreshForMunicipal();
          },
        ),
      ],
      AppRole.maintenanceTeam => [
        LiveRead(
          topics: const {'reports', 'team'},
          busy: () => MaintenanceTaskDirectory.instance.loading.value,
          read: () => RecordFreshness.readFor(role),
        ),
      ],
      AppRole.ministrySupervisor => [
        LiveRead(
          topics: const {'reports', 'contacts'},
          busy: () => MinistryDataDirectory.instance.loading.value,
          read: () => MinistryDataDirectory.instance.refresh(quiet: true),
        ),
      ],
      AppRole.systemAdministrator => [
        LiveRead(
          topics: const {'users'},
          busy: () => AdminUserDirectory.instance.loading.value,
          read: () => AdminUserDirectory.instance.refresh(quiet: true),
        ),
        LiveRead(
          topics: const {'teams', 'users'},
          busy: () =>
              MaintenanceTeamDirectory.instance.state.value ==
              MaintenanceTeamDirectoryState.loading,
          read: () =>
              MaintenanceTeamDirectory.instance.refreshForAdmin(quiet: true),
        ),
        LiveRead(
          topics: const {'activity', 'alerts', 'routing', 'users'},
          busy: () => AdminOverviewDirectory.instance.loading,
          read: AdminOverviewDirectory.instance.check,
        ),
        LiveRead(
          topics: const {'settings'},
          busy: () => AdminSystemSettingsDirectory.instance.loading.value,
          read: AdminSystemSettingsDirectory.instance.check,
        ),
      ],
    },
  ];
}
