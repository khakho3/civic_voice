import '../utils/report_steps.dart';

String? _text(Object? value, int max) {
  if (value is! String || value.length > max) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

/// The Ministry's latest summary, written by the API from report totals.
class MinistrySummary {
  const MinistrySummary({
    required this.summary,
    required this.focus,
    required this.createdAt,
  });

  final String summary;

  /// One to three things to do first.
  final List<String> focus;
  final DateTime createdAt;

  String scope({DateTime? now}) {
    final at = civicMomentWord(createdAt, now: now);
    return 'Whole country · ${at[0].toUpperCase()}${at.substring(1)}';
  }

  /// Null when it isn't what the API promises.
  static MinistrySummary? parse(Object? data) {
    final raw = data is Map ? data['summary'] : null;
    if (raw is! Map) return null;
    final summary = _text(raw['summary'], 1000), date = raw['createdAt'];
    final at = date is String ? DateTime.tryParse(date)?.toLocal() : null;
    final list = raw['focus'];
    if (summary == null || at == null || list is! List) return null;
    final focus = [for (final item in list) ?_text(item, 400)];
    if (focus.isEmpty || focus.length > 3 || focus.length != list.length) {
      return null;
    }
    return MinistrySummary(summary: summary, focus: focus, createdAt: at);
  }
}
