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
          await MunicipalReportDirectory.instance.refresh();
          await MaintenanceTeamDirectory.instance.refreshForMunicipal();
        case AppRole.maintenanceTeam:
          await MaintenanceTaskDirectory.instance.refresh();
        case AppRole.ministrySupervisor:
          await MinistryDataDirectory.instance.refresh();
        case AppRole.systemAdministrator:
          await AdminUserDirectory.instance.refresh();
          await MaintenanceTeamDirectory.instance.refreshForAdmin();
          await AdminSystemActivityDirectory.instance.refresh();
          await AdminSystemSettingsDirectory.instance.refresh();
      }
    } catch (_) {
      // Role directories own their loading and failure states.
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
    AdminUserDirectory.instance.invalidateAndClear();
    AdminSystemActivityDirectory.instance.invalidateAndClear();
    AdminSystemSettingsDirectory.instance.invalidateAndClear();

    NotificationDirectory.instance.clearSession();
    AppCacheService.instance.clearSession();
    AdminActivityRepository.invalidateSession();
  }
}
