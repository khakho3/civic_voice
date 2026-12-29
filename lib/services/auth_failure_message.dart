import 'dart:async';
import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'api_client.dart';

/// Safe auth feedback; a transport failure does not establish device offline.
String authFailureMessage(
  Object error, {
  String fallback = 'The request could not be completed. Please try again.',
}) {
  if (codeRefusal(error) case final refusal?) return refusal.message;
  if (error is SocketException ||
      error is TimeoutException ||
      error is FirebaseAuthException &&
          error.code == 'network-request-failed' ||
      error is ApiException &&
          (error.statusCode == 0 || error.statusCode == 408)) {
    return 'Could not reach CivicVoice. Check your connection or try again shortly.';
  }
  if (error is ApiException && error.statusCode == 429 ||
      error is FirebaseAuthException && error.code == 'too-many-requests') {
    return 'Too many attempts. Please wait before trying again.';
  }
  if (error is ApiException && error.code == 'HUMAN_CHECK_REQUIRED') {
    return error.message;
  }
  if (error is ApiException &&
      (error.statusCode == 401 || error.statusCode == 403)) {
    return 'This request could not be authorized. Sign in again or request a new code.';
  }
  if (error is ApiException && error.code == 'SIGNUPS_PAUSED') {
    return error.message;
  }
  if (error is ApiException && error.statusCode >= 500) {
    return 'The service is unavailable. Please try again shortly.';
  }
  return fallback;
}

enum AuthFailureTone { error, warning }

/// The alert for a refused code request. Same titles, words and tones as the
/// web app's `ReviewAlert` (rule 12).
typedef AuthFailureNotice = ({
  String title,
  String message,
  AuthFailureTone tone,
});

/// The API's own reason for not sending a code (a daily limit, or codes turned
/// off), or null for any other failure.
AuthFailureNotice? codeRefusal(Object error) {
  if (error is! ApiException) return null;
  final title = codeRefusalTitles[error.code];
  if (title == null) return null;
  return (title: title, message: error.message, tone: AuthFailureTone.warning);
}

AuthFailureNotice codeRequestFailure(Object error) {
  if (codeRefusal(error) case final refusal?) return refusal;
  if (error is ApiException && error.code == 'HUMAN_CHECK_REQUIRED') {
    return (
      title: 'Recovery Error',
      message: error.message,
      tone: AuthFailureTone.error,
    );
  }
  if (error is ApiException && error.code == 'PHONE_NOT_OWN') {
    return (
      title: 'Check Your Number',
      message: error.message,
      tone: AuthFailureTone.error,
    );
  }
  if (error is ApiException) {
    final status = error.statusCode;
    if (status == 429) {
      return (
        title: 'Please Wait',
        message: 'Too many attempts. Please wait before trying again.',
        tone: AuthFailureTone.warning,
      );
    }
    if (status == 401) {
      return (
        title: 'Session Expired',
        message:
            'This request is no longer authorized. Sign in again or request a new code.',
        tone: AuthFailureTone.warning,
      );
    }
    if (status == 403) {
      return (
        title: 'Account Unavailable',
        message:
            'This account cannot complete this action. Contact your administrator.',
        tone: AuthFailureTone.error,
      );
    }
    if (status != 0 && status != 408 && status < 500) {
      return (
        title: 'Recovery Error',
        message: 'Something went wrong. Please try again.',
        tone: AuthFailureTone.error,
      );
    }
  }
  return (
    title: 'Service Unavailable',
    message: 'Could not reach the service. Please try again shortly.',
    tone: AuthFailureTone.error,
  );
}
