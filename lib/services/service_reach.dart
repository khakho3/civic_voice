import 'dart:async';
import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' show ClientException;

import 'api_client.dart' show ApiException;

/// Why CivicVoice isn't answering.
enum ServiceProblem {
  /// This phone has no internet.
  offline("You're offline", 'Check your connection and try again.'),

  /// The phone may be online, but the service gave no answer.
  unreachable(
    "Can't reach CivicVoice",
    'Check your connection or try again shortly.',
  ),

  /// The service answered that it is broken.
  unavailable('Service unavailable', 'Please try again shortly.');

  const ServiceProblem(this.title, this.message);

  /// Shared with web's `serviceProblem.js`; change both together.
  final String title;
  final String message;

  /// [title] as a sentence, to say something after it.
  String get sentence =>
      this == unavailable ? 'The service is unavailable.' : '$title.';
}

/// What the last request to CivicVoice found. `ApiClient` reports here, so a
/// screen can say why it has nothing new without every directory having to
/// pass its error along.
class ServiceReach {
  ServiceReach._();

  static final ServiceReach instance = ServiceReach._();

  /// Null while CivicVoice answers.
  final ValueNotifier<ServiceProblem?> problem = ValueNotifier(null);

  /// The latest failure, kept while other requests get through.
  ServiceProblem? lastProblem;

  /// How many requests have failed, to tell whether one did during a refresh.
  int failures = 0;

  /// Longest a phone waits for the server to pick up. A server that is off
  /// often gives no refusal at all, only silence.
  static const connectTimeout = Duration(seconds: 8);

  /// Set at startup. Unset (tests), a failure never claims the phone is
  /// offline.
  static Future<bool> Function()? isOnline;

  void answered() => problem.value = null;

  void failed(ServiceProblem found) {
    failures++;
    lastProblem = found;
    problem.value = found;
  }

  /// A request that got no answer: works out whose side it is on.
  Future<void> noAnswer() async {
    final online = await (isOnline?.call() ?? Future.value(true));
    failed(online ? ServiceProblem.unreachable : ServiceProblem.offline);
  }

  @visibleForTesting
  void reset() {
    failures = 0;
    lastProblem = null;
    problem.value = null;
  }
}

/// Why [error] means CivicVoice didn't answer, or null when it did, with a
/// refusal or something that could not be read.
ServiceProblem? serviceProblemOf(Object error) => switch (error) {
  ApiException(statusCode: 0 || 408) => _silent,
  ApiException(statusCode: >= 500, code: null) => ServiceProblem.unavailable,
  TimeoutException() || SocketException() || ClientException() => _silent,
  FirebaseAuthException(code: 'network-request-failed') => _silent,
  _ => null,
};

ServiceProblem get _silent =>
    ServiceReach.instance.problem.value == ServiceProblem.offline
    ? ServiceProblem.offline
    : ServiceProblem.unreachable;

/// Whether the phone can look up a public name. Any other result than a quick
/// "no such host" counts as online, so a slow network is not called offline.
Future<bool> phoneIsOnline() async {
  try {
    await InternetAddress.lookup(
      'firebase.googleapis.com',
    ).timeout(const Duration(milliseconds: 1500));
  } on SocketException {
    return false;
  } catch (_) {}
  return true;
}

/// Gives up on connecting after [ServiceReach.connectTimeout], for every
/// request the app makes. Slow answers still get their full time.
class ConnectTimeoutOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) =>
      super.createHttpClient(context)
        ..connectionTimeout = ServiceReach.connectTimeout;
}
