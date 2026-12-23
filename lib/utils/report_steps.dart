import '../models/report_status.dart';
import 'civic_date.dart';

/// One stage in a report's Progress card.
class ReportStep {
  const ReportStep({
    required this.status,
    required this.label,
    required this.time,
    required this.reached,
    required this.current,
    this.note,
  });

  final ReportStatus status;
  final String label;
  final String time;
  final bool reached;
  final bool current;
  final String? note;
}

const _stages = [
  ReportStatus.submitted,
  ReportStatus.underReview,
  ReportStatus.assigned,
  ReportStatus.inProgress,
  ReportStatus.pendingApproval,
  ReportStatus.resolved,
];

/// The stages of a report, the same for every role and on the web
/// (`src/utils/reportSteps.js`). A stage that has passed without a recorded
/// time says so, and nothing after the current stage is made up. The
/// completion check is left out until the team sends its work in, and a
/// rejected report ends there.
List<ReportStep> reportSteps({
  required ReportStatus status,
  Map<ReportStatus, DateTime?> times = const {},
  String? note,
  String? rejectedLabel,
  DateTime? now,
}) {
  final at = _stages.indexOf(status);
  final shown = status == ReportStatus.rejected
      ? [
          ..._stages.where((stage) => times[stage] != null),
          ReportStatus.rejected,
        ]
      : _stages.where(
          (stage) =>
              stage != ReportStatus.pendingApproval ||
              status == stage ||
              (status == ReportStatus.resolved && times[stage] != null),
        );
  return [
    for (final stage in shown)
      () {
        final reached =
            status == ReportStatus.rejected || _stages.indexOf(stage) <= at;
        final time = times[stage];
        return ReportStep(
          status: stage,
          label: stage == ReportStatus.rejected
              ? rejectedLabel ?? stage.label
              : stage.label,
          reached: reached,
          current: stage == status,
          note: stage == status && (note?.trim().isNotEmpty ?? false)
              ? note!.trim()
              : null,
          time: !reached
              ? 'Not yet'
              : time == null
              ? 'Time not recorded'
              : formatCivicMoment(time, now: now),
        );
      }(),
  ];
}

/// "today 10:42" or "11 Dec 17:20", for a moment inside a phrase.
String civicMomentWord(DateTime at, {DateTime? now}) {
  final text = formatCivicMoment(at, now: now);
  return text.startsWith('Today') || text.startsWith('Yesterday')
      ? text[0].toLowerCase() + text.substring(1)
      : text;
}

/// Photos of finished work: a fixed rule, not a Super Admin setting. The API
/// checks it too.
const int kMinCompletionPhotos = 3;
const int kMaxCompletionPhotos = 5;

/// "2 to 5", or just "2" when both are the same.
String photoRange(int min, int max) => min == max ? '$max' : '$min to $max';

/// "2 of 5 added. 1 more needed."
String photoCountNote(int count, int min, int max) {
  final added = '$count of $max added.';
  if (count < min) return '$added ${min - count} more needed.';
  if (count > max) return '$added Remove ${count - max} to continue.';
  return added;
}

/// The server adds every completion's photos to one list. After a send-back
/// only the newest ones show the work being checked now. [lastCount] is how
/// many came with it; completions sent before the API recorded that always
/// had three.
({List<String> current, List<String> earlier}) splitCompletionPhotos(
  List<String> photos,
  int sendBackCount, [
  int? lastCount,
]) {
  final newest = lastCount != null && lastCount > 0 ? lastCount : 3;
  if (sendBackCount <= 0 || photos.length <= newest) {
    return (current: photos, earlier: const []);
  }
  final split = photos.length - newest;
  return (current: photos.sublist(split), earlier: photos.sublist(0, split));
}
