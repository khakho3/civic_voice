import 'package:civic_voice/utils/civic_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'formats dates and audit time in Ghana after an offset crosses midnight',
    () {
      final value = DateTime.parse('2026-11-07T19:05:09-05:00');
      expect(formatCivicDate(value), 'Sun, Nov 8, 2026');
      expect(
        formatCivicTimestamp(value, precise: true),
        'Sun, Nov 8, 2026 · 12:05:09 AM',
      );
      expect(
        formatCivicTimestamp(DateTime.utc(2024, 11, 8, 12, 7)),
        'Fri, Nov 8, 2024 · 12:07 PM',
      );
    },
  );

  test(
    'keeps current-year time compact and leaves missing records unknown',
    () {
      final year = DateTime.now().toUtc().year;
      final midnight = DateTime.utc(year, 11, 8, 0, 5);
      expect(
        formatCivicTimestamp(midnight),
        matches(r'^\w{3}, Nov 8 · 12:05 AM$'),
      );
      expect(formatCivicTimestamp(null), 'Not recorded');
      expect(
        formatCivicTimestamp(null, fallback: 'Time not recorded'),
        'Time not recorded',
      );
    },
  );

  test('a short row time and a waiting age', () {
    final now = DateTime.utc(2026, 12, 22, 9);
    expect(
      formatCivicWhen(DateTime.utc(2026, 12, 22, 7, 5), now: now),
      '07:05',
    );
    expect(
      formatCivicWhen(DateTime.utc(2026, 12, 21, 23), now: now),
      'Yesterday',
    );
    expect(formatCivicWhen(DateTime.utc(2026, 12, 11), now: now), '11 Dec');
    expect(formatCivicAge(DateTime.utc(2026, 12, 21, 23), now: now), 'Today');
    expect(formatCivicAge(DateTime.utc(2026, 12, 21, 8), now: now), '1 day');
    expect(formatCivicAge(DateTime.utc(2026, 12, 19, 8), now: now), '3 days');
  });
}
