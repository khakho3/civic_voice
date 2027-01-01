import 'dart:async';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/models/posting_rules.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/features/citizen/screens/review_report_screen.dart';
import 'package:civic_voice/features/citizen/services/report_duplicates_service.dart';
import 'package:civic_voice/features/citizen/services/report_flag_service.dart';
import 'package:civic_voice/features/citizen/widgets/report_duplicates_sheet.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> candidate({
  bool own = false,
  bool seconded = false,
  bool eligible = true,
  String status = 'SUBMITTED',
}) => {
  'id': 'report-1',
  'publicReference': 'CV-2026-000001',
  'title': 'Blocked drain',
  'category': 'Sanitation',
  'latitude': 5.8,
  'longitude': -0.1,
  'distanceMeters': 34,
  'status': status,
  'ownedByMe': own,
  'secondedByMe': seconded,
  'canSecond': eligible,
};
const draft = ReportDraft(
  title: 'Blocked drain',
  description: 'Overflowing drain',
  category: 'Sanitation',
  location: 'Issue pin away from my home',
  community: 'Test',
  latitude: 5.8,
  longitude: -0.1,
  photoPaths: ['one.jpg', 'two.jpg'],
  photoIsFromCamera: [true, false],
);

ReportDuplicatesService service(
  Future<List<Map<String, dynamic>>> Function(String, Map<String, dynamic>)
  request,
) => ReportDuplicatesService(
  account: () => 'alice',
  token: () async => 'token',
  request: request,
);

Future<void> continueToReview(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Continue'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Continue'));
  await tester.pump();
}

void main() {
  test(
    'discovery sends only issue pin and context, never presence or private draft fields',
    () async {
      final rows = await service((token, issue) async {
        expect(token, 'token');
        expect(issue, {
          'title': draft.title,
          'description': draft.description,
          'category': draft.category,
          'latitude': 5.8,
          'longitude': -0.1,
        });
        return [candidate()];
      }).suggest(draft);
      expect(rows.single.canSecond, isTrue);
    },
  );
  test('late discovery after account switch is rejected', () async {
    String? owner = 'alice';
    final response = Completer<List<Map<String, dynamic>>>();
    final sent = Completer<void>();
    final subject = ReportDuplicatesService(
      account: () => owner,
      token: () async => 'token',
      request: (_, _) {
        sent.complete();
        return response.future;
      },
    );
    final result = subject.suggest(draft);
    await sent.future;
    owner = 'bob';
    response.complete([candidate()]);
    await expectLater(result, throwsA(isA<ApiException>()));
  });
  test('sends how exact the pin is, when the phone said', () async {
    final sent = <Map<String, dynamic>>[];
    final subject = ReportDuplicatesService(
      account: () => 'alice',
      token: () async => 'token',
      request: (_, issue) async {
        sent.add(issue);
        return [];
      },
    );
    await subject.suggest(draft, accuracy: 12.5);
    await subject.suggest(draft);
    expect(sent.first['accuracy'], 12.5);
    expect(sent.last.containsKey('accuracy'), isFalse);
  });
  for (final mutation in <String, Object?>{
    'canSecond': 'yes',
    'latitude': double.nan,
    'distanceMeters': 201,
    'status': 'RESOLVED',
    'publicReference': '',
  }.entries) {
    test(
      'malformed ${mutation.key} candidate never becomes a confirmation option',
      () async {
        await expectLater(
          service(
            (_, _) async => [
              {...candidate(), mutation.key: mutation.value},
            ],
          ).suggest(draft),
          throwsA(anything),
        );
      },
    );
  }
  test(
    'API #20: matches up to 200 m and recently fixed reports are kept, rejected ones never',
    () {
      final far = ReportDuplicateCandidate.fromApi({
        ...candidate(),
        'distanceMeters': 180,
      });
      expect(far.report.distanceMeters, 180);
      final fixed = ReportDuplicateCandidate.fromApi({
        ...candidate(status: 'RESOLVED', eligible: false),
        'resolvedAt': '2026-12-12T09:00:00.000Z',
      });
      expect(fixed.resolvedAt, DateTime.utc(2026, 12, 12, 9).toLocal());
      expect(fixed.canSecond, isFalse);
      expect(
        () => ReportDuplicateCandidate.fromApi(
          candidate(status: 'REJECTED', eligible: false),
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'own, already-seconded and work-started reports cannot claim eligibility',
    () {
      for (final raw in [
        candidate(own: true),
        candidate(seconded: true),
        candidate(status: 'IN_PROGRESS'),
      ]) {
        expect(
          () => ReportDuplicateCandidate.fromApi(raw),
          throwsFormatException,
        );
      }
    },
  );
  test('duplicated DTO identities are rejected', () async {
    await expectLater(
      service((_, _) async => [candidate(), candidate()]).suggest(draft),
      throwsFormatException,
    );
  });

  for (final lookupFails in [false, true]) {
    testWidgets(
      'no-match/failure ($lookupFails) continues once to the last step with the saved pin',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await AppCacheService.instance.initialize(accountId: 'alice');
        await AppCacheService.instance.saveReportDraft(draft);
        var calls = 0;
        final response = Completer<List<Map<String, dynamic>>>();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: CreateReportScreen(
              resumeAt: ReportDraftStep.details,
              duplicates: service((_, _) {
                calls++;
                return response.future;
              }),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await continueToReview(tester);
        // Tapping the disabled action again cannot run another advisory request.
        await tester.tap(find.bySemanticsLabel('Checking similar reports'));
        await tester.pump();
        expect(calls, 1);
        if (lookupFails) {
          response.completeError(StateError('offline'));
        } else {
          response.complete([]);
        }
        await tester.pumpAndSettle();
        expect(find.byType(ReviewReportScreen), findsOneWidget);
        expect(
          tester
              .widget<ReviewReportScreen>(find.byType(ReviewReportScreen))
              .reportLatitude,
          5.8,
        );
        expect(AppCacheService.instance.reportDraft!.title, draft.title);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'editing during discovery discards stale matches instead of advancing',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      await AppCacheService.instance.initialize(accountId: 'alice');
      await AppCacheService.instance.saveReportDraft(draft);
      final response = Completer<List<Map<String, dynamic>>>();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: CreateReportScreen(
            resumeAt: ReportDraftStep.details,
            duplicates: service((_, _) => response.future),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await continueToReview(tester);
      await tester.enterText(find.byType(TextField).first, 'Another issue');
      response.complete([candidate()]);
      await tester.pumpAndSettle();
      expect(find.byType(ReviewReportScreen), findsNothing);
      expect(find.byType(ReportDuplicatesSheet), findsNothing);
      expect(find.text('Another issue'), findsOneWidget);
      expect(
        find.text(
          'Report details changed. Continue again to check the updated issue.',
        ),
        findsOneWidget,
      );
    },
  );

  for (final second in [false, true]) {
    testWidgets(
      'Create match decision second=$second preserves the correct draft lifecycle',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        await AppCacheService.instance.initialize(accountId: 'alice');
        await AppCacheService.instance.saveReportDraft(draft);
        var confirms = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: CreateReportScreen(
              resumeAt: ReportDraftStep.details,
              duplicates: service((_, _) async => [candidate()]),
              confirmDuplicate: (_) async {
                confirms++;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        await continueToReview(tester);
        await tester.pumpAndSettle();
        expect(find.byType(ReportDuplicatesSheet), findsOneWidget);
        expect(find.byType(ReviewReportScreen), findsNothing);
        if (second) {
          await tester.tap(find.text('Same issue'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 300));
          await tester.tap(find.text('Confirm'));
        } else {
          await tester.tap(find.text('Mine is a different issue'));
        }
        await tester.pumpAndSettle();
        // Clearing a draft deletes its photo files for real.
        for (var i = 0; i < 6; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
          await tester.pumpAndSettle();
        }
        expect(confirms, second ? 1 : 0);
        expect(
          find.byType(ReviewReportScreen),
          second ? findsNothing : findsOneWidget,
        );
        expect(
          AppCacheService.instance.reportDraft?.title,
          second ? isNull : draft.title,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }

  Future<void> openSheet(
    WidgetTester tester,
    List<Map<String, dynamic>> rows,
    Future<void> Function() confirm, {
    ValueChanged<DuplicateDecision?>? result,
    FlagReport? flag,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                final decision = await showModalBottomSheet<DuplicateDecision>(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) => ReportDuplicatesSheet(
                    candidates: rows
                        .map(ReportDuplicateCandidate.fromApi)
                        .toList(),
                    confirm: (_) => confirm(),
                    flag: flag ?? (_, _) async => fail('must not flag'),
                  ),
                );
                result?.call(decision);
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'ineligible cards explain why; distinct choice needs no confirmation request',
    (tester) async {
      DuplicateDecision? result;
      await openSheet(
        tester,
        [candidate(seconded: true, eligible: false)],
        () async => fail('must not confirm'),
        result: (value) => result = value,
      );
      expect(find.text('You already confirmed this.'), findsOneWidget);
      expect(find.text('Same issue'), findsNothing);
      await tester.tap(find.text('Mine is a different issue'));
      await tester.pumpAndSettle();
      expect(result!.choice, DuplicateChoice.different);
    },
  );
  testWidgets(
    'explicit confirmation is single-flight and returns seconded, not a new report',
    (tester) async {
      var calls = 0;
      DuplicateDecision? result;
      final response = Completer<void>();
      await openSheet(tester, [candidate()], () {
        calls++;
        return response.future;
      }, result: (value) => result = value);
      await tester.tap(find.text('Same issue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, 0);
      await tester.tap(find.text('Confirm'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(calls, 1);
      expect(result, isNull);
      expect(
        tester
            .widget<FilledButton>(
              find.ancestor(
                of: find.text('Same issue'),
                matching: find.byType(FilledButton),
              ),
            )
            .onPressed,
        isNull,
      );
      response.complete();
      await tester.pumpAndSettle();
      expect(result!.choice, DuplicateChoice.seconded);
      expect(result!.candidate!.report.id, 'report-1');
    },
  );
  testWidgets(
    'uncertain confirmation offers no blind repeat and keeps the draft route',
    (tester) async {
      await openSheet(tester, [
        candidate(),
      ], () async => throw StateError('connection lost'));
      await tester.tap(find.text('Same issue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(find.textContaining('could not verify whether'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.ancestor(
                of: find.text('Same issue'),
                matching: find.byType(FilledButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.scrollUntilVisible(
        find.text('Back to my draft'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Back to my draft'), findsOneWidget);
    },
  );

  testWidgets('a flagged match leaves the list, and the report goes on', (
    tester,
  ) async {
    DuplicateDecision? result;
    final sent = <(String, FlagReason)>[];
    await openSheet(
      tester,
      [candidate()],
      () async => fail('must not confirm'),
      result: (value) => result = value,
      flag: (id, reason) async => sent.add((id, reason)),
    );
    await tester.tap(find.text('Flag'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Spam or not a real problem'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(sent, [('report-1', FlagReason.spam)]);
    expect(find.text(flaggedThanks), findsOneWidget);
    expect(find.text('Blocked drain'), findsNothing);
    expect(find.text('Nothing similar nearby'), findsOneWidget);
    await tester.tap(find.text('Continue with my report'));
    await tester.pumpAndSettle();
    expect(result!.choice, DuplicateChoice.different);
  });

  testWidgets('nobody can flag their own report', (tester) async {
    await openSheet(tester, [
      candidate(own: true, eligible: false),
    ], () async {});
    expect(find.text('View my report'), findsOneWidget);
    expect(find.text('Flag'), findsNothing);
  });
}
