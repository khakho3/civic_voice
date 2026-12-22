import 'dart:convert';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_settings_data.dart';
import 'package:civic_voice/features/admin/services/admin_system_settings_directory.dart';
import 'package:civic_voice/features/citizen/models/report_draft.dart';
import 'package:civic_voice/features/citizen/screens/create_report_screen.dart';
import 'package:civic_voice/features/citizen/screens/review_report_screen.dart';
import 'package:civic_voice/features/citizen/services/report_duplicates_service.dart';
import 'package:civic_voice/features/citizen/widgets/report_duplicates_sheet.dart';
import 'package:civic_voice/features/citizen/widgets/reports_paused_notice.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _settings = {
  'sessionTimeout': '30 minutes',
  'auditLogging': true,
  'allowNewAccountCreation': true,
  'maintenanceMode': false,
  'maintenanceMessage': null,
};

const _draft = ReportDraft(
  title: 'Blocked drain',
  description: 'Overflowing drain',
  category: 'Sanitation',
  location: 'Issue pin',
  community: 'Test',
  latitude: 5.8,
  longitude: -0.1,
  photoPaths: ['one.jpg', 'two.jpg'],
  photoIsFromCamera: [true, false],
);

Map<String, dynamic> _candidate() => {
  'id': 'report-1',
  'publicReference': 'CV-2026-000001',
  'title': 'Blocked drain',
  'category': 'Sanitation',
  'latitude': 5.8,
  'longitude': -0.1,
  'distanceMeters': 34,
  'status': 'SUBMITTED',
  'ownedByMe': false,
  'secondedByMe': false,
  'canSecond': true,
};

ReportDuplicatesService _duplicates(List<Map<String, dynamic>> rows) =>
    ReportDuplicatesService(
      account: () => 'alice',
      token: () async => 'token',
      request: (_, _) async => rows,
    );

Future<void> _tapCheck(WidgetTester tester, String label) async {
  await tester.ensureVisible(find.text(label));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label));
  await tester.pumpAndSettle();
}

void main() {
  late MaintenanceStatusService original;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    original = MaintenanceStatusService.instance;
    MaintenanceStatusService.instance = MaintenanceStatusService(
      readStatus: () async => {'maintenanceMode': false},
    );
  });
  tearDown(() => MaintenanceStatusService.instance = original);

  group('ReportIntakeStatus', () {
    test('reads the pause and keeps the message only while paused', () {
      final paused = ReportIntakeStatus.fromJson({
        'reportsPaused': true,
        'reportsPausedMessage': '  Back tomorrow. ',
      })!;
      expect(paused.reportsPaused, isTrue);
      expect(paused.message, 'Back tomorrow.');
      final open = ReportIntakeStatus.fromJson({
        'reportsPaused': false,
        'reportsPausedMessage': 'Old note',
      })!;
      expect(open.message, isNull);
      expect(ReportIntakeStatus.fromJson({'maintenanceMode': false}), isNull);
    });

    test('the public status read fills both maintenance and intake', () async {
      final service = MaintenanceStatusService(
        readStatus: () async => {
          'maintenanceMode': false,
          'reportsPaused': true,
          'reportsPausedMessage': 'Fixing a data issue.',
        },
      );
      await service.refresh();
      expect(service.status.value.maintenanceMode, isFalse);
      expect(service.intake.value.reportsPaused, isTrue);
      expect(service.intake.value.message, 'Fixing a data issue.');
    });

    test(
      'a 503 REPORTS_PAUSED becomes a clear error and pauses the app',
      () async {
        await http.runWithClient(
          () async {
            await expectLater(
              ApiClient.instance.getStatus(),
              throwsA(
                isA<ApiException>()
                    .having((e) => e.statusCode, 'status', 503)
                    .having((e) => e.code, 'code', 'REPORTS_PAUSED')
                    .having(
                      (e) => e.message,
                      'message',
                      'New reports are paused for now. Back soon. Your draft is saved.',
                    ),
              ),
            );
          },
          () => MockClient(
            (_) async => http.Response(
              jsonEncode({
                'error': 'New reports are paused for now.',
                'code': 'REPORTS_PAUSED',
                'reportsPaused': true,
                'reportsPausedMessage': 'Back soon.',
              }),
              503,
            ),
          ),
        );
        final intake = MaintenanceStatusService.instance.intake.value;
        expect(intake.reportsPaused, isTrue);
        expect(intake.message, 'Back soon.');
      },
    );
  });

  group('System Settings pause fields', () {
    test('stay hidden when the API sends none', () {
      final data = SystemSettingsData.fromApi(_settings);
      expect(data.reportsPausedSupported, isFalse);
      expect(data.reportsPaused, isFalse);
    });

    test('are read and sent back with a trimmed message', () async {
      Map<String, dynamic>? sent;
      final directory = AdminSystemSettingsDirectory.forTesting(
        firebaseAvailable: () => true,
        tokenProvider: () async => 'test-token',
        settingsFetcher: (_) async => {
          ..._settings,
          'reportsPaused': false,
          'reportsPausedMessage': null,
        },
        sessionSettingsFetcher: (_) async => {'sessionTimeout': '30 minutes'},
        settingsUpdater: (_, fields) async {
          sent = fields;
          return {..._settings, ...fields};
        },
      );
      await directory.refresh();
      final loaded = directory.settings.value;
      expect(loaded.reportsPausedSupported, isTrue);
      await directory.save(
        loaded.copyWith(
          reportsPaused: true,
          reportsPausedMessage: '  Back tomorrow. ',
        ),
      );
      expect(sent, containsPair('reportsPaused', true));
      expect(sent, containsPair('reportsPausedMessage', 'Back tomorrow.'));
      expect(directory.settings.value.reportsPaused, isTrue);
    });

    test('rejects a malformed pause field', () {
      expect(
        () =>
            SystemSettingsData.fromApi({..._settings, 'reportsPaused': 'yes'}),
        throwsFormatException,
      );
    });
  });

  testWidgets('the notice shows the admin message or a default', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: ReportsPausedNotice(
            status: ReportIntakeStatus(
              reportsPaused: true,
              message: 'Back at 3.',
            ),
          ),
        ),
      ),
    );
    expect(find.text('New reports are paused'), findsOneWidget);
    expect(find.text('Back at 3.'), findsOneWidget);
    expect(find.text('My Reports'), findsNothing);
  });

  testWidgets(
    'while paused the sheet still confirms but blocks a different issue',
    (tester) async {
      DuplicateDecision? result;
      var confirms = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  result = await showModalBottomSheet<DuplicateDecision>(
                    context: context,
                    isScrollControlled: true,
                    builder: (_) => ReportDuplicatesSheet(
                      candidates: [
                        ReportDuplicateCandidate.fromApi(_candidate()),
                      ],
                      confirm: (_) async => confirms++,
                      newReportsPaused: true,
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Mine is a different issue'),
        120,
        scrollable: find.byType(Scrollable).last,
      );
      expect(
        find.textContaining('a different issue has to wait'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.ancestor(
                of: find.text('Mine is a different issue'),
                matching: find.byType(OutlinedButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await tester.scrollUntilVisible(
        find.text('Same issue'),
        -120,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Same issue'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Confirm'));
      await tester.pumpAndSettle();
      expect(confirms, 1);
      expect(result!.choice, DuplicateChoice.seconded);
    },
  );

  testWidgets('while paused with no match, the form stays put and says why', (
    tester,
  ) async {
    await AppCacheService.instance.initialize(accountId: 'alice');
    await AppCacheService.instance.saveReportDraft(_draft);
    MaintenanceStatusService.instance.intake.value = const ReportIntakeStatus(
      reportsPaused: true,
      message: 'Fixing a data issue.',
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: CreateReportScreen(
          resumeAt: ReportDraftStep.details,
          duplicates: _duplicates([]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('New reports are paused'), findsOneWidget);
    expect(find.text('Fixing a data issue.'), findsOneWidget);
    expect(find.text('Continue'), findsNothing);
    await _tapCheck(tester, 'Check for an existing report');
    expect(find.byType(ReviewReportScreen), findsNothing);
    expect(find.textContaining('No open reports match nearby'), findsOneWidget);
    expect(AppCacheService.instance.reportDraft!.title, _draft.title);

    MaintenanceStatusService.instance.intake.value = ReportIntakeStatus.open;
    await tester.pumpAndSettle();
    expect(find.text('New reports are paused'), findsNothing);
    // Let the passing message go.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await _tapCheck(tester, 'Continue');
    expect(find.byType(ReviewReportScreen), findsOneWidget);
  });
}
