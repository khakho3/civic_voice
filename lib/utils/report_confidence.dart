import '../features/municipal/models/incoming_report.dart';

enum ConfidenceTone { low, moderate, high }

/// The automatic checks on a report, in the same words on every screen and on
/// the web.
class ConfidenceSummary {
  const ConfidenceSummary._({
    required this.tone,
    required this.label,
    required this.phone,
    required this.photo,
    required this.people,
  });

  /// Null when no score was recorded.
  static ConfidenceSummary? of(ReportConfidence? confidence) {
    final score = confidence?.score;
    if (confidence == null || score == null) return null;
    final tone = score < 40
        ? ConfidenceTone.low
        : score < 70
        ? ConfidenceTone.moderate
        : ConfidenceTone.high;
    final word = switch (tone) {
      ConfidenceTone.low => 'Low',
      ConfidenceTone.moderate => 'Moderate',
      ConfidenceTone.high => 'High',
    };
    final people = confidence.seconderCount ?? 0;
    return ConfidenceSummary._(
      tone: tone,
      label: '$word confidence · $score/95',
      phone:
          'Phone to pin: ${_distance(confidence.liveGpsDistanceMeters, 'no location')}',
      photo:
          'Photo to pin: ${_distance(confidence.photoExifDistanceMeters, 'no location in the photo')}',
      people: people > 0
          ? 'Confirmed by $people ${people == 1 ? 'person' : 'people'} nearby'
          : 'Not confirmed by anyone nearby yet',
    );
  }

  final ConfidenceTone tone;
  final String label;
  final String phone;
  final String photo;
  final String people;

  static const info =
      'The score adds up checks on the photos, the phone\'s location, the citizen\'s standing and nearby people who confirmed the issue. It stops at 95 because no automatic check is certain.';

  static String _distance(double? meters, String missing) =>
      meters == null || !meters.isFinite
      ? missing
      : meters < 1000
      ? '${meters.round()} m'
      : '${(meters / 1000).toStringAsFixed(1)} km';
}
