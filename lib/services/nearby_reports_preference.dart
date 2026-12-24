import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'api_client.dart';
import 'app_cache_service.dart';

/// Keeps the Nearby Reports switch the same on the account, web and app.
///
/// The phone keeps the last known answer, so Home opens right without a
/// connection. A choice made offline applies here at once and is saved on the
/// account at the next [sync]. Location permission is separate and always
/// stays on the device.
class NearbyReportsPreference {
  NearbyReportsPreference._()
    : this.withDependencies(
        credential: () async => Firebase.apps.isEmpty
            ? null
            : FirebaseAuth.instance.currentUser?.getIdToken(),
        read: (token) => ApiClient.instance.nearbyReportsChoice(idToken: token),
        save: (token, value) =>
            ApiClient.instance.saveNearbyReportsChoice(value, idToken: token),
      );

  @visibleForTesting
  NearbyReportsPreference.withDependencies({
    required this._credential,
    required this._read,
    required this._save,
  });

  static final instance = NearbyReportsPreference._();

  final Future<String?> Function() _credential;
  final Future<bool?> Function(String token) _read;
  final Future<bool?> Function(String token, bool value) _save;
  Future<void>? _running;

  AppCacheService get _cache => AppCacheService.instance;

  Future<void> setEnabled(bool value) async {
    await _cache.setNearbySecondingEnabled(value);
    await sync();
  }

  /// Saves a choice the account doesn't have yet, otherwise reads the
  /// account's. Never throws: this phone's choice still applies.
  Future<void> sync() =>
      _running ??= _sync().whenComplete(() => _running = null);

  Future<void> _sync() async {
    try {
      while (true) {
        final account = _cache.activeAccountId;
        final session = _cache.sessionGeneration;
        if (account == null) return;
        final token = await _credential();
        if (token == null || session != _cache.sessionGeneration) return;
        final unsaved = _cache.unsavedNearbyReportsChoice;
        final saved = unsaved == null
            ? await _read(token)
            : await _save(token, unsaved);
        if (session != _cache.sessionGeneration) return;
        // Switched again meanwhile: save that one too.
        if (_cache.unsavedNearbyReportsChoice != unsaved) continue;
        await _cache.storeAccountNearbyReportsChoice(saved);
        return;
      }
    } catch (_) {
      // Offline or an older server. Tried again when Home next opens.
    }
  }
}
