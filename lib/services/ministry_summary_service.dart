import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/ministry_summary.dart';
import 'api_client.dart';
import 'screen_hold.dart';

/// Reads the Ministry's summary. Null means show nothing.
class MinistrySummaryService {
  MinistrySummaryService({Future<Object?> Function()? read})
    : _read = read ?? _fromApi;

  static MinistrySummaryService instance = MinistrySummaryService();

  @visibleForTesting
  static void reset() => instance = MinistrySummaryService();

  final Future<Object?> Function() _read;

  static Future<Object?> _fromApi() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    return token == null
        ? null
        : ApiClient.instance.ministrySummary(idToken: token);
  }

  Future<MinistrySummary?> latest() async {
    try {
      return MinistrySummary.parse(await _read());
    } on ScreenBusy {
      rethrow;
    } catch (_) {
      return null;
    }
  }
}
