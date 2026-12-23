import 'package:civic_voice/models/report_status.dart';
import 'package:civic_voice/utils/report_steps.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 12, 20, 12);

  test('stages ahead read "Not yet" and a missing time is admitted', () {
    final steps = reportSteps(
      status: ReportStatus.inProgress,
      times: {ReportStatus.submitted: DateTime.utc(2026, 12, 20, 9, 5)},
      note: ' Clearing it. ',
      now: now,
    );
    expect(steps.map((step) => step.label), [
      'Submitted',
      'Under Review',
      'Assigned',
      'In Progress',
      'Awaiting Confirmation',
      'Resolved',
    ]);
    expect(steps.map((step) => step.time), [
      'Today 09:05',
      'Time not recorded',
      'Time not recorded',
      'Time not recorded',
      'Not yet',
      'Not yet',
    ]);
    expect(steps[3].note, 'Clearing it.');
    expect(steps.where((step) => step.current).single, steps[3]);
  });

  test('all six stages always show, whatever was recorded', () {
    for (final status in ReportStatus.values) {
      if (status == ReportStatus.rejected) continue;
      expect(reportSteps(status: status), hasLength(6), reason: status.label);
    }
  });

  test('a rejected report ends there', () {
    final steps = reportSteps(
      status: ReportStatus.rejected,
      times: {ReportStatus.submitted: now},
      rejectedLabel: 'Combined',
      now: now,
    );
    expect(steps.map((step) => step.label), ['Submitted', 'Combined']);
  });

  test('work sent back keeps the newest three photos apart', () {
    final photos = ['a', 'b', 'c', 'd', 'e'];
    expect(splitCompletionPhotos(photos, 0).current, photos);
    final split = splitCompletionPhotos(photos, 1);
    expect(split.earlier, ['a', 'b']);
    expect(split.current, ['c', 'd', 'e']);
  });
}
