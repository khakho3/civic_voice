import 'package:flutter/foundation.dart';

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
  });

  static const off = MaintenanceStatus(maintenanceMode: false);

  final bool maintenanceMode;
  final String? message;
  final DateTime? startedAt;

  /// Null when [json] doesn't carry a boolean `maintenanceMode`.
  static MaintenanceStatus? fromJson(Map<String, dynamic> json) {
    final on = json['maintenanceMode'];
    if (on is! bool) return null;
    final message = json['message'];
    final startedAt = json['startedAt'];
    return MaintenanceStatus(
      maintenanceMode: on,
      message: on && message is String && message.trim().isNotEmpty
          ? message.trim()
          : null,
      startedAt: on && startedAt is String
          ? DateTime.tryParse(startedAt)?.toLocal()
          : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MaintenanceStatus &&
      other.maintenanceMode == maintenanceMode &&
      other.message == message &&
      other.startedAt == startedAt;

  @override
  int get hashCode => Object.hash(maintenanceMode, message, startedAt);
}

class MaintenanceStatusService {
  MaintenanceStatusService({
    Future<Map<String, dynamic>> Function()? readStatus,
  }) : _readStatus = readStatus ?? (() => ApiClient.instance.getStatus());

  static MaintenanceStatusService instance = MaintenanceStatusService();

  final Future<Map<String, dynamic>> Function() _readStatus;

  /// [MaintenanceStatus.off] until the API says otherwise.
  final ValueNotifier<MaintenanceStatus> status = ValueNotifier(
    MaintenanceStatus.off,
  );

  /// Bumped on every 503 MAINTENANCE, so the gate can show the page again
  /// after someone started signing in as an administrator.
  final ValueNotifier<int> blockedCount = ValueNotifier(0);

  /// Reads GET /api/status. A failed read keeps the last known state, so a
  /// flaky connection never locks people out (the API's own gate fails
  /// open the same way).
  Future<void> refresh() async {
    try {
      final next = MaintenanceStatus.fromJson(await _readStatus());
      if (next != null) status.value = next;
    } catch (_) {}
  }

  /// Called by [ApiClient] when any request comes back 503 MAINTENANCE.
  void reportBlocked(Map<String, dynamic> body) {
    final next = MaintenanceStatus.fromJson(body);
    status.value = next != null && next.maintenanceMode
        ? next
        : const MaintenanceStatus(maintenanceMode: true);
    blockedCount.value += 1;
  }
}
