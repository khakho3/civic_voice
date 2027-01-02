import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_overview.dart';
import 'package:civic_voice/features/admin/screens/admin_overview_screen.dart';
import 'package:civic_voice/features/admin/screens/admin_alerts_screen.dart';
import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/features/admin/services/admin_session.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_live_overview_test.dart' show overviewFixture, alertFixture;

void main() {
  testWidgets(
    'Assembly dashboard uses the verified greeting before totals load',
    (tester) async {
      tester.view.physicalSize = const Size(320, 920);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      String? owner = 'assembly-admin-a';
      final session = AdminSession.forTesting(() => owner);
      const municipality = 'Fixture East Municipal Assembly';
      session.setDashboardIdentity(
        fullName: 'Fixture Assembly Administrator',
        municipality: municipality,
      );
      final read = Completer<Map<String, dynamic>>();
      final source = AdminResource<AdminOverview>(
        fetch: (_) => read.future,
        parse: AdminOverview.parse,
        owner: () => owner,
        credential: () async => 'fixture',
      );
      addTearDown(source.dispose);
      void nothing() {}
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: AdminOverviewScreen(
            directory: source,
            session: session,
            superAdmin: false,
            onUsers: nothing,
            onTeams: nothing,
            onActivity: nothing,
            onAlerts: nothing,
            onRoles: nothing,
            onSettings: nothing,
            onProfile: nothing,
            onNotifications: nothing,
          ),
        ),
      );
      final greeting = find.textContaining(
        RegExp(
          r'^Good (Morning|Afternoon|Evening), Fixture Assembly Administrator$',
        ),
      );
      expect(greeting, findsOneWidget);
      expect(find.text(municipality), findsOneWidget);
      expect(find.text('1234'), findsNothing);
      expect(find.text('Platform Overview'), findsNothing);
      expect(tester.takeException(), isNull);

      read.complete(overviewFixture());
      await tester.pumpAndSettle();
      expect(find.text('1234'), findsOneWidget);
      expect(greeting, findsOneWidget);
      session.updateDashboardName('Updated Fixture Name');
      await tester.pump();
      expect(find.textContaining(', Updated Fixture Name'), findsOneWidget);
      expect(find.text(municipality), findsOneWidget);

      owner = 'assembly-admin-b';
      await source.load();
      await tester.pumpAndSettle();
      expect(find.textContaining(', Updated Fixture Name'), findsNothing);
      expect(find.text(municipality), findsNothing);
      expect(find.text('Assembly Overview'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final dark in [false, true]) {
    for (final width in [320.0, 412.0]) {
      testWidgets(
        'live dashboard $width dark=$dark uses server totals and compact alert navigation',
        (tester) async {
          tester.view.physicalSize = Size(width, 1000);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final resource = AdminResource<AdminOverview>(
            fetch: (_) async => overviewFixture(),
            parse: AdminOverview.parse,
            owner: () => 'fixture-admin',
            credential: () async => 'fixture',
          );
          addTearDown(resource.dispose);
          var alerts = 0;
          void nothing() {}
          await tester.pumpWidget(
            MaterialApp(
              theme: dark ? AppTheme.dark : AppTheme.light,
              home: AdminOverviewScreen(
                directory: resource,
                superAdmin: false,
                onUsers: nothing,
                onTeams: nothing,
                onActivity: nothing,
                onAlerts: () {
                  alerts++;
                },
                onRoles: nothing,
                onSettings: nothing,
                onProfile: nothing,
                onNotifications: nothing,
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('1234'), findsOneWidget);
          expect(find.text('601'), findsOneWidget);
          expect(find.text('7'), findsOneWidget);
          final stats = find.byKey(const ValueKey('admin-overview-stats'));
          expect(
            find.descendant(of: stats, matching: find.byType(VerticalDivider)),
            findsOneWidget,
          );
          final alertValue = tester.widget<Text>(
            find.descendant(of: stats, matching: find.text('7')),
          );
          // Plain number like every other stat cell and like web (Dec 22).
          expect(
            alertValue.style?.color,
            isNot(
              dark ? AppColors.warningTextDark : AppColors.warningTextLight,
            ),
          );
          expect(
            find.byKey(const ValueKey('admin-overview-management')),
            findsOneWidget,
          );
          expect(find.textContaining('Open alerts include'), findsNothing);
          expect(
            find.descendant(of: stats, matching: find.byType(Divider)),
            findsOneWidget,
          );
          expect(tester.getSize(stats).width, width - 32);
          // Each total is its number and label, with no line under it.
          expect(
            tester
                .widgetList<Text>(
                  find.descendant(of: stats, matching: find.byType(Text)),
                )
                .map((text) => text.data),
            [
              '1234',
              'Total users',
              '5',
              'Active roles',
              '601',
              'Audit events (24h)',
              '7',
              'Open alerts',
            ],
          );

          expect(find.text('Assembly Overview'), findsOneWidget);
          expect(find.text('System Settings'), findsNothing);
          expect(find.textContaining('route handoff'), findsNothing);
          expect(find.text('View alert events'), findsNothing);
          await tester.tap(find.text('Open alerts'));
          expect(alerts, 1);
          await tester.scrollUntilVisible(
            find.byKey(const ValueKey('admin-overview-activity')),
            180,
            scrollable: find.byType(Scrollable).first,
          );
          expect(
            find.byKey(const ValueKey('admin-overview-activity')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        },
      );
    }
  }
  testWidgets(
    'alert review confirms a versioned action and displays refreshed state',
    (tester) async {
      var state = 'OPEN', revision = 0, calls = 0;
      final resource = AdminResource<AdminAlertDetail>(
        owner: () => 'fixture-admin',
        credential: () async => 'fixture',
        fetch: (_) async => {
          'alert': alertFixture(state: state, revision: revision),
          'actions': [],
          'actionCount': 0,
        },
        parse: AdminAlertDetail.parse,
      );
      addTearDown(resource.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminAlertReviewScreen(
            id: 'event-one',
            resource: resource,
            save: (token, action, expected, note) async {
              calls++;
              expect(action, 'ACKNOWLEDGE');
              expect(expected, 0);
              expect(note, 'I am investigating this change.');
              state = 'ACKNOWLEDGED';
              revision = 1;
              return {
                'review': {
                  'state': state,
                  'revision': revision,
                  'updatedAt': '2026-10-23T12:00:00Z',
                },
              };
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Acknowledge'),
            )
            .onPressed,
        isNull,
      );
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'I am investigating this change.',
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Acknowledge'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Acknowledge'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      await tester.tap(find.text('Acknowledge alert'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.text('Acknowledged'), findsOneWidget);
      expect(find.text('Alert acknowledged'), findsOneWidget);
      expect(find.text('Acknowledge'), findsNothing);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        isEmpty,
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'unconfirmed alert write keeps note and locks further actions until reload',
    (tester) async {
      final resource = AdminResource<AdminAlertDetail>(
        owner: () => 'fixture-admin',
        credential: () async => 'fixture',
        fetch: (_) async => {
          'alert': alertFixture(),
          'actions': [],
          'actionCount': 0,
        },
        parse: AdminAlertDetail.parse,
      );
      addTearDown(resource.dispose);
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.dark,
          home: AdminAlertReviewScreen(
            id: 'event-one',
            resource: resource,
            save: (_, _, _, _) async {
              calls++;
              return {
                'review': {
                  'state': 'RESOLVED',
                  'revision': 99,
                  'updatedAt': '2026-10-23T12:00:00Z',
                },
              };
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(TextField));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        'Investigated and corrected configuration.',
      );
      await tester.pump();
      await tester.ensureVisible(find.text('Resolve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resolve'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Resolve alert'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(resource.uncertain, isTrue);
      expect(
        find.textContaining('The change could not be confirmed'),
        findsOneWidget,
      );
      expect(find.byType(TextField), findsNothing);
      expect(find.text('Resolve'), findsNothing);
      await tester.scrollUntilVisible(
        find.text('Reload alert'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Reload alert')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reload alert'));
      await tester.pumpAndSettle();
      expect(resource.uncertain, isFalse);
      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'Investigated and corrected configuration.',
      );
    },
  );
  testWidgets(
    'closed alert offers reopen and never directly acknowledges a resolution',
    (tester) async {
      final resource = AdminResource<AdminAlertDetail>(
        owner: () => 'fixture-admin',
        credential: () async => 'fixture',
        fetch: (_) async => {
          'alert': alertFixture(state: 'RESOLVED', revision: 2),
          'actions': [],
          'actionCount': 0,
        },
        parse: AdminAlertDetail.parse,
      );
      addTearDown(resource.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminAlertReviewScreen(id: 'event-one', resource: resource),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Reopen'), findsOneWidget);
      expect(find.text('Acknowledge'), findsNothing);
      expect(find.text('Resolve'), findsNothing);
    },
  );
  testWidgets(
    'alert list uses compact whole-card navigation without a review button',
    (tester) async {
      final resources = <AdminResource<AdminAlertPage>>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminAlertsScreen(
            resourceFactory: (state, query, cursor) {
              final resource = AdminResource<AdminAlertPage>(
                owner: () => 'fixture-admin',
                credential: () async => 'fixture',
                fetch: (_) async => {
                  'alerts': [alertFixture()],
                  'total': 1,
                  'nextCursor': null,
                },
                parse: AdminAlertPage.parse,
              );
              resources.add(resource);
              return resource;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('System setting changed'), findsOneWidget);
      expect(find.text('Review alert'), findsNothing);
      expect(find.text('Active'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // The screen owns and disposes its page resource.
      await tester.pumpWidget(const SizedBox.shrink());
      expect(resources, isNotEmpty);
    },
  );
  for (final dark in [false, true]) {
    testWidgets(
      'acknowledged review can reopen with note, source and history dark=$dark',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        // An assembly Admin gets the event as the alert API returned it.
        SharedPreferences.setMockInitialValues({});
        await AppCacheService.instance.initialize(accountId: 'alert-review');
        await MockAuthService().initialize();
        await MockAuthService().selectRole(
          AppRole.systemAdministrator,
          adminTier: AdminTier.admin,
        );
        addTearDown(MockAuthService().clearUser);
        var state = 'ACKNOWLEDGED', revision = 1, writes = 0;
        final resource = AdminResource<AdminAlertDetail>(
          owner: () => 'fixture-admin',
          credential: () async => 'fixture',
          fetch: (_) async => {
            'alert': {
              ...alertFixture(state: state, revision: revision),
              'region': 'greaterAccra',
              'assembly': 'Ga Central',
              'actorName': 'Test Admin',
              'actorPublicId': 'CV-ADMIN-1',
              'action': 'SETTINGS_UPDATED',
              'outcome': 'SUCCESS',
            },
            'actions': [
              {
                'id': 'review-one',
                'state': 'ACKNOWLEDGED',
                'revision': 1,
                'note': 'Investigating the configuration.',
                'actorName': 'Test Admin',
                'actorPublicId': 'CV-ADMIN-1',
                'createdAt': '2026-10-23T12:00:00Z',
              },
            ],
            'actionCount': 30,
          },
          parse: AdminAlertDetail.parse,
        );
        addTearDown(resource.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark : AppTheme.light,
            home: AdminAlertReviewScreen(
              id: 'event-one',
              resource: resource,
              save: (_, action, expected, note) async {
                expect(action, 'REOPEN');
                expect(expected, 1);
                expect(note, 'Needs another investigation.');
                writes++;
                state = 'OPEN';
                revision = 2;
                return {
                  'review': {
                    'state': state,
                    'revision': revision,
                    'updatedAt': '2026-10-23T12:01:00Z',
                  },
                };
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.text('Greater Accra · Ga Central Municipal'),
          findsOneWidget,
        );
        expect(find.text('Recorded follow-up'), findsOneWidget);
        expect(find.text('Latest 1 of 30'), findsOneWidget);
        expect(find.text('Acknowledged · Test Admin'), findsOneWidget);
        expect(find.text('CV-ADMIN-1'), findsOneWidget);
        await tester.tap(find.text('View original audit event'));
        await tester.pumpAndSettle();
        expect(find.text('Audit event'), findsOneWidget);
        expect(find.text('SETTINGS_UPDATED'), findsOneWidget);
        expect(find.byType(TextField), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byType(TextField));
        await tester.enterText(
          find.byType(TextField),
          'Needs another investigation.',
        );
        await tester.pump();
        await tester.ensureVisible(find.text('Reopen'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reopen'));
        await tester.pumpAndSettle();
        expect(writes, 0);
        await tester.tap(find.text('Reopen alert'));
        await tester.pumpAndSettle();
        expect(writes, 1);
        expect(find.text('Open'), findsOneWidget);
        expect(find.text('Reopen'), findsNothing);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('scheduled job warning has an Open Alerts button, like web', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final resource = AdminResource<AdminOverview>(
      fetch: (_) async => {
        ...overviewFixture(),
        'scheduledJobWarnings': [
          {
            'job': 'account-deletions',
            'message': 'Account deletions has not run yet.',
          },
        ],
      },
      parse: AdminOverview.parse,
      owner: () => 'fixture-admin',
      credential: () async => 'fixture',
    );
    addTearDown(resource.dispose);
    var alerts = 0;
    void nothing() {}
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminOverviewScreen(
          directory: resource,
          superAdmin: true,
          onUsers: nothing,
          onTeams: nothing,
          onActivity: nothing,
          onAlerts: () => alerts++,
          onRoles: nothing,
          onSettings: nothing,
          onProfile: nothing,
          onNotifications: nothing,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Account deletions has not run yet.'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey('admin-overview-job-warnings-open')),
    );
    expect(alerts, 1);
  });
}
