import 'dart:convert';

import '../../../models/report_category.dart';
import 'report_category_rules.dart';

/// Picks a [ReportCategory] from a report's words, for people who haven't
/// picked one. The API owns the words and applies them again when a report is
/// saved, so the app, the web and the server agree. The copy shipped here only
/// bridges a slow or failed read.
class ReportCategoryClassifier {
  const ReportCategoryClassifier._();

  static final _Rules _bundled = _Rules.parse(
    jsonDecode(bundledReportCategoryRules),
  )!;
  static _Rules _rules = _bundled;

  /// Uses the API's rules when they can be read. True when they were.
  static Future<bool> load(Future<Object?> Function() read) async {
    try {
      final rules = _Rules.parse(await read());
      if (rules == null) return false;
      _rules = rules;
      return true;
    } catch (_) {
      return false;
    }
  }

  static void reset() => _rules = _bundled;

  static String _plain(String text) =>
      ' ${text.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), ' ').trim()} ';

  /// Whole words only. The category with the most of them wins, and a tie goes
  /// to the one listed first.
  static ReportCategory classify({
    required String title,
    required String description,
  }) {
    final text = _plain('$title $description');
    var best = _rules.fallback;
    var most = 0;
    for (final (category, words) in _rules.categories) {
      final found = words.where((word) => text.contains(' $word ')).length;
      if (found > most) {
        best = category;
        most = found;
      }
    }
    return best;
  }
}

class _Rules {
  const _Rules(this.fallback, this.categories);

  final ReportCategory fallback;
  final List<(ReportCategory, List<String>)> categories;

  static final _word = RegExp(r'^[a-z0-9]+( [a-z0-9]+)*$');

  static ReportCategory? _category(Object? name) =>
      ReportCategory.values.where((value) => value.label == name).firstOrNull;

  /// Null when any of it can't be used.
  static _Rules? parse(Object? raw) {
    if (raw is! Map || raw['version'] is! int) return null;
    final fallback = _category(raw['fallback']);
    final listed = raw['categories'];
    if (fallback == null || listed is! List || listed.isEmpty) return null;
    final categories = <(ReportCategory, List<String>)>[];
    for (final item in listed) {
      if (item is! Map) return null;
      final category = _category(item['name']), words = item['words'];
      if (category == null ||
          words is! List ||
          words.isEmpty ||
          words.any((word) => word is! String || !_word.hasMatch(word))) {
        return null;
      }
      categories.add((category, words.cast<String>()));
    }
    return _Rules(fallback, categories);
  }
}
