import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_overview.dart';
import 'package:civic_voice/features/citizen/screens/citizen_account_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_profile_screen.dart';
import 'package:civic_voice/features/citizen/services/profile_crud_service.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/widgets/account_deletion_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(428, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: ListView(children: [child])),
      ),
    );
  }

  testWidgets('deletion is only scheduled once DELETE is typed', (
    tester,
  ) async {
    var requests = 0;
    await pump(
      tester,
      AccountDeletionSection(
        scheduledAt: null,
        onRequest: () async {
          requests++;
          return DateTime(2027, 1, 18);
        },
        onCancel: () async {},
      ),
    );
    await tester.tap(find.text('Delete account'));
    await tester.pumpAndSettle();
    final confirm = find.byKey(const ValueKey('account-deletion-confirm'));
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('account-deletion-confirm-field')),
      'delet',
    );
    await tester.pump();
    expect(tester.widget<FilledButton>(confirm).onPressed, isNull);
    await tester.enterText(
      find.byKey(const ValueKey('account-deletion-confirm-field')),
      'delete',
    );
    await tester.pump();
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(requests, 1);
    expect(find.text('Delete your account?'), findsNothing);
  });

  testWidgets('a pending deletion shows its date and can be kept', (
    tester,
  ) async {
    var cancels = 0;
    await pump(
      tester,
      AccountDeletionSection(
        scheduledAt: DateTime(2027, 1, 18),
        onRequest: () async => DateTime(2027, 1, 18),
        onCancel: () async => cancels++,
      ),
    );
    expect(find.textContaining('2027'), findsOneWidget);
    expect(
      find.textContaining('Your account will be deleted on'),
      findsOneWidget,
    );
    await tester.tap(find.text('Keep my account'));
    await tester.pumpAndSettle();
    expect(cancels, 1);
  });

  test('the overview keeps scheduled job warnings as plain messages', () {
    final now = DateTime.utc(2026, 12, 21, 12).toIso8601String();
    final from = DateTime.utc(2026, 12, 20, 12).toIso8601String();
    final overview = AdminOverview.parse({
      'totalUsers': 3,
      'activeRoles': 1,
      'auditEvents24h': 0,
      'alertEvents': 0,
      'openAlertEvents': 0,
      'acknowledgedAlertEvents': 0,
      'collectionEnabled': true,
      'recentActivity': <Object>[],
      'window': {'from': from, 'to': now},
      'checkedAt': now,
      'scheduledJobWarnings': [
        {
          'job': 'account-deletions',
          'message': 'Account deletions has not run yet.',
        },
        {'job': 'x'},
      ],
    });
    expect(overview.jobWarnings, ['Account deletions has not run yet.']);
  });

  testWidgets('Profile keeps Delete account inside Manage account', (
    tester,
  ) async {
    ProfileCrudService.instance.loadSignedInUser(
      SyncedUser.fromJson({
        'id': 'account-A',
        'publicId': 'CIT-1',
        'firebaseUid': 'uid-A',
        'role': 'CITIZEN',
        'fullName': 'Ama Mensah',
        'phone': '+233240000000',
        'isGuest': false,
        'active': true,
      }),
    );
    addTearDown(ProfileCrudService.instance.clearSession);
    tester.view.physicalSize = const Size(428, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const CitizenProfileScreen()),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Delete account'), findsNothing);
    await tester.tap(find.text('Manage account'));
    await tester.pumpAndSettle();
    expect(find.byType(CitizenAccountScreen), findsOneWidget);
    expect(find.text('Delete account'), findsOneWidget);
    expect(find.text('+233240000000'), findsOneWidget);
  });
}
