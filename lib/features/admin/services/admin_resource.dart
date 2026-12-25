import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import '../../../models/app_role.dart';
import '../../../services/api_client.dart';
import '../../../services/mock_auth_service.dart';
import '../../../services/notification_inbox_directory.dart';
import '../../../services/screen_hold.dart';
import '../models/admin_role_management_data.dart';
import 'admin_read_failure.dart';

String? adminRequestKey() {
  final owner = currentInboxOwner();
  return owner?.role == AppRole.systemAdministrator ? owner!.key : null;
}

bool get verifiedSuperAdmin =>
    adminRequestKey() != null &&
    MockAuthService().getCurrentAdminTier() == AdminTier.superAdmin;

/// The most pages of an open list that are read again by themselves for a
/// change made elsewhere. A deeper list waits until it is refreshed.
const livePagesMax = 8;

/// Reads the first [count] pages of a list again, beside the ones on screen.
/// Null when one of them can't be read; what is on screen then stays.
Future<List<AdminResource<T>>?> readPagesAgain<T>(
  int count,
  AdminResource<T> Function(String? cursor) open,
  String? Function(T page) next,
) async {
  final read = <AdminResource<T>>[];
  void drop() {
    for (final page in read) {
      page.dispose();
    }
  }

  try {
    String? cursor;
    while (read.length < count) {
      final page = open(cursor);
      read.add(page);
      await page.load();
      final data = page.data;
      if (data == null) {
        drop();
        return null;
      }
      cursor = next(data);
      if (cursor == null) break;
    }
    return read;
  } on ScreenBusy {
    drop();
    rethrow;
  }
}

/// Shared lifecycle for scoped Admin reads and versioned, acknowledged writes.
class AdminResource<T> extends ChangeNotifier {
  AdminResource({
    required this.fetch,
    required this.parse,
    String? Function()? owner,
    Future<String?> Function()? credential,
  }) : owner = owner ?? adminRequestKey,
       credential =
           credential ??
           (() async => FirebaseAuth.instance.currentUser?.getIdToken());
  final Future<Map<String, dynamic>> Function(String token) fetch;
  final T Function(Map<String, dynamic>) parse;
  final String? Function() owner;
  final Future<String?> Function() credential;
  T? _data;
  String? _key;
  int _revision = 0;
  bool _loading = false,
      _writing = false,
      _uncertain = false,
      _conflict = false,
      _disposed = false;
  String? _error;
  AdminReadFailure? _failure;
  int _failureSequence = 0;
  bool get _current => !_disposed && _key != null && owner() == _key;
  T? get data => _current ? _data : null;
  bool get loading => _current && _loading;
  bool get writing => _current && _writing;
  bool get uncertain => _current && _uncertain;

  /// The server refused the last write because the record changed first.
  bool get conflict => _current && _conflict;
  String? get error => _current ? _error : null;
  AdminReadFailure? get failure => _current ? _failure : null;
  int get failureSequence => _current ? _failureSequence : 0;
  bool _owns(String key, int revision) =>
      _current && _key == key && _revision == revision;
  void clearSession() {
    ++_revision;
    _key = null;
    _data = null;
    _loading = false;
    _writing = false;
    _uncertain = false;
    _conflict = false;
    _error = null;
    _failure = null;
    _failureSequence = 0;
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    ++_revision;
    super.dispose();
  }

  /// Reads the record. When the service doesn't answer, what was read before
  /// stays in [data] next to the [failure]; any other failure drops it.
  Future<void> load() => _load(keep: true);

  int _checks = 0;

  /// Reads the record again for a change made elsewhere. What is on screen
  /// stays, without a loader or an error, until a newer answer is in. Skipped
  /// while something here is loading, saving or waiting to be reloaded.
  Future<void> check() async {
    if (!_current || _data == null || _loading || _writing || _uncertain) {
      return;
    }
    final key = _key!, revision = _revision, check = ++_checks;
    bool stands() => _owns(key, revision) && !_writing && check == _checks;
    final token = await credential();
    if (token == null || !stands()) return;
    final T fresh;
    try {
      fresh = parse(await fetch(token));
    } on ApiException catch (error) {
      // No longer theirs to see, or no longer there.
      if ([401, 403, 404].contains(error.statusCode) && stands()) {
        await load();
      }
      return;
    }
    if (!stands()) return;
    _data = fresh;
    _error = null;
    _failure = null;
    _failureSequence = 0;
    notifyListeners();
  }

  Future<void> _load({required bool keep}) async {
    if (_disposed) return;
    final key = owner();
    if (key == null) {
      clearSession();
      return;
    }
    if (key != _key) {
      clearSession();
      _key = key;
    }
    if (_writing) return;
    final revision = ++_revision;
    _loading = true;
    _error = null;
    _failure = null;
    _failureSequence = 0;
    notifyListeners();
    var fetching = false;
    try {
      final token = await credential();
      if (!_owns(key, revision)) return;
      if (token == null) {
        _failure = AdminReadFailure.unauthorized;
        throw StateError('Sign in required');
      }
      fetching = true;
      final raw = await fetch(token);
      if (!_owns(key, revision)) return;
      _data = parse(raw);
      _uncertain = false;
      _conflict = false;
    } on ScreenBusy {
      rethrow;
    } catch (exception) {
      if (!_owns(key, revision)) return;
      _failure ??= fetching
          ? classifyAdminReadFailure(exception)
          : AdminReadFailure.unverified;
      _failureSequence = nextAdminReadSequence();
      if (!keep || _uncertain || !adminServiceOffline(_failure)) {
        _data = null;
      }
      _error =
          'This information could not be verified. Please refresh and try again.';
    } finally {
      if (_owns(key, revision)) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<bool> mutate(
    Future<void> Function(String token, T previous) operation, {
    bool Function(T refreshed)? verify,
  }) async {
    if (!_current || _data == null || _loading || _writing || _uncertain) {
      return false;
    }
    final key = _key!, revision = _revision, previous = _data as T;
    _writing = true;
    _error = null;
    _failure = null;
    _failureSequence = 0;
    notifyListeners();
    try {
      final token = await credential();
      if (!_owns(key, revision)) return false;
      if (token == null) throw StateError('Sign in required');
      await operation(token, previous);
      if (!_owns(key, revision)) return false;
      _writing = false;
      await _load(keep: false);
      final ready =
          _current &&
          _key == key &&
          !_loading &&
          _error == null &&
          _data != null;
      if (!ready) {
        if (_current && _key == key) {
          _uncertain = true;
          _error ??=
              'The saved state could not be verified. Reload before trying again.';
          notifyListeners();
        }
        return false;
      }
      if (verify != null && !verify(_data as T)) {
        _uncertain = true;
        _error =
            'The saved state could not be verified. Reload before trying again.';
        notifyListeners();
        return false;
      }
      return true;
    } catch (exception) {
      if (_owns(key, revision)) {
        _conflict = exception is ApiException && exception.statusCode == 409;
        _writing = false;
        _uncertain = true;
        _error =
            'The change could not be confirmed, or this item changed. Reload before trying again.';
        notifyListeners();
      }
      return false;
    } finally {
      if (_owns(key, revision) && _writing) {
        _writing = false;
        notifyListeners();
      }
    }
  }
}
