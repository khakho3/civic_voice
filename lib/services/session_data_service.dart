import 'kept_read.dart';
import 'package:flutter/foundation.dart';

import '../features/admin/services/admin_overview_directory.dart';
import '../features/admin/services/admin_activity_repository.dart';
import '../features/admin/services/admin_maintenance_team_directory.dart';
import '../features/admin/services/admin_session.dart';
import '../features/admin/services/admin_system_activity_directory.dart';
import '../features/admin/services/admin_system_settings_directory.dart';
import '../features/admin/services/admin_user_directory.dart';
import '../features/citizen/services/dashboard_state_service.dart';
import '../features/citizen/services/profile_crud_service.dart';
import '../features/citizen/services/report_crud_service.dart';
import '../features/maintenance/services/maintenance_session.dart';
import '../features/maintenance/services/maintenance_task_directory.dart';
import '../features/ministry/services/ministry_data_directory.dart';
import '../features/ministry/services/ministry_session.dart';
import '../features/municipal/services/municipal_report_directory.dart';
import '../features/municipal/services/municipal_session.dart';
import '../models/app_role.dart';
import 'app_cache_service.dart';
import 'notification_directory.dart';

abstract final class SessionDataService {
  static Future<void> refreshForRole(AppRole role) async {
    // The idle policy has a safe default. A slow settings request must not
    // delay the first dashboard load or leave it without a pending state.
    AdminSystemSettingsDirectory.instance.refreshSessionTimeout().ignore();
    try {
      switch (role) {
        case AppRole.citizen:
          await ReportCrudService.instance.refresh();
        case AppRole.municipalOfficer:
          await loadIndependently([
            MunicipalReportDirectory.instance.refresh,
            MaintenanceTeamDirectory.instance.refreshForMunicipal,
          ]);
        case AppRole.maintenanceTeam:
          await MaintenanceTaskDirectory.instance.refresh();
        case AppRole.ministrySupervisor:
          await MinistryDataDirectory.instance.refresh();
        case AppRole.systemAdministrator:
          await loadIndependently([
            AdminUserDirectory.instance.refresh,
            MaintenanceTeamDirectory.instance.refreshForAdmin,
            AdminSystemActivityDirectory.instance.refresh,
            AdminSystemSettingsDirectory.instance.refresh,
          ]);
      }
    } catch (_) {
      // Role directories own their loading and failure states.
    }
  }

  /// Starts every role load in the same frame and waits for all of them.
  ///
  /// Each directory owns its loading and failure states, so one failed or slow
  /// request must not hold back the others. Run one after another, a screen
  /// opened right after sign-in read "unavailable" until the loads ahead of it
  /// finished, and a failed Users request stopped Teams, Activity and Settings
  /// from loading at all until a manual refresh.
  @visibleForTesting
  static Future<void> loadIndependently(
    List<Future<void> Function()> loads,
  ) async {
    await Future.wait([for (final load in loads) _settle(load)]);
  }

  static Future<void> _settle(Future<void> Function() load) async {
    try {
      await load();
    } catch (_) {
      // The directory has already published its own failure state.
    }
  }

  static void clear() {
    ReportCrudService.instance.clearSession();
    ProfileCrudService.instance.clearSession();
    DashboardStateService.instance.reset();

    MunicipalReportDirectory.instance.clearSession();
    MunicipalSession.instance.clearSession();

    MaintenanceTaskDirectory.instance.clearSession();
    MaintenanceSession.instance.clearSession();
    MaintenanceTeamDirectory.instance.invalidateAndClear();

    MinistryDataDirectory.instance.clearSession();
    MinistrySession.instance.clearSession();

    AdminOverviewDirectory.instance.clearSession();
    AdminSession.instance.clearDashboardIdentity();
    AdminSession.instance.accountName.value = '';
    AdminUserDirectory.instance.invalidateAndClear();
    AdminSystemActivityDirectory.instance.invalidateAndClear();
    AdminSystemSettingsDirectory.instance.invalidateAndClear();

    NotificationDirectory.instance.clearSession();
    AppCacheService.instance.clearSession();
    AdminActivityRepository.invalidateSession();
    KeptRead.forgetAll();
  }
}
