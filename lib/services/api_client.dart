import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuth;
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';
import '../models/trust_standing.dart';
import 'maintenance_status_service.dart';
import 'screen_hold.dart';
import 'service_reach.dart';
import 'report_rows.dart';

/// Thin wrapper around civic_voice_api (c:\Projects\mobile\servers\civic_voice_api).
/// Auth uses server-verified password handoffs and signed session sync;
/// module requests share this client's base URL and request boundaries.
class ApiClient {
  ApiClient._();

  /// The installed app's version (major.minor.patch), set once at startup.
  /// Sent with each call so the API can ask an old app to update.
  static String? appVersion;

  Map<String, String> get _versionHeader =>
      appVersion == null ? const {} : {'X-CivicVoice-App-Version': appVersion!};

  /// Returns a single-use App Check token for the bot-checked requests, or
  /// null. Set once at startup (see AppCheckService); tests can replace it.
  static Future<String?> Function()? appCheckToken;

  /// Requests the API runs a bot check on: sending an SMS code and password
  /// sign-in.
  static const humanCheckPaths = {
    '/api/auth/registration-otp',
    '/api/auth/forgot-password-otp',
    '/api/auth/password-login',
  };

  static const humanCheckFailedMessage =
      "We couldn't confirm this request came from the CivicVoice app. "
      'Try again, or update the app.';

  static bool _isHumanCheckRefusal(String body) {
    try {
      final decoded = jsonDecode(body);
      return decoded is Map && decoded['code'] == 'HUMAN_CHECK_REQUIRED';
    } on FormatException {
      return false;
    }
  }

  Future<Map<String, String>> _humanCheckHeader(
    String path, {
    bool always = false,
  }) async {
    if (!always && !humanCheckPaths.contains(path)) return const {};
    final token = await appCheckToken?.call();
    return token == null || token.isEmpty
        ? const {}
        : {'X-Firebase-AppCheck': token};
  }

  static final ApiClient instance = ApiClient._();

  /// Told when the server wants this account signed in again.
  static void Function()? onSignInAgain;
  static const _requestTimeout = Duration(seconds: 20);

  /// Reads give up sooner, the same as web, so a refresh doesn't seem stuck.
  @visibleForTesting
  static Duration readTimeout = const Duration(seconds: 15);
  static const _uploadTimeout = Duration(seconds: 75);

  /// Public HTTPS endpoint used by release builds. Local development can
  /// override it with `--dart-define=API_BASE_URL=http://<host>:<port>`.
  ///
  /// Deliberately mutable (not const): widget tests override this to a
  /// guaranteed-unreachable address in setUp() so they never make live
  /// calls against the real dev backend/Speso, regardless of whether
  /// civic_voice_api happens to be running on the machine the tests run
  /// on (it usually is, since that's the same machine).
  static String baseUrl = const String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://api.civicvoice.eraaxis.com',
  );

  static String assetUrl(String value) {
    final uri = Uri.tryParse(value);
    if (uri == null || !uri.hasScheme) return '$baseUrl$value';
    if (uri.host == 'localhost' ||
        uri.host == '127.0.0.1' ||
        uri.host == '10.0.2.2') {
      final api = Uri.parse(baseUrl);
      return uri
          .replace(scheme: api.scheme, host: api.host, port: api.port)
          .toString();
    }
    return value;
  }

  Map<String, dynamic> _decode(http.Response response) {
    try {
      final decoded = _read(response);
      ServiceReach.instance.answered();
      return decoded;
    } on ApiException catch (error) {
      // A coded refusal (maintenance, paused reports) has its own screens.
      if (error.statusCode >= 500 && error.code == null) {
        ServiceReach.instance.failed(ServiceProblem.unavailable);
      } else {
        ServiceReach.instance.answered();
      }
      rethrow;
    }
  }

  Map<String, dynamic> _read(http.Response response) {
    Map<String, dynamic> decoded;
    try {
      decoded = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body) as Map<String, dynamic>;
    } on FormatException {
      throw const ApiException(
        statusCode: 502,
        message: 'The CivicVoice service returned an invalid response.',
      );
    }
    if (response.statusCode == 403 &&
        decoded['code'] == 'HUMAN_CHECK_REQUIRED') {
      throw const ApiException(
        statusCode: 403,
        code: 'HUMAN_CHECK_REQUIRED',
        message: humanCheckFailedMessage,
      );
    }
    if (response.statusCode == 403 && decoded['code'] == 'PHONE_NOT_OWN') {
      throw const ApiException(
        statusCode: 403,
        code: 'PHONE_NOT_OWN',
        message: 'Enter the phone number you sign in with.',
      );
    }
    if (response.statusCode == 401 && decoded['code'] == 'SIGN_IN_AGAIN') {
      onSignInAgain?.call();
      throw const ApiException(
        statusCode: 401,
        code: 'SIGN_IN_AGAIN',
        message: 'Sign in again to continue.',
      );
    }
    // New reports are paused: the server refused this submission before
    // saving anything, so the draft stays and can be sent later.
    if (response.statusCode == 503 && decoded['code'] == 'REPORTS_PAUSED') {
      MaintenanceStatusService.instance.reportPaused(decoded);
      final message = decoded['reportsPausedMessage'];
      final note = message is String && message.trim().isNotEmpty
          ? ' ${message.trim()}'
          : '';
      throw ApiException(
        statusCode: 503,
        code: 'REPORTS_PAUSED',
        message: 'New reports are paused for now.$note Your draft is saved.',
      );
    }
    // New citizen sign-ups are paused; existing accounts sign in as usual.
    if (response.statusCode == 503 && decoded['code'] == 'SIGNUPS_PAUSED') {
      MaintenanceStatusService.instance.signupsPaused.value = true;
      throw const ApiException(
        statusCode: 503,
        code: 'SIGNUPS_PAUSED',
        message: signupsPausedMessage,
      );
    }
    // Why no SMS code was sent, in words made for people.
    final reason = decoded['code'], said = decoded['error'];
    if (codeRefusalTitles.containsKey(reason) && said is String) {
      throw ApiException(
        statusCode: response.statusCode,
        code: reason as String,
        message: said,
      );
    }
    // The API asks an app older than its minimum version to update first.
    if (response.statusCode == 426 &&
        decoded['code'] == 'APP_UPDATE_REQUIRED') {
      MaintenanceStatusService.instance.reportUpdateRequired(decoded);
      throw const ApiException(
        statusCode: 426,
        code: 'APP_UPDATE_REQUIRED',
        message: 'Update CivicVoice to keep using it.',
      );
    }
    if (response.statusCode == 503 && decoded['code'] == 'MAINTENANCE') {
      MaintenanceStatusService.instance.reportBlocked(decoded);
      final message = decoded['message'];
      throw ApiException(
        statusCode: 503,
        code: 'MAINTENANCE',
        message: message is String && message.trim().isNotEmpty
            ? message.trim()
            : 'CivicVoice is down for maintenance. Try again soon.',
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw ApiException(
        statusCode: response.statusCode,
        message:
            decoded['error'] as String? ??
            'Request failed (${response.statusCode})',
      );
    }
    return decoded;
  }

  static const _unreachable = ApiException(
    statusCode: 0,
    message: 'Could not reach CivicVoice. Check your connection and try again.',
  );

  /// Unless it only [reads], live changes wait until the request is done.
  Future<T> _bounded<T>(
    Future<T> request, {
    Duration timeout = _requestTimeout,
    bool reads = false,
  }) async {
    try {
      final answer = request.timeout(timeout);
      return await (reads ? answer : ScreenHold.instance.during(() => answer));
    } on TimeoutException {
      await ServiceReach.instance.noAnswer();
      throw const ApiException(
        statusCode: 408,
        message:
            'The request took too long. Check your connection and try again.',
      );
    } on SocketException {
      await ServiceReach.instance.noAnswer();
      throw _unreachable;
    } on http.ClientException {
      // Picked up, then dropped before an answer.
      await ServiceReach.instance.noAnswer();
      throw _unreachable;
    }
  }

  /// Thrown for any non-2xx response, carrying the backend's own error
  /// message (civic_voice_api always responds with `{ "error": "..." }`)
  /// so callers can show it directly instead of a generic failure.
  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    String? idToken,
    bool checkHuman = false,
  }) async {
    final humanCheck = await _humanCheckHeader(path, always: checkHuman);
    final response = await _bounded(
      http.post(
        Uri.parse('$baseUrl$path'),
        headers: {
          ..._versionHeader,
          ...humanCheck,
          'Content-Type': 'application/json',
          if (idToken != null) 'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(body),
      ),
      // Says who is signed in; it is read again with the records.
      reads: path == '/api/auth/sync',
    );

    return _decode(response);
  }

  Future<Map<String, dynamic>> _get(String path, {required String idToken}) =>
      ScreenHold.instance.duringLiveRead(
        () async => _decode(
          await _bounded(
            http.get(
              Uri.parse('$baseUrl$path'),
              headers: {..._versionHeader, 'Authorization': 'Bearer $idToken'},
            ),
            timeout: readTimeout,
            reads: true,
          ),
        ),
      );

  /// The connection that says when something changed (see `LiveUpdates`).
  /// [gapSeconds] is how long this phone has heard nothing.
  Future<http.Request> liveRequest(int gapSeconds) async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('Sign in required');
    return http.Request('GET', Uri.parse('$baseUrl/api/live?gap=$gapSeconds'))
      ..headers.addAll({
        ..._versionHeader,
        'Accept': 'text/event-stream',
        'Authorization': 'Bearer $token',
      });
  }

  Future<Map<String, dynamic>> _patch(
    String path,
    Map<String, dynamic> body, {
    required String idToken,
  }) async {
    final response = await _bounded(
      http.patch(
        Uri.parse('$baseUrl$path'),
        headers: {
          ..._versionHeader,
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(body),
      ),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> _put(
    String path,
    Map<String, dynamic> body, {
    required String idToken,
  }) async {
    final response = await _bounded(
      http.put(
        Uri.parse('$baseUrl$path'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode(body),
      ),
    );
    return _decode(response);
  }

  Future<Map<String, dynamic>> notificationInbox({
    required String idToken,
    String? cursor,
  }) => _get(
    '/api/notifications?limit=25${cursor == null ? '' : '&cursor=${Uri.encodeQueryComponent(cursor)}'}',
    idToken: idToken,
  );

  Future<Map<String, dynamic>> notificationAction({
    required String idToken,
    required List<String> ids,
    required String action,
  }) => _post('/api/notifications/actions', {
    'ids': ids,
    'action': action,
  }, idToken: idToken);

  /// Schedules the signed-in citizen's account for deletion in 30 days and
  /// returns the date the API set.
  Future<DateTime> requestAccountDeletion({required String idToken}) async {
    final result = await _post('/api/account/deletion', {
      'confirm': 'DELETE',
    }, idToken: idToken);
    final at = result['scheduledDeletionAt'];
    final date = at is String ? DateTime.tryParse(at)?.toLocal() : null;
    if (date == null) {
      throw const ApiException(
        statusCode: 502,
        message: 'Could not confirm the deletion date.',
      );
    }
    return date;
  }

  /// Signs the account out on every other device. Returns a fresh custom
  /// token so this device can sign straight back in, or null if the API
  /// could not issue one.
  Future<String?> signOutOtherDevices({required String idToken}) async {
    final result = await _post(
      '/api/auth/sign-out-other-devices',
      const <String, dynamic>{},
      idToken: idToken,
    );
    final token = result['customToken'];
    return token is String && token.isNotEmpty ? token : null;
  }

  /// Cancels a pending account deletion.
  Future<void> cancelAccountDeletion({required String idToken}) async {
    _decode(
      await _bounded(
        http.delete(
          Uri.parse('$baseUrl/api/account/deletion'),
          headers: {..._versionHeader, 'Authorization': 'Bearer $idToken'},
        ),
      ),
    );
  }

  Future<void> deleteReport(String id, {required String idToken}) async {
    _decode(
      await _bounded(
        http.delete(
          Uri.parse('$baseUrl/api/reports/$id'),
          headers: {..._versionHeader, 'Authorization': 'Bearer $idToken'},
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> _multipart(
    String method,
    String path, {
    required String idToken,
    required Map<String, String> fields,
    Map<String, List<String>> files = const {},
  }) async {
    final request = http.MultipartRequest(method, Uri.parse('$baseUrl$path'))
      ..headers.addAll(_versionHeader)
      ..headers['Authorization'] = 'Bearer $idToken'
      ..fields.addAll(fields);
    for (final entry in files.entries) {
      for (final filePath in entry.value) {
        if (!await File(filePath).exists()) {
          throw const ApiException(
            statusCode: 400,
            message: 'An attached photo is missing. Add it again.',
          );
        }
        request.files.add(
          await http.MultipartFile.fromPath(
            entry.key,
            filePath,
            contentType: _imageMediaType(filePath),
          ),
        );
      }
    }
    final streamed = await _bounded(request.send(), timeout: _uploadTimeout);
    return _decode(
      await _bounded(
        http.Response.fromStream(streamed),
        timeout: _uploadTimeout,
      ),
    );
  }

  MediaType _imageMediaType(String path) {
    final extension = path.toLowerCase().split('.').last;
    return switch (extension) {
      'png' => MediaType('image', 'png'),
      'webp' => MediaType('image', 'webp'),
      'heic' => MediaType('image', 'heic'),
      'heif' => MediaType('image', 'heif'),
      _ => MediaType('image', 'jpeg'),
    };
  }

  /// Sends a real SMS verification code to confirm the citizen owns this
  /// phone number before any account gets created for it. Must succeed
  /// before [registerCitizen] will accept the matching otp.
  Future<DateTime?> sendRegistrationOtp(String phone) async {
    final result = await _post('/api/auth/registration-otp', {'phone': phone});
    return _otpExpiryFrom(result);
  }

  /// Completes Citizen self-registration — creates the Firebase Auth
  /// identity (real phone number + a synthetic login email + the password
  /// the citizen just typed) and the mirrored Postgres row, but only once
  /// Speso verifies [otp] against the latest code requested through
  /// [sendRegistrationOtp]. Returns the synthetic email so the caller can
  /// immediately sign in through Firebase password authentication.
  ///
  /// Pass [guestIdToken] when the caller is currently signed in as an
  /// existing Guest, including a partially linked provider — the backend
  /// upgrades that same account in place instead of creating a new one,
  /// so any reports filed while a guest carry over automatically.
  Future<SyncedUser> registerCitizen({
    required String fullName,
    required String phone,
    required String password,
    required String otp,
    String? guestIdToken,
    String? expectedUid,
  }) async {
    if (expectedUid != null &&
        (guestIdToken == null || guestIdToken.trim().isEmpty)) {
      throw const ApiException(
        statusCode: 401,
        message:
            'Your registration session could not be verified. Please sign in again.',
      );
    }
    final result = await _post('/api/auth/citizen-register', {
      'fullName': fullName,
      'phone': phone,
      'password': password,
      'otp': otp,
    }, idToken: guestIdToken);
    final raw = result['user'];
    if (raw is! Map<String, dynamic> ||
        ['id', 'publicId', 'firebaseUid', 'fullName'].any(
          (key) => raw[key] is! String || (raw[key] as String).trim().isEmpty,
        ) ||
        raw['fullName'] != fullName.trim() ||
        raw['role'] != 'CITIZEN' ||
        raw['active'] != true ||
        raw['isGuest'] != false ||
        raw['mustChangePassword'] != false ||
        expectedUid != null && raw['firebaseUid'] != expectedUid) {
      throw const ApiException(
        statusCode: 502,
        message:
            'Registration could not be verified. Please sign in or refresh your session.',
      );
    }
    try {
      return SyncedUser.fromJson(raw);
    } catch (_) {
      throw const ApiException(
        statusCode: 502,
        message:
            'Registration could not be verified. Please sign in or refresh your session.',
      );
    }
  }

  /// The API verifies the password and returns a short-lived Firebase custom
  /// handoff. Never fall back to direct Firebase password authentication.
  Future<String> passwordLogin({
    required String phone,
    required String password,
  }) async {
    final humanCheck = await _humanCheckHeader('/api/auth/password-login');
    final response = await _bounded(
      http.post(
        Uri.parse('$baseUrl/api/auth/password-login'),
        headers: {
          ..._versionHeader,
          ...humanCheck,
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'phone': phone, 'password': password}),
      ),
    );
    if (response.statusCode == 403 && _isHumanCheckRefusal(response.body)) {
      throw const ApiException(
        statusCode: 403,
        code: 'HUMAN_CHECK_REQUIRED',
        message: humanCheckFailedMessage,
      );
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      // Do not mistake an HTML proxy error or a missing endpoint for a bad
      // password, and do not render arbitrary upstream error bodies.
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Could not complete sign-in.',
      );
    }
    try {
      final result = jsonDecode(response.body);
      final token = result is Map ? result['customToken'] : null;
      if (token is String && token.trim().isNotEmpty) return token;
    } on FormatException {
      /* Handled as an invalid service response below. */
    }
    throw const ApiException(
      statusCode: 502,
      message: 'Could not verify the sign-in response.',
    );
  }

  /// Upserts the signed-in Firebase user into Postgres and returns that
  /// row — the only place the app learns a signed-in user's real `role`.
  /// [newGuest] sends the App Check token, for the call that starts a Guest
  /// session.
  Future<SyncedUser> syncUser({
    required String idToken,
    String? fullName,
    bool newGuest = false,
  }) async {
    final result = await _post(
      '/api/auth/sync',
      {
        ...fullName == null ? const {} : {'fullName': fullName},
      },
      idToken: idToken,
      checkHuman: newGuest,
    );
    return SyncedUser.fromJson(result['user'] as Map<String, dynamic>);
  }

  /// Best-effort evidence of a logout request, not proof of token revocation.
  Future<void> reportSignOut({required String idToken}) async {
    _decode(
      await _bounded(
        http.post(
          Uri.parse('$baseUrl/api/auth/session-events'),
          headers: {
            ..._versionHeader,
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode({'type': 'SIGN_OUT'}),
        ),
        timeout: const Duration(milliseconds: 1500),
      ),
    );
  }

  /// Admin provisions a Municipal/Maintenance/Ministry/Admin account —
  /// creates the real Firebase identity (phone + synthetic login email +
  /// a generated temp password) and mirrors it into Postgres, then SMS's
  /// the temp password via Speso. [idToken] must belong to a
  /// signed-in real ADMIN — the backend 403s otherwise. [role] is the
  /// backend's UserRole string (MUNICIPAL/MAINTENANCE/MINISTRY/ADMIN).
  ///
  /// Region/Assembly/Admin-tier scoping — real on the Flutter side via
  /// AdminSession — has no backend model yet (no Assembly/Team table in
  /// Postgres), so none of that is sent or persisted here yet.
  Future<Map<String, dynamic>> createStaffUser({
    required String idToken,
    required String fullName,
    required String phone,
    required String role,
    String? adminTier,
    String? region,
    String? assembly,
  }) async {
    final body = <String, dynamic>{
      'fullName': fullName,
      'phone': phone,
      'role': role,
    };
    if (adminTier != null) body['adminTier'] = adminTier;
    if (region != null) body['region'] = region;
    if (assembly != null) body['assembly'] = assembly;
    final result = await _post('/api/admin/users', body, idToken: idToken);
    return result;
  }

  /// Sets a new real Firebase password for the signed-in user and, if they
  /// had User.mustChangePassword set (a staff account still on its
  /// generated temp password), clears it. Used for both the forced
  /// first-login reset and a voluntary change-password.
  Future<void> changePassword({
    required String idToken,
    required String newPassword,
  }) async {
    await _post('/api/auth/change-password', {
      'newPassword': newPassword,
    }, idToken: idToken);
  }

  Future<DateTime?> sendForgotPasswordOtp(String phone) async {
    final result = await _post('/api/auth/forgot-password-otp', {
      'phone': phone,
    });
    return _otpExpiryFrom(result);
  }

  Future<DateTime?> sendAuthenticatedPasswordChangeOtp({
    required String idToken,
    required String phone,
  }) async {
    final result = await _post('/api/auth/change-password-otp', {
      'phone': phone,
    }, idToken: idToken);
    return _otpExpiryFrom(result);
  }

  Future<String> verifyAuthenticatedPasswordChangeOtp({
    required String idToken,
    required String otp,
  }) async {
    final result = await _post('/api/auth/verify-change-password-otp', {
      'otp': otp,
    }, idToken: idToken);
    return result['resetToken'] as String;
  }

  Future<String> verifyPasswordResetOtp({
    required String phone,
    required String otp,
  }) async {
    final result = await _post('/api/auth/verify-password-reset-otp', {
      'phone': phone,
      'otp': otp,
    });
    return result['resetToken'] as String;
  }

  Future<void> registerPushToken({
    required String idToken,
    required String token,
    required String platform,
  }) async {
    await _post('/api/auth/push-token', {
      'token': token,
      'platform': platform,
    }, idToken: idToken);
  }

  Future<void> unregisterPushToken({
    required String idToken,
    required String token,
  }) async {
    await _post('/api/auth/push-token/unregister', {
      'token': token,
    }, idToken: idToken);
  }

  Future<void> resetPassword({
    required String phone,
    required String resetToken,
    required String newPassword,
  }) async {
    await _post('/api/auth/reset-password', {
      'phone': phone,
      'resetToken': resetToken,
      'newPassword': newPassword,
    });
  }

  Future<List<Map<String, dynamic>>> listReports({
    required String idToken,
  }) async {
    final result = await _get('/api/reports', idToken: idToken);
    return reportRowsFrom(result['reports']);
  }

  Future<List<Map<String, dynamic>>> fetchNearbySeconding({
    required String idToken,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime capturedAt,
  }) async {
    final query = Uri(
      queryParameters: {
        'latitude': '$latitude',
        'longitude': '$longitude',
        'accuracy': '$accuracy',
        'capturedAt': _positionTimestamp(capturedAt),
      },
    ).query;
    final result = await _get(
      '/api/reports/nearby-seconding?$query',
      idToken: idToken,
    );
    return (result['reports'] as List).cast<Map<String, dynamic>>();
  }

  Future<void> secondReport(
    String reportId, {
    required String idToken,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime capturedAt,
  }) async {
    final result =
        await _post('/api/reports/${Uri.encodeComponent(reportId)}/second', {
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'capturedAt': _positionTimestamp(capturedAt),
        }, idToken: idToken);
    final count = result['seconderCount'];
    if (result['secondedByMe'] != true ||
        count is! int ||
        count < 1 ||
        count > 5) {
      throw const ApiException(
        statusCode: 502,
        message:
            'Could not verify this confirmation. Refresh Nearby Reports before trying again.',
      );
    }
  }

  /// Flags someone else's report as breaking the posting rules.
  Future<void> flagReport(
    String reportId, {
    required String idToken,
    required String reason,
    String? client,
  }) async {
    final result = await _post(
      '/api/reports/${Uri.encodeComponent(reportId)}/report-content',
      {'reason': reason, 'client': ?client},
      idToken: idToken,
    );
    if (result['reported'] != true) {
      throw const ApiException(
        statusCode: 502,
        message: 'This could not be sent. Try again.',
      );
    }
  }

  static String _positionTimestamp(DateTime value) =>
      DateTime.fromMillisecondsSinceEpoch(
        value.millisecondsSinceEpoch,
        isUtc: true,
      ).toIso8601String();

  Future<List<Map<String, dynamic>>> listMunicipalMaintenanceOptions({
    required String idToken,
  }) async {
    final result = await _get(
      '/api/reports/maintenance-options',
      idToken: idToken,
    );
    return (result['teams'] as List).cast<Map<String, dynamic>>();
  }

  Future<List<Map<String, dynamic>>> listMaintenanceTeams({
    required String idToken,
  }) async {
    final result = await _get('/api/admin/maintenance-teams', idToken: idToken);
    return (result['teams'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> createMaintenanceTeam({
    required String idToken,
    required Map<String, dynamic> fields,
  }) async {
    final result = await _post(
      '/api/admin/maintenance-teams',
      fields,
      idToken: idToken,
    );
    return result['team'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> updateMaintenanceTeam(
    String teamId, {
    required String idToken,
    required Map<String, dynamic> fields,
  }) async {
    final result = await _patch(
      '/api/admin/maintenance-teams/$teamId',
      fields,
      idToken: idToken,
    );
    return result['team'] as Map<String, dynamic>;
  }

  Future<void> deleteMaintenanceTeam(
    String teamId, {
    required String idToken,
  }) async {
    _decode(
      await _bounded(
        http.delete(
          Uri.parse('$baseUrl/api/admin/maintenance-teams/$teamId'),
          headers: {..._versionHeader, 'Authorization': 'Bearer $idToken'},
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> getReport(
    String id, {
    required String idToken,
  }) async {
    final result = await _get('/api/reports/$id', idToken: idToken);
    return result['report'] as Map<String, dynamic>;
  }

  /// The signed-in crew member's own team status (API #16).
  Future<Map<String, dynamic>> getTeamStatus({required String idToken}) async {
    final result = await _get('/api/maintenance/team/status', idToken: idToken);
    return result['team'] as Map<String, dynamic>;
  }

  /// The crew's own team with members (API #17).
  Future<Map<String, dynamic>> getCrewTeam({required String idToken}) async {
    final result = await _get('/api/maintenance/team', idToken: idToken);
    return result['team'] as Map<String, dynamic>;
  }

  /// Team lead only: let a member update the team's reports, or stop.
  Future<Map<String, dynamic>> setMemberCanUpdate({
    required String memberPublicId,
    required bool canUpdate,
    required String idToken,
  }) async {
    final response = await _bounded(
      http.put(
        Uri.parse(
          '$baseUrl/api/maintenance/team/members/${Uri.encodeComponent(memberPublicId)}',
        ),
        headers: {
          ..._versionHeader,
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({'canUpdate': canUpdate}),
      ),
    );
    return _decode(response)['member'] as Map<String, dynamic>;
  }

  /// Team lead only: set Off duty (optionally until [until]) or back on.
  Future<Map<String, dynamic>> setTeamOffDuty({
    required bool offDuty,
    DateTime? until,
    required String idToken,
  }) async {
    final response = await _bounded(
      http.put(
        Uri.parse('$baseUrl/api/maintenance/team/status'),
        headers: {
          ..._versionHeader,
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $idToken',
        },
        body: jsonEncode({
          'offDuty': offDuty,
          if (offDuty && until != null)
            'until': until.toUtc().toIso8601String(),
        }),
      ),
    );
    return _decode(response)['team'] as Map<String, dynamic>;
  }

  /// Possible originals for a report an officer is reviewing (API #20).
  Future<List<Map<String, dynamic>>> duplicateSuggestions(
    String id, {
    required String idToken,
  }) async {
    final result = await _get(
      '/api/reports/$id/duplicate-suggestions',
      idToken: idToken,
    );
    return (result['reports'] as List? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  /// "Different issue": the suggestion stops coming back for this report.
  Future<void> dismissDuplicate(
    String id,
    String otherId, {
    required String idToken,
  }) async {
    await _post(
      '/api/reports/$id/duplicate-suggestions/$otherId/dismiss',
      const {},
      idToken: idToken,
    );
  }

  /// Closes [id] as a duplicate of [originalId]; its reporter follows it.
  Future<void> combineReport(
    String id,
    String originalId, {
    required String idToken,
  }) async {
    await _post('/api/reports/$id/combine', {
      'originalId': originalId,
    }, idToken: idToken);
  }

  /// Puts a combined report back on its own, within 7 days.
  Future<void> undoCombine(String id, {required String idToken}) async {
    await _post('/api/reports/$id/undo-combine', const {}, idToken: idToken);
  }

  Future<Map<String, dynamic>> claimReportReview(
    String id, {
    required String idToken,
  }) async {
    final result = await _post(
      '/api/reports/$id/claim-review',
      const {},
      idToken: idToken,
    );
    return result['report'] as Map<String, dynamic>;
  }

  /// Saves the reviewing officer's checklist. [expectedRevision] is the
  /// revision the officer last saw; a stale value returns 409 so a second
  /// device can't silently overwrite the first. Returns the server's
  /// `verification` object: revision, checklist, savedAt, savedBy, verifiedAt.
  Future<Map<String, dynamic>> saveReportVerification(
    String id, {
    required String idToken,
    required int expectedRevision,
    required Map<String, bool> checklist,
  }) async {
    final result = await _put('/api/reports/$id/verification', {
      'expectedRevision': expectedRevision,
      'checklist': checklist,
    }, idToken: idToken);
    if (result['reportId'] != id || result['verification'] is! Map) {
      throw const ApiException(
        statusCode: 502,
        message: 'The checklist save was not confirmed. Reload the report.',
      );
    }
    return (result['verification'] as Map).cast<String, dynamic>();
  }

  Future<Map<String, dynamic>> createReport({
    required String idToken,
    required Map<String, String> fields,
    List<String> photoPaths = const [],
  }) async {
    final key = fields['submissionKey'];
    if (key == null || !RegExp(r'^[a-zA-Z0-9_-]{16,128}$').hasMatch(key)) {
      throw const ApiException(
        statusCode: 400,
        message: 'Submission key required.',
      );
    }
    final result = await _multipart(
      'POST',
      '/api/reports',
      idToken: idToken,
      fields: fields,
      files: {'photos': photoPaths},
    );
    return validateReportReceipt(result, key);
  }

  /// The words that decide a report's category when nobody picked one.
  Future<Map<String, dynamic>> reportCategoryRules({required String idToken}) =>
      _get('/api/reports/category-rules', idToken: idToken);

  /// Gideon's category for a draft, or the rules' when it can't answer.
  Future<Map<String, dynamic>> reportCategorySuggestion({
    required String idToken,
    required String title,
    required String description,
  }) => _post('/api/reports/category-suggestion', {
    'title': title,
    'description': description,
  }, idToken: idToken);

  /// Gideon's one line for the officer reviewing report [id].
  Future<Map<String, dynamic>> gideonNote(
    String id, {
    required String idToken,
  }) => _get('/api/reports/$id/gideon-note', idToken: idToken);

  /// The Ministry's latest summary.
  Future<Map<String, dynamic>> ministrySummary({required String idToken}) =>
      _get('/api/ministry/gideon-summary', idToken: idToken);

  /// `{region, assembly}` for an issue pin, both null when none covers it.
  Future<Map<String, dynamic>> assemblyFor({
    required String idToken,
    required double latitude,
    required double longitude,
  }) => _post('/api/reports/assembly', {
    'latitude': latitude,
    'longitude': longitude,
  }, idToken: idToken);

  Future<List<Map<String, dynamic>>> reportDuplicateCandidates({
    required String idToken,
    required Map<String, dynamic> issue,
  }) async {
    final result = await _post(
      '/api/reports/duplicate-candidates',
      issue,
      idToken: idToken,
    );
    final rows = result['reports'];
    if (rows is! List ||
        rows.length > 3 ||
        rows.any((row) => row is! Map<String, dynamic>)) {
      throw const FormatException('Similar reports could not be verified.');
    }
    return rows.cast<Map<String, dynamic>>();
  }

  /// A successful HTTP response alone cannot acknowledge an uncertain save.
  static Map<String, dynamic> validateReportReceipt(
    Map<String, dynamic> result,
    String key,
  ) {
    final receipt = result['submission'];
    final report = result['report'];
    if (receipt is! Map ||
        receipt['key'] != key ||
        receipt['replayed'] is! bool ||
        report is! Map<String, dynamic> ||
        report['id'] is! String ||
        (report['id'] as String).trim().isEmpty ||
        report['publicReference'] is! String ||
        (report['publicReference'] as String).trim().isEmpty) {
      throw const ApiException(
        statusCode: 502,
        message: 'Submission not confirmed. Check the same submission again.',
      );
    }
    return report;
  }

  Future<Map<String, dynamic>> updateReport(
    String id, {
    required String idToken,
    required Map<String, String?> fields,
    List<String> resolutionPhotoPaths = const [],
  }) async {
    // The API rate-limits multipart requests (12 per user per 10 minutes,
    // shared with report creation). Workflow decisions that carry no photos
    // must go as JSON, or a busy officer or crew is throttled on ordinary
    // claims, assignments, approvals and progress notes.
    if (resolutionPhotoPaths.isEmpty) {
      final result = await _patch('/api/reports/$id', fields, idToken: idToken);
      return result['report'] as Map<String, dynamic>;
    }
    final result = await _multipart(
      'PATCH',
      '/api/reports/$id',
      idToken: idToken,
      // A form part can't carry null; only JSON decisions clear a value.
      fields: {
        for (final MapEntry(:key, :value) in fields.entries) key: ?value,
      },
      files: {'resolutionPhotos': resolutionPhotoPaths},
    );
    return result['report'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> listUsers({
    required String idToken,
  }) async {
    final result = await _get('/api/admin/users', idToken: idToken);
    return (result['users'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> adminOverview({required String idToken}) =>
      _get('/api/admin/overview', idToken: idToken);

  Future<Map<String, dynamic>> adminRoutingQueue({
    required String idToken,
    String query = '',
    String? cursor,
  }) {
    final params = Uri(
      queryParameters: {
        'limit': '25',
        if (query.isNotEmpty) 'q': query,
        'cursor': ?cursor,
      },
    ).query;
    return _get('/api/admin/report-routing?$params', idToken: idToken);
  }

  Future<Map<String, dynamic>> adminRoutingReport(
    String id, {
    required String idToken,
  }) => _get(
    '/api/admin/report-routing/${Uri.encodeComponent(id)}',
    idToken: idToken,
  );

  Future<Map<String, dynamic>> routeAdminReport(
    String id, {
    required String idToken,
    required Map<String, dynamic> body,
  }) => _patch(
    '/api/admin/report-routing/${Uri.encodeComponent(id)}',
    body,
    idToken: idToken,
  );

  /// The report pages a Super Admin has hidden.
  Future<Map<String, dynamic>> hiddenPublicPages({required String idToken}) =>
      _get('/api/admin/public-pages', idToken: idToken);

  Future<Map<String, dynamic>> publicPage(
    String reference, {
    required String idToken,
  }) => _get(
    '/api/admin/public-pages/${Uri.encodeComponent(reference)}',
    idToken: idToken,
  );

  Future<Map<String, dynamic>> setPublicPageHidden(
    String reference, {
    required String idToken,
    required bool hidden,
    required String reason,
  }) => _patch('/api/admin/public-pages/${Uri.encodeComponent(reference)}', {
    'hidden': hidden,
    'reason': reason,
  }, idToken: idToken);

  Future<Map<String, dynamic>> adminAlerts({
    required String idToken,
    String state = 'ACTIVE',
    String query = '',
    String? cursor,
  }) {
    final params = Uri(
      queryParameters: {
        'limit': '25',
        'state': state,
        if (query.isNotEmpty) 'q': query,
        'cursor': ?cursor,
      },
    ).query;
    return _get('/api/admin/alerts?$params', idToken: idToken);
  }

  // Help: the signed-in person's own requests.
  Future<Map<String, dynamic>> helpRequests({required String idToken}) =>
      _get('/api/help', idToken: idToken);

  Future<Map<String, dynamic>> helpRequest(
    String id, {
    required String idToken,
  }) => _get('/api/help/${Uri.encodeComponent(id)}', idToken: idToken);

  Future<Map<String, dynamic>> askForHelp({
    required String idToken,
    required String topic,
    required String message,
    String? email,
    String? client,
  }) => _post('/api/help', {
    'topic': topic,
    'message': message,
    'email': ?email,
    'client': ?client,
  }, idToken: idToken);

  Future<Map<String, dynamic>> addHelpMessage(
    String id, {
    required String idToken,
    required String message,
  }) => _post('/api/help/${Uri.encodeComponent(id)}/messages', {
    'message': message,
  }, idToken: idToken);

  // The Help Desk, for Super Admins.
  Future<Map<String, dynamic>> helpDesk({
    required String idToken,
    String state = 'WAITING',
    String query = '',
    String? cursor,
  }) {
    final params = Uri(
      queryParameters: {
        'state': state,
        'limit': '25',
        if (query.isNotEmpty) 'q': query,
        'cursor': ?cursor,
      },
    ).query;
    return _get('/api/admin/help?$params', idToken: idToken);
  }

  Future<Map<String, dynamic>> helpDeskRequest(
    String id, {
    required String idToken,
  }) => _get('/api/admin/help/${Uri.encodeComponent(id)}', idToken: idToken);

  Future<Map<String, dynamic>> answerHelp(
    String id, {
    required String idToken,
    required String message,
    required String expectedUpdatedAt,
  }) => _post('/api/admin/help/${Uri.encodeComponent(id)}/messages', {
    'message': message,
    'expectedUpdatedAt': expectedUpdatedAt,
  }, idToken: idToken);

  Future<Map<String, dynamic>> setHelpState(
    String id, {
    required String idToken,
    required String state,
    required String expectedUpdatedAt,
  }) => _patch('/api/admin/help/${Uri.encodeComponent(id)}', {
    'state': state,
    'expectedUpdatedAt': expectedUpdatedAt,
  }, idToken: idToken);

  Future<Map<String, dynamic>> resendHelpEmail(
    String id,
    String messageId, {
    required String idToken,
  }) => _post(
    '/api/admin/help/${Uri.encodeComponent(id)}/messages/'
    '${Uri.encodeComponent(messageId)}/email',
    const {},
    idToken: idToken,
  );

  Future<Map<String, dynamic>> adminAlert(
    String id, {
    required String idToken,
  }) => _get('/api/admin/alerts/${Uri.encodeComponent(id)}', idToken: idToken);

  Future<Map<String, dynamic>> reviewAdminAlert(
    String id, {
    required String idToken,
    required String action,
    required int revision,
    required String note,
  }) => _patch('/api/admin/alerts/${Uri.encodeComponent(id)}', {
    'action': action,
    'expectedRevision': revision,
    'note': note,
  }, idToken: idToken);

  /// Finishes a failed account deletion from its alert (Super Admin only).
  Future<Map<String, dynamic>> deleteAccountFromAlert(
    String id, {
    required String idToken,
  }) => _post('/api/admin/alerts/${Uri.encodeComponent(id)}/deletion', {
    'confirm': 'DELETE',
  }, idToken: idToken);

  Future<List<Map<String, dynamic>>> listAdminActivity({
    required String idToken,
    String? search,
  }) async {
    final query = (search != null && search.trim().isNotEmpty)
        ? '?q=${Uri.encodeQueryComponent(search.trim())}'
        : '';
    final result = await _get('/api/admin/activity$query', idToken: idToken);
    return (result['activity'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> adminActivityPage({
    required String idToken,
    required Map<String, String> query,
  }) => _get(
    '/api/admin/activity?${Uri(queryParameters: {...query, 'limit': '50'}).query}',
    idToken: idToken,
  );

  Future<Map<String, dynamic>> adminActivityDetail(
    String id, {
    required String idToken,
  }) =>
      _get('/api/admin/activity/${Uri.encodeComponent(id)}', idToken: idToken);

  Future<Map<String, dynamic>> getAdminHealth({required String idToken}) async {
    return _get('/api/admin/health', idToken: idToken);
  }

  Future<Map<String, dynamic>> getAdminSettings({
    required String idToken,
  }) async {
    final result = await _get('/api/admin/settings', idToken: idToken);
    return result['settings'] as Map<String, dynamic>;
  }

  /// Public: no token, so it also works while signed out.
  Future<Map<String, dynamic>> getStatus() async => _decode(
    await _bounded(
      http.get(Uri.parse('$baseUrl/api/status'), headers: _versionHeader),
      timeout: const Duration(seconds: 8),
      reads: true,
    ),
  );

  Future<Map<String, dynamic>> getSessionSettings({
    required String idToken,
  }) async {
    return _get('/api/auth/session-settings', idToken: idToken);
  }

  /// Role Management: the fixed catalog plus the Assembly Admin switches.
  Future<Map<String, dynamic>> getAdminRoles({required String idToken}) =>
      _get('/api/admin/roles', idToken: idToken);

  /// Turns Assembly Admin powers on or off, e.g. {'createStaff': false}.
  Future<Map<String, dynamic>> updateAssemblyAdminPowers({
    required String idToken,
    required Map<String, bool> powers,
  }) => _patch('/api/admin/roles/assembly-admin-powers', {
    'powers': powers,
  }, idToken: idToken);

  Future<Map<String, dynamic>> updateAdminSettings({
    required String idToken,
    required Map<String, dynamic> fields,
  }) async {
    final result = await _patch(
      '/api/admin/settings',
      fields,
      idToken: idToken,
    );
    return result['settings'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> listMinistryMunicipalContacts({
    required String idToken,
  }) async {
    final result = await _get(
      '/api/ministry/municipal-contacts',
      idToken: idToken,
    );
    return (result['officers'] as List).cast<Map<String, dynamic>>();
  }

  Future<Map<String, dynamic>> updateUser(
    String userId, {
    required String idToken,
    required Map<String, dynamic> fields,
  }) async {
    final result = await _patch(
      '/api/admin/users/$userId',
      fields,
      idToken: idToken,
    );
    return result['user'] as Map<String, dynamic>;
  }

  /// Resend link (API #31): a new single-use set-password link by SMS for a
  /// staff account. The old link stops working; the send is audited.
  Future<Map<String, dynamic>> sendPasswordLink(
    String userId, {
    required String idToken,
  }) => _post(
    '/api/admin/users/$userId/password-link',
    const {},
    idToken: idToken,
  );

  Future<void> deleteUser(String userId, {required String idToken}) async {
    _decode(
      await _bounded(
        http.delete(
          Uri.parse('$baseUrl/api/admin/users/$userId'),
          headers: {..._versionHeader, 'Authorization': 'Bearer $idToken'},
        ),
      ),
    );
  }

  Future<Map<String, dynamic>> updateProfile({
    required String idToken,
    String? fullName,
  }) async {
    final result = await _patch('/api/auth/me', {
      ...fullName == null ? const {} : {'fullName': fullName},
    }, idToken: idToken);
    return result['user'] as Map<String, dynamic>;
  }

  /// The account's Nearby Reports switch; null when the person never chose.
  Future<bool?> nearbyReportsChoice({required String idToken}) async =>
      _nearbyReportsFrom(
        await _get('/api/auth/me/preferences', idToken: idToken),
      );

  Future<bool?> saveNearbyReportsChoice(
    bool value, {
    required String idToken,
  }) async => _nearbyReportsFrom(
    await _patch('/api/auth/me/preferences', {
      'nearbyReports': value,
    }, idToken: idToken),
  );

  bool? _nearbyReportsFrom(Map<String, dynamic> result) =>
      (result['preferences'] as Map<String, dynamic>)['nearbyReports'] as bool?;

  DateTime? _otpExpiryFrom(Map<String, dynamic> result) {
    final value = result['expiresAt'];
    return value is String ? DateTime.tryParse(value) : null;
  }
}

class SyncedUser {
  const SyncedUser({
    required this.id,
    required this.publicId,
    required this.role,
    required this.fullName,
    required this.mustChangePassword,
    required this.phone,
    required this.adminTier,
    required this.region,
    required this.assembly,
    required this.maintenanceTeamId,
    required this.maintenanceTeamName,
    required this.maintenanceTeamLeadUserId,
    required this.isGuest,
    this.scheduledDeletionAt,
    this.firebaseUid,
    this.active = false,
    this.trustRating,
  });

  final String id;
  final String publicId;
  final String role;
  final String fullName;
  final bool mustChangePassword;
  final String? phone;
  final String? adminTier;
  final String? region;
  final String? assembly;
  final String? maintenanceTeamId;
  final String? maintenanceTeamName;
  final String? maintenanceTeamLeadUserId;
  final bool isGuest;
  final String? firebaseUid;
  final bool active;
  final TrustStandingData? trustRating;

  /// When a citizen's requested account deletion happens; null if none.
  final DateTime? scheduledDeletionAt;

  factory SyncedUser.fromJson(Map<String, dynamic> json) {
    return SyncedUser(
      id: json['id'] as String,
      publicId: json['publicId'] as String? ?? json['id'] as String,
      role: json['role'] as String,
      fullName: json['fullName'] as String,
      mustChangePassword: json['mustChangePassword'] as bool? ?? false,
      phone: json['phone'] as String?,
      adminTier: json['adminTier'] as String?,
      region: json['region'] as String?,
      assembly: json['assembly'] as String?,
      maintenanceTeamId: json['maintenanceTeamId'] as String?,
      maintenanceTeamName: json['maintenanceTeamName'] as String?,
      maintenanceTeamLeadUserId: json['maintenanceTeamLeadUserId'] as String?,
      isGuest: json['isGuest'] as bool? ?? false,
      firebaseUid: json['firebaseUid'] as String?,
      active: json['active'] == true,
      scheduledDeletionAt: json['scheduledDeletionAt'] is String
          ? DateTime.tryParse(json['scheduledDeletionAt'] as String)?.toLocal()
          : null,
      trustRating:
          json['role'] == 'CITIZEN' &&
              json['isGuest'] != true &&
              json['active'] == true
          ? TrustStandingData.fromJson(json['trustRating'])
          : null,
    );
  }
}

/// Shown when the API refuses a sign-up with 503 SIGNUPS_PAUSED.
const signupsPausedMessage =
    'New accounts are paused for now. If you already have an account, you can log in.';

/// The alert title for each reason the API gives for not sending an SMS code.
/// Same words as the web app.
const codeRefusalTitles = {
  'SMS_NUMBER_LIMIT': 'Daily Limit Reached',
  'SMS_DAY_LIMIT': 'Daily Limit Reached',
  'SMS_NETWORK_LIMIT': 'Please Wait',
  'SMS_CODES_OFF': 'Codes Paused',
};

class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.code,
  });

  final int statusCode;
  final String message;

  /// The API's machine-readable code, when it sends one (e.g. MAINTENANCE).
  final String? code;

  @override
  String toString() => message;
}
