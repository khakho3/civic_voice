import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/gideon.dart';
import '../models/report_category.dart';
import 'api_client.dart';
import 'screen_hold.dart';

typedef CategorySuggester =
    Future<ReportCategory?> Function(String title, String description);

/// Asks the API what Gideon, the AI helper, says. The app never talks to the
/// AI itself. Every answer is optional: null means show nothing, or keep what
/// the automatic rules said.
class GideonService {
  GideonService({
    Future<String?> Function()? token,
    Future<Object?> Function(String token, String title, String description)?
    category,
    Future<Object?> Function(String token, String reportId)? note,
    Future<Object?> Function(String token)? summary,
    this.wait = const Duration(seconds: 4),
  }) : _token =
           token ??
           (() async => FirebaseAuth.instance.currentUser?.getIdToken()),
       _category =
           category ??
           ((token, title, description) =>
               ApiClient.instance.reportCategorySuggestion(
                 idToken: token,
                 title: title,
                 description: description,
               )),
       _note =
           note ??
           ((token, id) => ApiClient.instance.gideonNote(id, idToken: token)),
       _summary =
           summary ??
           ((token) => ApiClient.instance.gideonSummary(idToken: token));

  static GideonService instance = GideonService();

  @visibleForTesting
  static void reset() => instance = GideonService();

  final Future<String?> Function() _token;
  final Future<Object?> Function(String, String, String) _category;
  final Future<Object?> Function(String, String) _note;
  final Future<Object?> Function(String) _summary;

  /// The longest a person waits for a category.
  final Duration wait;

  Future<Object?> _ask(Future<Object?> Function(String token) request) async {
    try {
      final token = await _token();
      return token == null ? null : await request(token);
    } on ScreenBusy {
      rethrow;
    } catch (_) {
      return null;
    }
  }

  Future<ReportCategory?> suggestCategory(
    String title,
    String description,
  ) async {
    final answer = await _ask(
      (token) => _category(token, title, description),
    ).timeout(wait, onTimeout: () => null);
    if (answer is! Map || answer['source'] != 'GIDEON') return null;
    return ReportCategory.values
        .where((value) => value.label == answer['category'])
        .firstOrNull;
  }

  Future<String?> note(String reportId) async =>
      gideonNote(await _ask((token) => _note(token, reportId)));

  Future<GideonSummary?> summary() async =>
      GideonSummary.parse(await _ask(_summary));
}
