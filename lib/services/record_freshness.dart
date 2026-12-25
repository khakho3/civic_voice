import '../features/citizen/services/profile_crud_service.dart';
import '../features/citizen/services/report_crud_service.dart';
import '../features/maintenance/services/maintenance_task_directory.dart';
import '../features/municipal/services/municipal_report_directory.dart';
import '../models/app_role.dart';

/// Reads the signed-in person's reports or tasks again, quietly, so what
/// someone else did shows without pulling to refresh: when a page opens, when
/// the app comes back, and when a notification arrives.
class RecordFreshness {
  RecordFreshness({
    required this.role,
    Future<void> Function(AppRole role)? read,
    Future<void> Function()? readRating,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    final rating =
        readRating ?? () => ProfileCrudService.instance.refreshStanding();
    _read = read ?? (role) => readFor(role, readRating: rating);
  }

  /// Null while nobody is signed in.
  final AppRole? Function() role;
  late final Future<void> Function(AppRole role) _read;
  final DateTime Function() _now;

  /// Moving between pages reads at most this often.
  static const minimumGap = Duration(seconds: 10);

  DateTime? _lastRead;
  AppRole? _lastRole;

  /// [force] reads even if the last read was a moment ago: something is known
  /// to have changed.
  Future<void> check({bool force = false}) async {
    final current = role();
    if (current == null) return;
    final now = _now(), last = _lastRead;
    if (!force &&
        current == _lastRole &&
        last != null &&
        now.difference(last) < minimumGap) {
      return;
    }
    _lastRead = now;
    _lastRole = current;
    try {
      await _read(current);
    } catch (_) {
      // What is on screen stays. The next page or a pull reads again.
      _lastRead = null;
    }
  }

  static Future<void> readFor(
    AppRole role, {
    Future<void> Function()? readRating,
  }) => switch (role) {
    // The rating moves with the reports. Home and Profile both show it.
    AppRole.citizen => Future.wait([
      ReportCrudService.instance.refresh(quiet: true),
      (readRating ?? ProfileCrudService.instance.refreshStanding)(),
    ]),
    AppRole.municipalOfficer => MunicipalReportDirectory.instance.refresh(
      quiet: true,
    ),
    AppRole.maintenanceTeam => MaintenanceTaskDirectory.instance.refresh(
      quiet: true,
    ),
    // Their pages read their own totals when they open.
    _ => Future<void>.value(),
  };
}
