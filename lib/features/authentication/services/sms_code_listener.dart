import 'package:flutter/foundation.dart';
import 'package:smart_auth/smart_auth.dart';

/// Verification codes are six digits (Franz, Dec 20). Speso makes the code.
const int otpLength = 6;
final RegExp otpPattern = RegExp(r'^\d{6}$');

/// Waits for the verification SMS and returns its code, or null where the
/// platform can't read it, the person declines, or the wait is cancelled.
/// Typing the code always works too.
typedef SmsCodeListener = Future<String?> Function();

/// Built with `--dart-define=OTP_SMS_RETRIEVER=true` once the API's
/// ANDROID_SMS_HASH holds this build's app hash (see RUNBOOK). Without it the
/// app uses Android's SMS User Consent prompt, which needs no hash.
const bool _useRetriever = bool.fromEnvironment('OTP_SMS_RETRIEVER');
const String _codeMatcher = r'\b\d{6}\b';

/// Android only. iOS offers the code above the keyboard by itself through
/// the field's one-time-code autofill hint.
Future<String?> listenForSmsCode() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  final auth = SmartAuth.instance;
  if (kDebugMode && _useRetriever) {
    final signature = await auth.getAppSignature();
    debugPrint('CivicVoice SMS Retriever app hash: ${signature.data}');
  }
  final result = _useRetriever
      ? await auth.getSmsWithRetrieverApi(matcher: _codeMatcher)
      : await auth.getSmsWithUserConsentApi(matcher: _codeMatcher);
  final code = result.data?.code;
  return code != null && otpPattern.hasMatch(code) ? code : null;
}

/// Stops a pending wait, for example when the screen closes.
Future<void> stopListeningForSmsCode() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final auth = SmartAuth.instance;
  await (_useRetriever
      ? auth.removeSmsRetrieverApiListener()
      : auth.removeUserConsentApiListener());
}
