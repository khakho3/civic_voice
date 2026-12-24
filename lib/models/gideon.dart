/// Reads what Gideon, the AI helper, wrote. Anything that isn't what the API
/// promises counts as nothing, so a page shows it or leaves it out and never
/// waits for it.
library;

import '../utils/report_steps.dart';

String? _text(Object? value, int max) {
  if (value is! String || value.length > max) return null;
  final text = value.trim();
  return text.isEmpty ? null : text;
}

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value)?.toLocal() : null;

/// The officer's note on a report, or null.
String? gideonNote(Object? data) {
  final note = data is Map ? data['note'] : null;
  return note is Map && _date(note['createdAt']) != null
      ? _text(note['text'], 400)
      : null;
}

/// The Ministry's latest morning summary.
class GideonSummary {
  const GideonSummary({
    required this.summary,
    required this.focus,
    required this.days,
    required this.createdAt,
  });

  final String summary;

  /// One to three things to look at first.
  final List<String> focus;
  final int days;
  final DateTime createdAt;

  String scope({DateTime? now}) {
    final at = civicMomentWord(createdAt, now: now);
    return 'Whole country, last $days days · '
        '${at[0].toUpperCase()}${at.substring(1)}';
  }

  static GideonSummary? parse(Object? data) {
    final raw = data is Map ? data['summary'] : null;
    if (raw is! Map) return null;
    final summary = _text(raw['summary'], 1000), at = _date(raw['createdAt']);
    final list = raw['focus'], days = raw['days'];
    if (summary == null || at == null || list is! List || days is! int) {
      return null;
    }
    final focus = [for (final item in list) ?_text(item, 400)];
    if (focus.isEmpty || focus.length > 3 || focus.length != list.length) {
      return null;
    }
    return GideonSummary(
      summary: summary,
      focus: focus,
      days: days,
      createdAt: at,
    );
  }
}

/// This month's use, for Super Admins.
class GideonUsage {
  const GideonUsage({
    required this.state,
    required this.calls,
    required this.spentUsd,
    required this.capUsd,
  });

  static const _labels = {
    'on': 'On',
    'off': 'Off',
    'not-set-up': 'Not set up yet',
    'limit': 'Paused until next month',
  };

  final String state;
  final int calls;
  final double spentUsd, capUsd;

  String get label => _labels[state]!;
  double get share => (spentUsd / capUsd).clamp(0, 1).toDouble();
  bool get warn => state == 'limit' || spentUsd / capUsd >= 0.8;
  String get detail {
    final count = '$calls'.replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+$)'),
      (_) => ',',
    );
    return '\$${spentUsd.toStringAsFixed(2)} of '
        '\$${capUsd.toStringAsFixed(2)} this month · '
        '$count ${calls == 1 ? 'request' : 'requests'}';
  }

  static GideonUsage? parse(Object? raw) {
    if (raw is! Map || !_labels.containsKey(raw['state'])) return null;
    final calls = raw['calls'], spent = raw['spentUsd'], cap = raw['capUsd'];
    if (calls is! int ||
        calls < 0 ||
        spent is! num ||
        !spent.isFinite ||
        spent < 0 ||
        cap is! num ||
        !cap.isFinite ||
        cap <= 0) {
      return null;
    }
    return GideonUsage(
      state: raw['state'] as String,
      calls: calls,
      spentUsd: spent.toDouble(),
      capUsd: cap.toDouble(),
    );
  }
}
