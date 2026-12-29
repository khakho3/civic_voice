import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api_client.dart';

/// Maintenance mode as civic_voice_api reports it: on the public
/// GET /api/status, and in any 503 reply with code MAINTENANCE.
/// While it is on, only a Super Admin can use CivicVoice.
@immutable
class MaintenanceStatus {
  const MaintenanceStatus({
    required this.maintenanceMode,
    this.message,
    this.startedAt,
    this.endsAt,
    this.upcomingStartsAt,
    this.upcomingEndsAt,
    this.supportEmail,
    this.supportPhone,
  });

  static const off = MaintenanceStatus(maintenanceMode: false);

  final bool maintenanceMode;
  final String? message;
  final DateTime? startedAt;

  /// When a running planned window ends. Null for a manual switch.
  final DateTime? endsAt;

  /// A planned window that starts within 24 hours, while maintenance is
  /// still off. Both null when there is none.
  final DateTime? upcomingStartsAt;
  final DateTime? upcomingEndsAt;

  /// The support contact a Super Admin set, shown on the maintenance page.
  /// Only read while maintenance mode is on; either may be null.
  final String? supportEmail;
  final String? supportPhone;

  bool get hasUpcoming => upcomingStartsAt != null && upcomingEndsAt != null;
  bool get hasSupport => supportEmail != null || supportPhone != null;

  /// The next moment the state changes on its own: a window starting or
  /// ending.
  DateTime? get nextChange => maintenanceMode ? endsAt : upcomingStartsAt;

  /// Null when [json] doesn't carry a boolean `maintenanceMode`.
  static MaintenanceStatus? fromJson(Map<String, dynamic> json) {
    final on = json['maintenanceMode'];
    if (on is! bool) return null;
    DateTime? time(Object? value) =>
        value is String ? DateTime.tryParse(value)?.toLocal() : null;
    final upcoming = json['upcoming'];
    final upcomingStart = !on && upcoming is Map
        ? time(upcoming['startsAt'])
        : null;
    final upcomingEnd = !on && upcoming is Map
        ? time(upcoming['endsAt'])
        : null;
    final hasUpcoming = upcomingStart != null && upcomingEnd != null;
    final message = json['message'];
    final support = on ? json['support'] : null;
    String? text(Object? value) =>
        value is String && value.trim().isNotEmpty ? value.trim() : null;
    return MaintenanceStatus(
      maintenanceMode: on,
      message:
          (on || hasUpcoming) && message is String && message.trim().isNotEmpty
          ? message.trim()
          : null,
      startedAt: on ? time(json['startedAt']) : null,
      endsAt: on ? time(json['endsAt']) : null,
      upcomingStartsAt: hasUpcoming ? upcomingStart : null,
      upcomingEndsAt: hasUpcoming ? upcomingEnd : null,
      supportEmail: support is Map ? text(support['email']) : null,
      supportPhone: support is Map ? text(support['phone']) : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MaintenanceStatus &&
      other.maintenanceMode == maintenanceMode &&
      other.message == message &&
      other.startedAt == startedAt &&
      other.endsAt == endsAt &&
      other.upcomingStartsAt == upcomingStartsAt &&
      other.upcomingEndsAt == upcomingEndsAt &&
      other.supportEmail == supportEmail &&
      other.supportPhone == supportPhone;

  @override
  int get hashCode => Object.hash(
    maintenanceMode,
    message,
    startedAt,
    endsAt,
    upcomingStartsAt,
    upcomingEndsAt,
    supportEmail,
    supportPhone,
  );
}

/// Pause new reports, as GET /api/status and a 503 REPORTS_PAUSED report
/// it. People can still sign in and track reports; only new submissions
/// stop until a Super Admin resumes them.
@immutable
class ReportIntakeStatus {
  const ReportIntakeStatus({required this.reportsPaused, this.message});

  static const open = ReportIntakeStatus(reportsPaused: false);

  final bool reportsPaused;
  final String? message;

  /// Null when [json] doesn't carry a boolean `reportsPaused`.
  static ReportIntakeStatus? fromJson(Map<String, dynamic> json) {
    final paused = json['reportsPaused'];
    if (paused is! bool) return null;
    final message = json['reportsPausedMessage'];
    return ReportIntakeStatus(
      reportsPaused: paused,
      message: paused && message is String && message.trim().isNotEmpty
          ? message.trim()
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReportIntakeStatus &&
      other.reportsPaused == reportsPaused &&
      other.message == message;

  @override
  int get hashCode => Object.hash(reportsPaused, message);
}

/// A Super Admin's announcement for everyone, from GET /api/status. The id
/// is its post time, so a new or edited announcement shows again after the
/// person closed the old one.
@immutable
class Announcement {
  const Announcement({required this.id, required this.message});

  final String id;
  final String message;

  static Announcement? fromJson(Object? value) {
    if (value is! Map) return null;
    final id = value['id'];
    final message = value['message'];
    if (id is! String || DateTime.tryParse(id) == null) return null;
    if (message is! String || message.trim().isEmpty) return null;
    return Announcement(id: id, message: message.trim());
  }

  @override
  bool operator ==(Object other) =>
      other is Announcement && other.id == id && other.message == message;

  @override
  int get hashCode => Object.hash(id, message);
}

class MaintenanceStatusService {
  MaintenanceStatusService({
    Future<Map<String, dynamic>> Function()? readStatus,
    DateTime Function()? now,
  }) : _readStatus = readStatus ?? (() => ApiClient.instance.getStatus()),
       _now = now ?? DateTime.now {
    status.addListener(_scheduleNextChange);
  }

  static const _dismissedKey = 'maintenance_notice_dismissed';
  static const _announcementKey = 'announcement_dismissed';

  /// The current announcement, or null when there is none.
  final ValueNotifier<Announcement?> announcement = ValueNotifier(null);

  /// Id of the announcement the person closed on this device.
  final ValueNotifier<String?> dismissedAnnouncement = ValueNotifier(null);

  static MaintenanceStatusService instance = MaintenanceStatusService();

  final Future<Map<String, dynamic>> Function() _readStatus;
  final DateTime Function() _now;
  Timer? _timer;

  /// Start time of the planned window whose notice the person closed, so
  /// the notice stays closed for that window only.
  final ValueNotifier<DateTime?> dismissedNotice = ValueNotifier(null);

  /// The oldest app version the API still serves, from GET /api/status or
  /// a 426 APP_UPDATE_REQUIRED. Null means no minimum.
  final ValueNotifier<String?> minAppVersion = ValueNotifier(null);

  /// [MaintenanceStatus.off] until the API says otherwise.
  final ValueNotifier<MaintenanceStatus> status = ValueNotifier(
    MaintenanceStatus.off,
  );

  /// True while the API says new citizen sign-ups are paused, from GET
  /// /api/status or a 503 SIGNUPS_PAUSED.
  final ValueNotifier<bool> signupsPaused = ValueNotifier(false);

  /// The support contact a Super Admin set, read on every status check (not
  /// only during maintenance) so About can offer Contact support and Report
  /// a problem. Null when neither is set.
  final ValueNotifier<({String? email, String? phone})?> supportContact =
      ValueNotifier(null);

  /// Report photo limits a Super Admin set, from GET /api/status. The
  /// API's fixed limits until it answers; the API checks every upload.
  final ValueNotifier<EvidenceLimits> evidenceLimits = ValueNotifier(
    EvidenceLimits.defaults,
  );

  /// How many SMS codes one phone number can get in a day, from GET
  /// /api/status. Null until it answers.
  final ValueNotifier<int?> codesPerDay = ValueNotifier(null);

  /// [ReportIntakeStatus.open] until the API says reports are paused.
  final ValueNotifier<ReportIntakeStatus> intake = ValueNotifier(
    ReportIntakeStatus.open,
  );

  /// Bumped on every 503 MAINTENANCE, so the gate can show the page again
  /// after someone started signing in as an administrator.
  final ValueNotifier<int> blockedCount = ValueNotifier(0);

  /// Reads GET /api/status. A failed read keeps the last known state, so a
  /// flaky connection never locks people out (the API's own gate fails
  /// open the same way).
  Future<void> refresh() {
    _readAt = _now();
    return _reading ??= _read().whenComplete(() => _reading = null);
  }

  Future<void>? _reading;
  bool get reading => _reading != null;
  DateTime? _readAt;

  /// Reads the status unless that was done, or started, within [age].
  Future<void> refreshIfOlder(Duration age) {
    final readAt = _readAt;
    if (readAt != null && _now().difference(readAt) < age) {
      return _reading ?? Future<void>.value();
    }
    return refresh();
  }

  Future<void> _read() async {
    try {
      final body = await _readStatus();
      final next = MaintenanceStatus.fromJson(body);
      if (next != null) status.value = next;
      final nextIntake = ReportIntakeStatus.fromJson(body);
      if (nextIntake != null) intake.value = nextIntake;
      final signups = body['signupsPaused'];
      if (signups is bool) signupsPaused.value = signups;
      final support = body['support'];
      String? text(Object? value) =>
          value is String && value.trim().isNotEmpty ? value.trim() : null;
      final email = support is Map ? text(support['email']) : null;
      final phone = support is Map ? text(support['phone']) : null;
      final contact = email == null && phone == null
          ? null
          : (email: email, phone: phone);
      if (supportContact.value != contact) supportContact.value = contact;
      final limits = EvidenceLimits.fromJson(body['evidenceLimits']);
      if (limits != null) evidenceLimits.value = limits;
      final codes = body['smsCodes'];
      final perNumber = codes is Map ? codes['perNumberPerDay'] : null;
      if (perNumber is int && perNumber > 0) codesPerDay.value = perNumber;
      if (body.containsKey('announcement')) {
        announcement.value = Announcement.fromJson(body['announcement']);
      }
      if (body.containsKey('minAppVersion')) {
        final min = body['minAppVersion'];
        minAppVersion.value = min is String && min.trim().isNotEmpty
            ? min.trim()
            : null;
      }
    } catch (_) {}
  }

  /// Re-reads the status when a planned window starts or ends, so the
  /// lockout begins and lifts without a restart.
  void _scheduleNextChange() {
    _timer?.cancel();
    final next = status.value.nextChange;
    if (next == null) return;
    final delay = next.difference(_now()) + const Duration(seconds: 1);
    _timer = Timer(
      delay.isNegative ? const Duration(seconds: 1) : delay,
      () => unawaited(refresh()),
    );
  }

  Future<void> loadDismissedNotice() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final value = prefs.getString(_dismissedKey);
      dismissedNotice.value = value == null ? null : DateTime.tryParse(value);
      dismissedAnnouncement.value = prefs.getString(_announcementKey);
    } catch (_) {}
  }

  Future<void> dismissAnnouncement(String id) async {
    dismissedAnnouncement.value = id;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_announcementKey, id);
    } catch (_) {}
  }

  Future<void> dismissNotice(DateTime startsAt) async {
    dismissedNotice.value = startsAt;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_dismissedKey, startsAt.toUtc().toIso8601String());
    } catch (_) {}
  }

  @visibleForTesting
  void dispose() {
    _timer?.cancel();
    status.removeListener(_scheduleNextChange);
  }

  /// Called by [ApiClient] when any request comes back 503 MAINTENANCE.
  void reportBlocked(Map<String, dynamic> body) {
    final next = MaintenanceStatus.fromJson(body);
    status.value = next != null && next.maintenanceMode
        ? next
        : const MaintenanceStatus(maintenanceMode: true);
    blockedCount.value += 1;
  }

  /// Called by [ApiClient] when any request comes back 426
  /// APP_UPDATE_REQUIRED.
  void reportUpdateRequired(Map<String, dynamic> body) {
    final min = body['minAppVersion'];
    if (min is String && min.trim().isNotEmpty) {
      minAppVersion.value = min.trim();
    }
  }

  /// Called by [ApiClient] when a submission comes back 503 REPORTS_PAUSED.
  void reportPaused(Map<String, dynamic> body) {
    final next = ReportIntakeStatus.fromJson(body);
    intake.value = next != null && next.reportsPaused
        ? next
        : const ReportIntakeStatus(reportsPaused: true);
  }
}

/// Photos per report and size per photo, as GET /api/status shares them.
@immutable
class EvidenceLimits {
  const EvidenceLimits({
    required this.minReportPhotos,
    required this.maxReportPhotos,
    required this.maxPhotoSizeMb,
  });

  static const defaults = EvidenceLimits(
    minReportPhotos: 2,
    maxReportPhotos: 5,
    maxPhotoSizeMb: 10,
  );

  final int minReportPhotos;
  final int maxReportPhotos;
  final int maxPhotoSizeMb;

  int get maxPhotoBytes => maxPhotoSizeMb * 1024 * 1024;

  /// Null unless every value is a whole number within the API's ceilings.
  static EvidenceLimits? fromJson(Object? json) {
    if (json is! Map) return null;
    final min = json['minReportPhotos'];
    final max = json['maxReportPhotos'];
    final size = json['maxPhotoSizeMb'];
    if (min is! int || max is! int || size is! int) return null;
    if (min < 1 || max < min || max > 5 || size < 1 || size > 10) return null;
    return EvidenceLimits(
      minReportPhotos: min,
      maxReportPhotos: max,
      maxPhotoSizeMb: size,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is EvidenceLimits &&
      other.minReportPhotos == minReportPhotos &&
      other.maxReportPhotos == maxReportPhotos &&
      other.maxPhotoSizeMb == maxPhotoSizeMb;

  @override
  int get hashCode =>
      Object.hash(minReportPhotos, maxReportPhotos, maxPhotoSizeMb);
}
