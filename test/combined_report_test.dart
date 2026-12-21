import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/services/duplicate_check_memory.dart';
import 'package:civic_voice/models/report_status.dart';
import 'package:flutter_test/flutter_test.dart';

CivicReport _report({String? duplicateOfId, CombinedOriginal? original}) =>
    CivicReport(
      id: 'mine',
      title: 'Blocked drain',
      location: 'Osu',
      timeLabel: 'Today',
      status: ReportStatus.rejected,
      duplicateOfId: duplicateOfId,
      combinedInto: original,
    );

void main() {
  test('a combined report reads "Combined", never "Rejected"', () {
    expect(_report().statusLabel, 'Rejected');
    expect(_report(duplicateOfId: 'cmorig').statusLabel, 'Combined');
  });

  test('the original carries only reference, status and progress', () {
    final original = CombinedOriginal.fromApi({
      'id': 'cmorig',
      'publicReference': 'CV-ORIG',
      'status': 'IN_PROGRESS',
      'progressPercent': 40,
      'citizen': {'fullName': 'Ama', 'phone': '+233200000001'},
    })!;
    expect(original.referenceNumber, 'CV-ORIG');
    expect(original.status, ReportStatus.inProgress);
    expect(original.progressPercent, 40);
    expect(original.toMap().toString(), isNot(contains('Ama')));
    expect(CombinedOriginal.fromApi({'id': 'x'}), isNull);
    expect(
      CombinedOriginal.fromApi({
        'id': 'x',
        'publicReference': 'CV-X',
        'status': 'NOT_A_STATUS',
      }),
      isNull,
    );
    // Survives the offline cache.
    final cached = CivicReport.fromMap(
      _report(duplicateOfId: 'cmorig', original: original).toMap(),
    );
    expect(cached.combinedInto?.referenceNumber, 'CV-ORIG');
    expect(cached.statusLabel, 'Combined');
  });

  test('shown ids go only with the same draft', () {
    const draft = ReportDraft(
      title: 'Blocked drain',
      description: 'Water standing',
      category: 'Sanitation',
      location: 'Osu',
      community: '',
      latitude: 5.6,
      longitude: -0.2,
    );
    rememberShown('acct', draft, ['a', 'b', 'c', 'd', 'e', 'f']);
    expect(shownDuplicateIds('acct', draft), ['a', 'b', 'c', 'd', 'e']);
    expect(shownDuplicateIds('acct', draft.copyWith(latitude: 5.7)), isEmpty);
    expect(shownDuplicateIds('other', draft), isEmpty);
    forgetShown('acct');
    expect(shownDuplicateIds('acct', draft), isEmpty);
  });
}
