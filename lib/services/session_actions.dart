import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';

import 'startup_connection.dart';
import 'app_cache_service.dart';
import 'auth_transitions.dart';
import 'idle_session_timer.dart';
import 'live_updates.dart';
import '../widgets/signing_out_view.dart';
import 'api_client.dart';
import 'mock_auth_service.dart';
import 'session_data_service.dart';

/// Mirrors `AppRoutes.login` in main.dart — the same duplication every
/// screen's own `routeName` constant already uses, so this file doesn't
/// need to import main.dart (which imports every screen, including the
/// ones that call [signOut]) just for one route string.
const String _loginRoute = '/login';

/// Ends the current session and returns to Login. Shared by every module's
/// Log Out action and Citizen's bottom-nav Profile tab route so both get
/// the exact same teardown (idle timer, Firebase, MockAuthService,
/// keepSignedIn) instead of two copies drifting apart.
Future<void> signOut(BuildContext context) async {
  if (!context.mounted) return _signOutSession();
  return signOutFrom(Navigator.of(context));
}

/// [signOut] for a caller that holds the navigator instead of a screen.
///
/// Every account screen is replaced before the records are cleared. A screen
/// left in place reads cleared records as a failed load and flashes an error.
/// A device that's already had an account signed in on it goes to Login, never
/// back through the onboarding carousel.
///
/// [keepDrafts] is for a sign-out the person didn't ask for (the idle timer):
/// a half-written report waits for the same account to sign in again.
Future<void> signOutFrom(
  NavigatorState navigator, {
  bool keepDrafts = false,
}) async {
  final closing = keepDrafts ? endSession() : _signOutSession();
  final cover = SigningOutView.route();
  navigator.pushAndRemoveUntil(cover, (_) => false);
  try {
    await closing;
  } finally {
    // Unless something else has already taken its place.
    if (navigator.mounted && cover.isActive) {
      navigator.pushNamedAndRemoveUntil(_loginRoute, (_) => false);
    }
  }
}

Future<void> endSession() => AuthTransitions.instance.close(_performEndSession);

/// A sign-out the person made: unsent drafts leave the phone too. Other ways a
/// session ends keep them for the same account.
Future<void> _signOutSession() {
  unawaited(AppCacheService.instance.removeAllReportDrafts());
  return endSession();
}

/// Called before an unsuccessful pipeline releases its exclusive ownership.
Future<void> clearFailedAuthTransition(AuthTransitionLease lease) async {
  final transitions = AuthTransitions.instance;
  if (!transitions.owns(lease) ||
      transitions.isClosing ||
      lease.cleanupUid == null) {
    return;
  }
  if (Firebase.apps.isEmpty) {
    if (AppCacheService.instance.activeAccountId != lease.cleanupUid) return;
  } else {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null && uid != lease.cleanupUid) return;
  }
  try {
    if (lease.endSdkOnFailure) {
      await _performEndSession();
    } else if (AppCacheService.instance.activeAccountId == lease.cleanupUid) {
      // Reusing a Guest must not destroy its only credential when local
      // publication fails. Its persisted UID-owned drafts remain recoverable.
      try {
        await MockAuthService().clearUser();
      } finally {
        SessionDataService.clear();
      }
    }
  } finally {
    lease.cleanedOwned = true;
  }
}

/// The longest "Signing out" waits for the server. A request already sent
/// carries on by itself after this.
const _tellServerLimit = Duration(seconds: 5);

/// Records the sign-out and stops push messages to this device.
Future<void> _tellServer() async {
  final idToken = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (idToken == null) return;
  try {
    await ApiClient.instance.reportSignOut(idToken: idToken);
  } catch (_) {
    // An unavailable audit service must never prevent local logout.
  }
  final pushToken = await FirebaseMessaging.instance.getToken();
  if (pushToken == null) return;
  await ApiClient.instance.unregisterPushToken(
    idToken: idToken,
    token: pushToken,
  );
}

Future<void> _performEndSession() async {
  // First, so nothing more is heard for this account.
  LiveUpdates.instance.stop();
  // Signed out: the "can't reach CivicVoice" banner no longer applies.
  StartupConnection.instance.markReached();
  try {
    await AppCacheService.instance.setKeepSignedIn(false);
  } catch (_) {
    // Preference storage failure must not prevent local account teardown.
  }
  IdleSessionTimer.instance.cancel();
  if (Firebase.apps.isNotEmpty) {
    try {
      await _tellServer().timeout(_tellServerLimit);
    } catch (_) {
      // Logout must still complete when the device is offline.
    }
    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {
      // Local teardown must not be blocked by a platform sign-out failure.
    }
  }
  try {
    await MockAuthService().clearUser();
  } finally {
    SessionDataService.clear();
  }
}
