import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../services/api_client.dart';
import '../../../services/maintenance_status_service.dart';
import '../models/admin_system_settings_data.dart';

/// Provenance of the System Settings snapshot currently held by this
/// directory. A [loaded] snapshot may be empty only if a future contract adds
/// optional fields; [unavailable] is never a confirmed server result.
enum AdminSystemSettingsDirectoryState { unavailable, loading, loaded, failed }

/// Real, process-wide source of truth for ADM-007 System Settings — a
/// `ValueNotifier` singleton, the same pattern as every other `*Directory`
/// in this app. Backed by a real civic_voice_api endpoint
/// (GET/PATCH /api/admin/settings) — [refresh]/[save] are the only ways
/// [settings] changes now, replacing the earlier local-only mock that
/// reset on every app restart and never left the device.
class AdminSystemSettingsDirectory {
  AdminSystemSettingsDirectory._({
    bool Function()? firebaseAvailable,
    Future<String?> Function()? tokenProvider,
    Future<Map<String, dynamic>> Function(String token)? settingsFetcher,
    Future<Map<String, dynamic>> Function(String token)? sessionSettingsFetcher,
    Future<Map<String, dynamic>> Function(
      String token,
      Map<String, dynamic> fields,
    )? settingsUpdater,
  })  : _firebaseAvailable = firebaseAvailable ?? (() => Firebase.apps.isNotEmpty),
        _tokenProvider = tokenProvider ?? _firebaseIdToken,
        _settingsFetcher = settingsFetcher ??
            ((token) => ApiClient.instance.getAdminSettings(idToken: token)),
        _sessionSettingsFetcher = sessionSettingsFetcher ??
            ((token) => ApiClient.instance.getSessionSettings(idToken: token)),
        _settingsUpdater = settingsUpdater ??
            ((token, fields) => ApiClient.instance.updateAdminSettings(
                  idToken: token,
                  fields: fields,
                ));

  static final AdminSystemSettingsDirectory instance =
      AdminSystemSettingsDirectory._();

  static Future<String?> _firebaseIdToken() async {
    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser == null) return null;
    return currentUser.getIdToken();
  }

  /// Isolated request hooks for directory tests. Production always uses the
  /// Firebase and API-client callbacks above; fixtures cannot become a
  /// production fallback through this constructor.
  @visibleForTesting
  factory AdminSystemSettingsDirectory.forTesting({
    required bool Function() firebaseAvailable,
    required Future<String?> Function() tokenProvider,
    required Future<Map<String, dynamic>> Function(String token) settingsFetcher,
    required Future<Map<String, dynamic>> Function(String token)
        sessionSettingsFetcher,
    required Future<Map<String, dynamic>> Function(
      String token,
      Map<String, dynamic> fields,
    ) settingsUpdater,
  }) =>
      AdminSystemSettingsDirectory._(
        firebaseAvailable: firebaseAvailable,
        tokenProvider: tokenProvider,
        settingsFetcher: settingsFetcher,
        sessionSettingsFetcher: sessionSettingsFetcher,
        settingsUpdater: settingsUpdater,
      );

  final bool Function() _firebaseAvailable;
  final Future<String?> Function() _tokenProvider;
  final Future<Map<String, dynamic>> Function(String token) _settingsFetcher;
  final Future<Map<String, dynamic>> Function(String token)
      _sessionSettingsFetcher;
  final Future<Map<String, dynamic>> Function(
    String token,
    Map<String, dynamic> fields,
  ) _settingsUpdater;

  // A PATCH response is authoritative for the settings revision it confirms.
  // Full reads own the directory's loading/state/error lifecycle. A
  // session-timeout read is deliberately independent: it may update only its
  // one field and can never cancel a full read or leave that read's loading
  // state unresolved.
  int _operationSequence = 0;
  int _latestFullRefreshOperation = 0;
  int _latestSessionTimeoutOperation = 0;
  int _latestSaveOperation = 0;
  int _settingsRevision = 0;
  int _fullSnapshotGeneration = 0;

  /// A conservative local fallback for non-UI consumers such as the idle
  /// timer. [hasLiveSnapshot] remains false until the backend confirms every
  /// supported setting, so this value must never be presented as platform
  /// configuration.
  final ValueNotifier<SystemSettingsData> settings = ValueNotifier(
    const SystemSettingsData(
      maintenanceMode: false,
      sessionTimeout: '30 minutes',
      auditLogging: false,
      publicStatusPage: false,
      allowNewAccountCreation: false,
    ),
  );
  final ValueNotifier<AdminSystemSettingsDirectoryState> state = ValueNotifier(
    AdminSystemSettingsDirectoryState.unavailable,
  );

  /// SMS codes sent since midnight. A count, not a setting, so it stays out of
  /// [settings] and never makes the form look changed.
  final ValueNotifier<int?> smsCodesToday = ValueNotifier(null);

  void _readCodesToday(Map<String, dynamic> response) {
    final count = response['smsCodesToday'];
    smsCodesToday.value = count is int && count >= 0 ? count : null;
  }

  final ValueNotifier<bool> loading = ValueNotifier(false);
  final ValueNotifier<String?> error = ValueNotifier(null);
  bool hasLiveSnapshot = false;

  bool get canRefresh =>
      _firebaseAvailable() && FirebaseAuth.instance.currentUser != null;

  bool _canApplyFullRefresh(int operation, int revision) =>
      operation == _latestFullRefreshOperation &&
      revision == _settingsRevision;

  bool _canApplySessionTimeout(
    int operation,
    int revision,
    int fullSnapshotGeneration,
  ) =>
      operation == _latestSessionTimeoutOperation &&
      revision == _settingsRevision &&
      fullSnapshotGeneration == _fullSnapshotGeneration;

  /// Invalidate reads and saves before resetting session-owned configuration.
  void invalidateAndClear() {
    final operation = ++_operationSequence;
    _latestFullRefreshOperation = operation;
    _latestSessionTimeoutOperation = operation;
    _latestSaveOperation = operation;
    ++_settingsRevision;
    ++_fullSnapshotGeneration;
    hasLiveSnapshot = false;
    loading.value = false;
    error.value = null;
    smsCodesToday.value = null;
    settings.value = const SystemSettingsData(
      maintenanceMode: false,
      sessionTimeout: '30 minutes',
      auditLogging: false,
      publicStatusPage: false,
      allowNewAccountCreation: false,
    );
    state.value = AdminSystemSettingsDirectoryState.unavailable;
  }

  Future<void> refresh() async {
    final operation = ++_operationSequence;
    final revision = _settingsRevision;
    _latestFullRefreshOperation = operation;

    if (!_firebaseAvailable()) {
      if (_canApplyFullRefresh(operation, revision)) {
        loading.value = false;
        state.value = hasLiveSnapshot
            ? AdminSystemSettingsDirectoryState.failed
            : AdminSystemSettingsDirectoryState.unavailable;
      }
      throw StateError('System Settings is unavailable without Firebase');
    }
    final String? token;
    try {
      token = await _tokenProvider();
    } catch (exception) {
      if (_canApplyFullRefresh(operation, revision)) {
        loading.value = false;
        error.value = exception.toString();
        state.value = hasLiveSnapshot
            ? AdminSystemSettingsDirectoryState.failed
            : AdminSystemSettingsDirectoryState.unavailable;
      }
      rethrow;
    }
    if (token == null) {
      const message = 'A signed-in Admin is required';
      if (_canApplyFullRefresh(operation, revision)) {
        loading.value = false;
        error.value = message;
        state.value = hasLiveSnapshot
            ? AdminSystemSettingsDirectoryState.failed
            : AdminSystemSettingsDirectoryState.unavailable;
      }
      throw StateError(message);
    }
    // The token can arrive after a newer save or full refresh. Do not let a
    // superseded request enter loading or clear a newer error/success state.
    if (!_canApplyFullRefresh(operation, revision)) return;
    loading.value = true;
    state.value = AdminSystemSettingsDirectoryState.loading;
    error.value = null;
    try {
      final response = await _settingsFetcher(token);
      final parsed = SystemSettingsData.fromApi(response);
      if (_canApplyFullRefresh(operation, revision)) {
        settings.value = parsed;
        _readCodesToday(response);
        hasLiveSnapshot = true;
        _fullSnapshotGeneration += 1;
        state.value = AdminSystemSettingsDirectoryState.loaded;
      }
    } catch (exception) {
      if (_canApplyFullRefresh(operation, revision)) {
        error.value = exception.toString();
        state.value = hasLiveSnapshot
            ? AdminSystemSettingsDirectoryState.failed
            : AdminSystemSettingsDirectoryState.unavailable;
      }
      rethrow;
    } finally {
      // Loading belongs only to the latest full refresh. A stale older read
      // must not keep the screen busy after a newer result has settled.
      if (_canApplyFullRefresh(operation, revision)) {
        loading.value = false;
      }
    }
  }

  /// Reads the settings again for a change made elsewhere, without a loader or
  /// an error. A save or a normal refresh started meanwhile wins.
  Future<void> check() async {
    if (!hasLiveSnapshot || loading.value || !_firebaseAvailable()) return;
    final refresh = _latestFullRefreshOperation, save = _latestSaveOperation;
    final revision = _settingsRevision, snapshot = _fullSnapshotGeneration;
    final token = await _tokenProvider();
    if (token == null) return;
    final response = await _settingsFetcher(token);
    final fresh = SystemSettingsData.fromApi(response);
    if (!hasLiveSnapshot ||
        refresh != _latestFullRefreshOperation ||
        save != _latestSaveOperation ||
        revision != _settingsRevision ||
        snapshot != _fullSnapshotGeneration) {
      return;
    }
    settings.value = fresh;
    _readCodesToday(response);
    _fullSnapshotGeneration += 1;
    state.value = AdminSystemSettingsDirectoryState.loaded;
  }

  /// Fetches the one setting every authenticated role needs without
  /// exposing the Super Admin-only settings endpoint or its other values.
  Future<void> refreshSessionTimeout() async {
    final operation = ++_operationSequence;
    final revision = _settingsRevision;
    final fullSnapshotGeneration = _fullSnapshotGeneration;
    _latestSessionTimeoutOperation = operation;
    if (!_firebaseAvailable()) return;
    final token = await _tokenProvider();
    if (token == null) throw StateError('A signed-in user is required');
    if (!_canApplySessionTimeout(
      operation,
      revision,
      fullSnapshotGeneration,
    )) {
      return;
    }
    final response = await _sessionSettingsFetcher(token);
    final timeout = response['sessionTimeout'];
    if (timeout is! String || !kSessionTimeoutOptions.contains(timeout)) {
      throw const FormatException('Session settings response is incomplete');
    }
    if (_canApplySessionTimeout(
      operation,
      revision,
      fullSnapshotGeneration,
    )) {
      settings.value = settings.value.copyWith(sessionTimeout: timeout);
    }
  }

  /// Saves [draft] for real — the three server-backed fields, plus the
  /// maintenance fields when the API supports them.
  /// Throws [ApiException] on failure (e.g. a non-Super-Admin session);
  /// callers show that message rather than a generic one.
  Future<void> save(SystemSettingsData draft) async {
    final operation = ++_operationSequence;
    _latestSaveOperation = operation;
    final token = await _tokenProvider();
    if (token == null) throw StateError('A signed-in Admin is required');
    if (operation != _latestSaveOperation) return;
    final previous = settings.value;
    final response = await _settingsUpdater(token, {
      'sessionTimeout': draft.sessionTimeout,
      'auditLogging': draft.auditLogging,
      'allowNewAccountCreation': draft.allowNewAccountCreation,
      if (draft.maintenanceSupported) ...{
        'maintenanceMode': draft.maintenanceMode,
        'maintenanceMessage': draft.maintenanceMessage.trim().isEmpty
            ? null
            : draft.maintenanceMessage.trim(),
      },
      if (draft.reportsPausedSupported) ...{
        'reportsPaused': draft.reportsPaused,
        'reportsPausedMessage': draft.reportsPausedMessage.trim().isEmpty
            ? null
            : draft.reportsPausedMessage.trim(),
      },
      if (draft.announcementSupported) ...{
        'announcementMessage': draft.announcementMessage.trim().isEmpty
            ? null
            : draft.announcementMessage.trim(),
        // Only a new or changed announcement can go to phones.
        if (draft.sendAnnouncementPush &&
            draft.announcementMessage.trim().isNotEmpty &&
            draft.announcementChangedFrom(previous))
          'sendAnnouncementPush': true,
      },
      if (draft.signupsPausedSupported) 'signupsPaused': draft.signupsPaused,
      if (draft.gideonSupported) 'gideonEnabled': draft.gideonEnabled,
      if (draft.smsSupported) ...{
        'smsCodesEnabled': draft.smsCodesEnabled,
        'smsDailyLimit': draft.smsDailyLimit,
      },
      if (draft.evidenceLimitsSupported) ...{
        'maxReportPhotos': draft.maxReportPhotos,
        'maxPhotoSizeMb': draft.maxPhotoSizeMb,
      },
      if (draft.minAppVersionSupported)
        'minAppVersion': draft.minAppVersion.trim().isEmpty
            ? null
            : draft.minAppVersion.trim(),
      // A blank support field clears it.
      if (draft.supportContactSupported) ...{
        'supportEmail': draft.supportEmail.trim().isEmpty
            ? null
            : draft.supportEmail.trim(),
        'supportPhone': draft.supportPhone.trim().isEmpty
            ? null
            : draft.supportPhone.trim(),
      },
      // Only an explicit null cancels a window, so it is sent only when it
      // changed.
      if (draft.maintenanceWindowSupported &&
          !draft.sameMaintenanceWindow(previous))
        'maintenanceWindow':
            draft.maintenanceWindowStart == null ||
                draft.maintenanceWindowEnd == null
            ? null
            : {
                'startsAt': draft.maintenanceWindowStart!
                    .toUtc()
                    .toIso8601String(),
                'endsAt': draft.maintenanceWindowEnd!.toUtc().toIso8601String(),
              },
    });
    final parsed = SystemSettingsData.fromApi(response);
    if (operation != _latestSaveOperation) return;
    if (parsed.maintenanceMode != previous.maintenanceMode ||
        parsed.maintenanceMessage != previous.maintenanceMessage ||
        !parsed.sameMaintenanceWindow(previous) ||
        parsed.reportsPaused != previous.reportsPaused ||
        parsed.reportsPausedMessage != previous.reportsPausedMessage ||
        parsed.minAppVersion != previous.minAppVersion ||
        parsed.announcementMessage != previous.announcementMessage ||
        parsed.signupsPaused != previous.signupsPaused ||
        parsed.maxReportPhotos != previous.maxReportPhotos ||
        parsed.maxPhotoSizeMb != previous.maxPhotoSizeMb ||
        parsed.supportEmail != previous.supportEmail ||
        parsed.supportPhone != previous.supportPhone) {
      unawaited(MaintenanceStatusService.instance.refresh());
    }

    settings.value = parsed;
    _readCodesToday(response);
    hasLiveSnapshot = true;
    _settingsRevision += 1;
    // A successful save becomes the authoritative settings revision, so any
    // pending full read is stale and must no longer hold the loading spinner.
    loading.value = false;
    error.value = null;
    state.value = AdminSystemSettingsDirectoryState.loaded;
  }
}
