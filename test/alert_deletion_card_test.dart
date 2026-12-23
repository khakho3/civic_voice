import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_alert_deletion.dart';
import 'package:civic_voice/features/admin/models/admin_overview.dart';
import 'package:civic_voice/features/admin/screens/admin_alerts_screen.dart';
import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'admin_live_overview_test.dart' show alertFixture;

const failed = {
  'accountId': 'CIT-1',
  'status': 'FAILED',
  'left': 'DATA',
  'attempts': 1,
  'lastAttemptAt': '2026-12-23T02:15:00Z',
  'finishedAt': null,
};

Map<String, dynamic> closed(String status) => {
  ...failed,
  'status': status,
  'left': null,
  'finishedAt': '2026-12-23T09:05:00Z',
};

void main() {
  late Map<String, dynamic>? deletion;
  late bool resolved;
  late int sent;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'alert-deletion');
    deletion = failed;
    resolved = false;
    sent = 0;
  });

  Future<void> open(
    WidgetTester tester, {
    Future<Map<String, dynamic>> Function()? answer,
    Size size = const Size(390, 1500),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final resource = AdminResource<AdminAlertDetail>(
      owner: () => 'fixture-super',
      credential: () async => 'fixture',
      fetch: (_) async => {
        'alert': {
          ...alertFixture(
            state: resolved ? 'RESOLVED' : 'OPEN',
            revision: resolved ? 1 : 0,
          ),
          'severity': 'CRITICAL',
        },
        'actions': [],
        'actionCount': 0,
        'deletion': ?deletion,
      },
      parse: AdminAlertDetail.parse,
    );
    addTearDown(resource.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: AdminAlertReview(
            id: 'event-one',
            resource: resource,
            delete: (_) {
              sent++;
              return answer!();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> confirm(WidgetTester tester, String label) async {
    await tester.tap(find.widgetWithText(FilledButton, label));
    await tester.pumpAndSettle();
    final button = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, label),
    );
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'delete',
    );
    await tester.pump();
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  testWidgets('says what goes and stays, needs the word, deletes once', (
    tester,
  ) async {
    await open(
      tester,
      answer: () async {
        deletion = closed('DONE');
        resolved = true;
        return {'deletion': deletion};
      },
    );
    expect(find.text('Resolve'), findsNothing);
    expect(find.text('Acknowledge'), findsOneWidget);
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Name, contact details, sign-in, reporting standing, notifications, confirmations of other reports, and where their reports were sent from.',
      ),
      findsOneWidget,
    );
    expect(
      find.text(
        'Reports with their photos, and past System Activity entries. Both without the name.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(sent, 0);
    await confirm(tester, 'Delete account');
    expect(sent, 1);
    expect(find.text('Account deleted.'), findsOneWidget);
    expect(find.text('Resolved'), findsOneWidget);
    expect(find.text('Delete account'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a second failure says so and shows what is left now', (
    tester,
  ) async {
    await open(
      tester,
      answer: () async {
        deletion = {...failed, 'left': 'SIGN_IN'};
        throw const ApiException(message: 'Still failing', statusCode: 502);
      },
    );
    await confirm(tester, 'Delete account');
    expect(find.text('The deletion failed again'), findsOneWidget);
    expect(
      find.text('The sign-in is still there. The alert stays open.'),
      findsOneWidget,
    );
    expect(find.text('Delete sign-in'), findsOneWidget);
    expect(find.text('Account deleted.'), findsNothing);
  });

  testWidgets('never claims success when the answer is lost', (tester) async {
    await open(tester, answer: () async => throw Exception('network'));
    await confirm(tester, 'Delete account');
    expect(find.text('The deletion could not be confirmed'), findsOneWidget);
  });

  testWidgets('an account that was kept shows that, not an error', (
    tester,
  ) async {
    await open(
      tester,
      answer: () async {
        deletion = closed('CANCELLED');
        resolved = true;
        throw const ApiException(message: 'Kept', statusCode: 409);
      },
    );
    await confirm(tester, 'Delete account');
    expect(find.text('Account kept'), findsOneWidget);
    expect(find.text('The deletion could not be confirmed'), findsNothing);
  });

  testWidgets('other alerts are as they were', (tester) async {
    deletion = null;
    await open(tester);
    expect(find.text('Account deletion'), findsNothing);
    expect(find.text('Resolve'), findsOneWidget);
  });

  testWidgets('card and dialog fit a small phone at double text size', (
    tester,
  ) async {
    await open(tester, size: const Size(320, 700), textScale: 2);
    await tester.scrollUntilVisible(
      find.text('Delete account'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('an answer that does not add up is refused', () {
    expect(AdminAlertDeletion.parse(null), isNull);
    for (final bad in [
      <String, dynamic>{},
      {...failed, 'left': 'PHOTOS'},
      {...failed, 'status': 'DONE'},
      {...closed('DONE'), 'finishedAt': null},
    ]) {
      expect(() => AdminAlertDeletion.parse(bad), throwsFormatException);
    }
  });
}
