import 'dart:async';
import 'dart:convert';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:civic_voice/features/admin/screens/admin_activity_detail_screen.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/features/admin/screens/admin_alerts_screen.dart';
import 'package:civic_voice/features/admin/services/admin_system_activity_directory.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/features/admin/screens/admin_system_activity_screen.dart';
import 'package:civic_voice/features/admin/services/admin_activity_repository.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/widgets/app_dropdown_field.dart';
import 'package:civic_voice/widgets/civic_filter_chip.dart';
import 'package:civic_voice/widgets/compact_records.dart';
import 'package:civic_voice/widgets/search_filter_list.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'admin_activity_contract_test.dart' show auditFixture, auditPageFixture;

Future<void> showItem(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(
    finder,
    220,
    scrollable: find
        .byWidgetPredicate(
          (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
        )
        .first,
  );
  await tester.pumpAndSettle();
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    for (final font
        in jsonDecode(await rootBundle.loadString('FontManifest.json'))
            as List) {
      final loader = FontLoader(font['family']);
      for (final face in font['fonts']) {
        loader.addFont(rootBundle.load(face['asset']));
      }
      await loader.load();
    }
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'audit-fixture');
  });

  Finder option(String text) => find.widgetWithText(CivicFilterChip, text);

  Future<List<Map<String, String>>> openList(
    WidgetTester tester, {
    Map<String, dynamic> Function(Map<String, String>)? page,
    DateTime Function()? now,
    Size size = const Size(390, 1000),
    AdminSystemActivityDirectory? health,
    void Function()? guard,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final queries = <Map<String, String>>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminSystemActivityScreen(
          healthDirectory: health,
          repository: AdminActivityRepository(
            now: now,
            owner: () => 'admin',
            credential: () async => 'fixture',
            list: (_, query) async {
              queries.add(Map.of(query));
              guard?.call();
              return page?.call(query) ?? auditPageFixture();
            },
            read: (_, id) async => {'activity': auditFixture(id: id)},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return queries;
  }

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byType(FilterCountButton));
    await tester.pumpAndSettle();
    expect(find.text('Filter activity'), findsOneWidget);
  }

  testWidgets('collection off is said once and the history stays', (
    tester,
  ) async {
    await openList(tester);
    expect(find.text('Audit collection is off'), findsOneWidget);
    expect(find.byKey(const ValueKey('audit-event-event-one')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await openList(
      tester,
      page: (_) => auditPageFixture()..['collectionEnabled'] = true,
    );
    expect(find.text('Audit collection is off'), findsNothing);
    expect(find.byKey(const ValueKey('audit-event-event-one')), findsOneWidget);
  });

  testWidgets('time choices send millisecond cutoffs and refresh rolls them', (
    tester,
  ) async {
    var now = DateTime.parse('2026-11-01T02:34:56.123456Z');
    final queries = await openList(tester, now: () => now);
    expect(queries.single, isEmpty);
    await openSheet(tester);
    await tester.tap(option('24 hours'));
    await tester.pumpAndSettle();
    expect(queries.last, {'from': '2026-10-31T02:34:56.123Z'});
    await tester.tap(find.text('Show 501 events'));
    await tester.pumpAndSettle();
    expect(find.text('Filter activity'), findsNothing);
    now = now.add(const Duration(seconds: 12));
    await tester
        .widget<GhanaRefreshIndicator>(find.byType(GhanaRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(queries.last, {'from': '2026-10-31T02:35:08.123Z'});
    // The chip names the range, and removing it clears the range.
    await tester.tap(find.text('Last 24 hours'));
    await tester.pumpAndSettle();
    expect(queries.last, isEmpty);
    expect(find.text('Last 24 hours'), findsNothing);
  });

  testWidgets(
    'custom dates use the device clock and refuse a backwards range',
    (tester) async {
      final queries = await openList(tester);
      await openSheet(tester);
      await tester.tap(option('Custom'));
      await tester.pumpAndSettle();
      final before = queries.length;
      Future<void> pick(String field, String date) async {
        await tester.tap(find.bySemanticsLabel(RegExp('^$field,')));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Switch to input'));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(DatePickerDialog),
            matching: find.byType(TextField),
          ),
          date,
        );
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('OK'));
        await tester.pumpAndSettle();
      }

      await pick('From', '05/04/2024');
      expect(
        queries.last['from'],
        DateTime(2024, 5, 4).toUtc().toIso8601String(),
      );
      final valid = queries.length;
      expect(valid, greaterThan(before));
      await pick('Until', '05/02/2024');
      expect(find.text('From must be before Until.'), findsOneWidget);
      expect(queries.length, valid);
      await pick('Until', '05/06/2024');
      expect(find.text('From must be before Until.'), findsNothing);
      expect(
        queries.last['to'],
        DateTime(2024, 5, 6).toUtc().toIso8601String(),
      );
      await tester.tap(find.text('Reset'));
      await tester.pumpAndSettle();
      expect(queries.last, isEmpty);
    },
  );

  testWidgets(
    'counts, load more, and Back keep the list where it was without a refetch',
    (tester) async {
      final queries = await openList(
        tester,
        size: const Size(390, 700),
        page: (query) => auditPageFixture(
          id: query.containsKey('cursor') ? 'second-page' : 'event-one',
          cursor: query.containsKey('cursor') ? null : 'next-page',
        ),
      );
      // The whole list's count shares the first date's line.
      expect(find.text('501 events'), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CompactGroupHeading).first,
          matching: find.text('501 total'),
        ),
        findsOneWidget,
      );
      // No alerts total: a history count can't be worked down to zero.
      expect(find.textContaining('17 alert'), findsNothing);
      expect(find.text('Audit collection is off'), findsOneWidget);
      expect(find.textContaining('Existing history stays'), findsNothing);
      await tester.tap(option('Security'));
      await tester.pumpAndSettle();
      expect(queries.last, {'category': 'SECURITY'});
      await tester.tap(find.text('Load more events'));
      await tester.pumpAndSettle();
      expect(queries.last, {'category': 'SECURITY', 'cursor': 'next-page'});
      expect(find.byType(CompactRecordRow), findsNWidgets(2));
      expect(find.text('Load more events'), findsNothing);
      final calls = queries.length;
      await tester.tap(find.byKey(const ValueKey('audit-event-second-page')));
      await tester.pumpAndSettle();
      expect(find.text('Audit event'), findsOneWidget);
      await tester.tap(find.byTooltip('Back to Activity'));
      await tester.pumpAndSettle();
      expect(find.byType(CompactRecordRow), findsNWidgets(2));
      expect(queries.length, calls);
      expect(
        tester.widget<CivicFilterChip>(option('Security')).selected,
        isTrue,
      );
    },
  );

  testWidgets('a failed next page keeps the loaded events and can retry', (
    tester,
  ) async {
    var fail = false;
    await openList(
      tester,
      guard: () {
        if (fail) throw const ApiException(statusCode: 503, message: 'x');
      },
      page: (query) => auditPageFixture(
        id: query.containsKey('cursor') ? 'second-page' : 'event-one',
        cursor: query.containsKey('cursor') ? null : 'next-page',
      ),
    );
    fail = true;
    await tester.tap(find.text('Load more events'));
    await tester.pumpAndSettle();
    expect(find.text('Could not load more events.'), findsOneWidget);
    expect(find.byType(CompactRecordRow), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.byType(CompactRecordRow), findsNWidgets(2));
  });

  testWidgets('sheet filters combine with search, count, and clear together', (
    tester,
  ) async {
    final queries = await openList(
      tester,
      page: (_) => {
        ...auditPageFixture(cursor: 'next-page'),
        'activity': [
          {...auditFixture(), 'actorId': 'usr-1'},
        ],
      },
    );
    tester
        .widget<SearchFilterHeader>(find.byType(SearchFilterHeader))
        .onQueryChanged!('Recorded & name');
    await tester.pumpAndSettle();
    await openSheet(tester);
    Future<void> choose(String any, String value) async {
      final field = find.byWidgetPredicate(
        (w) => w is AppDropdownField<String> && w.hint == any,
      );
      await tester.ensureVisible(field);
      tester.widget<AppDropdownField<String>>(field).onChanged!(value);
      await tester.pumpAndSettle();
    }

    await choose('Any outcome', 'UNKNOWN');
    await choose('Anyone', 'usr-1');
    await choose('Any event', 'USER_UPDATED');
    final target = find.widgetWithText(TextField, 'Exact record ID');
    await tester.ensureVisible(target);
    final typing = queries.length;
    await tester.enterText(target, 'report-9');
    await tester.pumpAndSettle();
    expect(queries.length, typing, reason: 'not on every letter');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(queries.last, {
      'q': 'Recorded & name',
      'outcome': 'UNKNOWN',
      'actorId': 'usr-1',
      'action': 'USER_UPDATED',
      'subjectId': 'report-9',
    });
    await tester.ensureVisible(find.text('Show 501 events'));
    await tester.tap(find.text('Show 501 events'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<FilterCountButton>(find.byType(FilterCountButton)).count,
      4,
    );
    expect(find.text('Outcome: Unknown'), findsOneWidget);
    expect(find.text('Actor: Recorded administrator'), findsOneWidget);
    expect(find.text('Event: Account access updated'), findsOneWidget);
    expect(find.text('Target: report-9'), findsOneWidget);
    // A search past the server's limit is not sent.
    final count = queries.length;
    tester
        .widget<SearchFilterHeader>(find.byType(SearchFilterHeader))
        .onQueryChanged!('a' * 201);
    await tester.pumpAndSettle();
    expect(queries.length, count);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(queries.last, isEmpty);
  });

  testWidgets('no match offers Clear all; an empty history does not', (
    tester,
  ) async {
    await openList(
      tester,
      page: (_) => {
        ...auditPageFixture(total: 0),
        'activity': <Object>[],
        'alertCount': 0,
      },
    );
    expect(find.text('No activity yet'), findsOneWidget);
    expect(find.text('Clear all'), findsNothing);
    expect(find.textContaining('alert'), findsNothing);
    await tester.tap(option('Security'));
    await tester.pumpAndSettle();
    expect(find.text('No matching activity'), findsOneWidget);
    await tester.tap(find.text('Clear all'));
    await tester.pumpAndSettle();
    expect(find.text('No activity yet'), findsOneWidget);
  });

  testWidgets('rows group by day and only say what the record holds', (
    tester,
  ) async {
    final now = DateTime.now().toUtc();
    final today = DateTime.utc(now.year, now.month, now.day);
    await openList(
      tester,
      size: const Size(390, 1400),
      page: (_) => {
        ...auditPageFixture(),
        'activity': [
          {
            ...auditFixture(id: 'a', outcome: 'DENIED'),
            'severity': 'CRITICAL',
            'createdAt': today.toIso8601String(),
            'requiresFollowUp': true,
          },
          {
            ...auditFixture(id: 'b', outcome: 'SUCCESS'),
            'createdAt': today
                .subtract(const Duration(hours: 2))
                .toIso8601String(),
            'actorName': null,
            'region': null,
            'assembly': null,
          },
          auditFixture(id: 'c'),
        ],
      },
    );
    List<String> tags(String id) => tester
        .widgetList<CompactTag>(
          find.descendant(
            of: find.byKey(ValueKey('audit-event-$id')),
            matching: find.byType(CompactTag),
          ),
        )
        .map((tag) => tag.label)
        .toList();
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('YESTERDAY'), findsOneWidget);
    expect(tags('a'), ['Critical', 'Denied', 'Follow-up']);
    expect(tags('b'), ['Standard'], reason: 'success needs no tag');
    expect(tags('c'), ['Standard', 'Outcome unknown']);
    expect(find.textContaining('Not recorded'), findsNothing);
    expect(find.textContaining('Recorded account update.'), findsNothing);
  });

  testWidgets('wide screens show the table, tabs and toolbar menus', (
    tester,
  ) async {
    final queries = await openList(tester, size: const Size(1440, 900));
    for (final column in ['EVENT', 'ACTOR', 'JURISDICTION', 'TIME']) {
      expect(find.text(column), findsOneWidget);
    }
    expect(find.byType(CompactRecordRow), findsNothing);
    await tester.tap(find.text('System updates'));
    await tester.pumpAndSettle();
    expect(queries.last['category'], 'SYSTEM_UPDATE');
    await tester.tap(find.text('Severity'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Critical').last);
    await tester.pumpAndSettle();
    expect(queries.last, {'category': 'SYSTEM_UPDATE', 'severity': 'CRITICAL'});
    await openSheet(tester);
    expect(find.byType(Dialog), findsOneWidget);
  });

  testWidgets('health strip is for Super Admin only and can be retried', (
    tester,
  ) async {
    final auth = MockAuthService();
    await auth.selectRole(
      AppRole.systemAdministrator,
      adminTier: AdminTier.superAdmin,
    );
    addTearDown(auth.clearUser);
    var fail = true;
    AdminSystemActivityDirectory health() =>
        AdminSystemActivityDirectory.forTesting(
          firebaseAvailable: () => true,
          tokenProvider: () async => 'fixture',
          activityFetcher: (_) async => [],
          healthFetcher: (_) async => fail
              ? throw const ApiException(statusCode: 503, message: 'x')
              : {
                  'apiOnline': true,
                  'databaseOnline': true,
                  'dbLatencyMs': 42,
                  'uptimeSeconds': 367200,
                  'checkedAt': '2026-10-28T10:23:45.000Z',
                },
          isSuperAdmin: () => true,
        );
    await openList(tester, health: health());
    expect(find.text('Health check failed'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Healthy'), findsOneWidget);
    expect(find.text('42 ms'), findsOneWidget);
    await auth.selectRole(
      AppRole.systemAdministrator,
      adminTier: AdminTier.admin,
    );
    await tester.pumpWidget(const SizedBox());
    await openList(tester, health: health());
    expect(find.text('Healthy'), findsNothing);
    expect(find.text('Uptime'), findsNothing);
  });

  testWidgets('search opens detail and the keyboard returns to the same row', (
    tester,
  ) async {
    await openList(tester);
    final node = Focus.of(tester.element(find.text('Account access updated')));
    node.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(find.text('Audit event'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(node.hasFocus, true);
    tester
        .widget<SearchFilterHeader>(find.byType(SearchFilterHeader))
        .results('account')
        .single
        .onSelected!();
    await tester.pumpAndSettle();
    expect(find.text('Audit event'), findsOneWidget);
  });

  testWidgets('a failed refresh keeps the last events and says so', (
    tester,
  ) async {
    var fail = false;
    await openList(
      tester,
      guard: () {
        if (fail) throw const ApiException(statusCode: 503, message: 'private');
      },
    );
    final row = tester.element(find.text('Account access updated'));
    fail = true;
    await tester
        .widget<GhanaRefreshIndicator>(find.byType(GhanaRefreshIndicator))
        .onRefresh();
    await tester.pumpAndSettle();
    expect(tester.element(find.text('Account access updated')), same(row));
    expect(
      find.text('Could not refresh. Showing the last loaded events.'),
      findsOneWidget,
    );
    expect(find.textContaining('private'), findsNothing);
  });

  testWidgets(
    'direct detail Back replaces the entry and repeated Back creates no detail loop',
    (tester) async {
      final repo = AdminActivityRepository(
        owner: () => 'admin',
        credential: () async => 'fixture',
        read: (_, _) async => {'activity': auditFixture()},
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          routes: {
            AdminActivityDetailScreen.activityRouteName: (_) =>
                const Scaffold(body: Text('Activity fallback')),
          },
          home: AdminActivityDetailScreen(id: 'event-one', repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Activity fallback'), findsOneWidget);
      expect(find.byType(AdminActivityDetailScreen), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Audit event'), findsNothing);
      final parsed = AdminActivityDetailScreen.fromSettings(
        const RouteSettings(
          name: '/admin/activity-detail?eventId=event-one&tier=superAdmin',
        ),
      );
      expect(parsed.id, 'event-one');
      expect(parsed.fromActivity, false);
    },
  );

  testWidgets(
    'detail loading, scoped miss, denial and retry are distinct; no raw server message',
    (tester) async {
      var reply = Completer<Map<String, dynamic>>();
      final repo = AdminActivityRepository(
        owner: () => 'admin',
        credential: () async => 'fixture',
        read: (_, _) => reply.future,
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminActivityDetailScreen(id: 'event-one', repository: repo),
        ),
      );
      await tester.pump();
      expect(find.byType(GhanaLoadingIndicator), findsOneWidget);
      reply.completeError(
        const ApiException(statusCode: 503, message: 'private server details'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Service unavailable'), findsOneWidget);
      expect(find.textContaining('private server'), findsNothing);
      reply = Completer();
      await tester.tap(find.text('Try again'));
      await tester.pump();
      reply.completeError(
        const ApiException(statusCode: 404, message: 'outside scope'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Event not found'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      final forbidden = AdminActivityRepository(
        owner: () => 'assembly-admin',
        credential: () async => 'fixture',
        read: (_, _) async =>
            throw const ApiException(statusCode: 403, message: 'private'),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminActivityDetailScreen(
            id: 'event-one',
            repository: forbidden,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Administrative access required'), findsOneWidget);
      expect(find.text('Event not found'), findsNothing);
    },
  );

  for (final missing in [false, true]) {
    testWidgets(
      'detail keeps who and where apart, and full IDs missing=$missing',
      (tester) async {
        tester.view.physicalSize = const Size(390, 2000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final id = 'x' * 36;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: AdminActivityDetailScreen(
              id: 'event-one',
              repository: AdminActivityRepository(
                owner: () => 'admin',
                credential: () async => 'fixture',
                read: (_, _) async => {
                  'activity': {
                    ...auditFixture(),
                    'subjectId': id,
                    if (missing) ...{
                      'actorName': null,
                      'actorPublicId': null,
                      'actorRole': null,
                      'region': null,
                      'assembly': null,
                    },
                  },
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        Finder card(String title) => find.byWidgetPredicate(
          (w) => w is CompactFacts && w.title == title,
        );
        Finder inside(String title, String text) =>
            find.descendant(of: card(title), matching: find.text(text));
        expect(inside('Actor', 'Assembly'), findsNothing);
        if (missing) {
          expect(inside('Actor', 'None recorded'), findsOneWidget);
          expect(inside('Where', 'None recorded'), findsOneWidget);
        } else {
          expect(inside('Actor', 'Recorded administrator'), findsOneWidget);
          expect(inside('Actor', 'CV-ADMIN-42'), findsOneWidget);
          expect(inside('Where', 'Greater Accra'), findsOneWidget);
        }
        // Never shortened: an auditor copies these.
        expect(inside('Target', id), findsOneWidget);
        expect(inside('Record', 'USER_UPDATED'), findsOneWidget);
        expect(inside('Record', '2026-10-28 10:23:45'), findsOneWidget);
        expect(find.text('This event opened an alert'), findsNothing);
        // Closed on phones, and a removed team is part of the record.
        expect(find.text('Previous observed role'), findsNothing);
        await tester.tap(find.textContaining('Recorded context'));
        await tester.pumpAndSettle();
        expect(find.text('None'), findsOneWidget);
        expect(find.text('secret-password'), findsNothing);
      },
    );
  }

  for (final width in [390.0, 1200.0]) {
    testWidgets('an event that opened an alert leads to its review at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminActivityDetailScreen(
            id: 'event-one',
            repository: AdminActivityRepository(
              owner: () => 'admin',
              credential: () async => 'fixture',
              read: (_, _) async => {
                'activity': {...auditFixture(), 'requiresFollowUp': true},
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.text(
          width < 760 ? 'This event opened an alert' : 'Review alert follow-up',
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester
            .widget<AdminAlertReviewScreen>(find.byType(AdminAlertReviewScreen))
            .id,
        'event-one',
      );
    });
  }

  testWidgets(
    'session clear immediately removes a loaded detail from the visible route',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = AdminActivityRepository(
        owner: () => 'admin',
        credential: () async => 'fixture',
        read: (_, _) async => {'activity': auditFixture()},
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminActivityDetailScreen(id: 'event-one', repository: repo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Account access updated'), findsOneWidget);
      AdminActivityRepository.invalidateSession();
      await tester.pumpAndSettle();
      expect(find.text('Account access updated'), findsNothing);
      expect(find.text('Administrative access required'), findsOneWidget);
    },
  );

  for (final width in [320.0, 412.0, 1440.0]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets(
          'detail long content fits $width dark=$dark scale=$scale with actual fonts',
          (tester) async {
            tester.view.physicalSize = Size(width, 900);
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final repo = AdminActivityRepository(
              owner: () => 'admin',
              credential: () async => 'fixture',
              read: (_, _) async => {
                'activity': {
                  ...auditFixture(),
                  'title':
                      'A long recorded account event title that must wrap without losing content',
                  'actorName': 'LongRecordedActorName' * 10,
                },
              },
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: dark ? AppTheme.dark : AppTheme.light,
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(
                    context,
                  ).copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: AdminActivityDetailScreen(
                  id: 'event-one',
                  repository: repo,
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            for (var i = 0; i < 4; i++) {
              // Beside the sidebar, which is a list too, the page is the last.
              await tester.drag(
                find.byType(ListView).last,
                const Offset(0, -4000),
              );
              await tester.pumpAndSettle();
            }
            if (width < 760) {
              await tester.tap(find.textContaining('Recorded context'));
              await tester.pumpAndSettle();
            }
            expect(find.text('secret-password'), findsNothing);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  for (final width in [320.0, 390.0, 412.0, 1440.0]) {
    for (final dark in [false, true]) {
      testWidgets('live list fits $width dark=$dark at 2x text', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 1000);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final repo = AdminActivityRepository(
          owner: () => 'admin',
          credential: () async => 'fixture',
          list: (_, _) async => {
            ...auditPageFixture(cursor: 'next-page'),
            'activity': [
              {
                ...auditFixture(),
                'title': 'Long account activity title ' * 4,
                'description': 'Recorded detail ' * 12,
              },
            ],
          },
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? AppTheme.dark : AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(2)),
              child: child!,
            ),
            home: AdminSystemActivityScreen(repository: repo),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await showItem(
          tester,
          find.textContaining('Long account activity title'),
        );
        expect(tester.takeException(), isNull);
        await showItem(tester, find.text('Load more events'));
        expect(tester.takeException(), isNull);
      });
    }
  }
}
