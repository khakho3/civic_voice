import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/notification_inbox_directory.dart';
import 'package:civic_voice/widgets/notification_inbox_panel.dart';
import 'notification_inbox_directory_test.dart' show page, row;
import 'package:civic_voice/widgets/notification_card.dart';

void main() {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  late NotificationInboxDirectory inbox;
  InboxOwner? identity;
  late Future<Map<String, dynamic>> Function(String, String?) load;
  late Future<Map<String, dynamic>> Function(String, List<String>, String)
  write;
  setUp(() {
    identity = const InboxOwner('fixture-account', AppRole.citizen);
    load = (_, _) async => page();
    write = (_, ids, _) async => {'updated': ids.length};
    inbox = NotificationInboxDirectory(
      owner: () => identity,
      token: () async => 'fixture',
      list: (t, c) => load(t, c),
      write: (t, ids, a) => write(t, ids, a),
    );
  });
  tearDown(() => inbox.dispose());
  Future<void> mount(
    WidgetTester tester, {
    ThemeData? theme,
    Future<void> Function()? opened,
  }) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) async => 0,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? AppTheme.light,
        home: Scaffold(
          body: NotificationInboxPanel(
            role: AppRole.citizen,
            directory: inbox,
            navigate: (_) async {
              await opened?.call();
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'pull refresh retains verified cards and rejects late results after owner switch',
    (tester) async {
      await mount(tester);
      final card = find.byKey(const ValueKey('notification-card-one'));
      final element = tester.element(card);
      final response = Completer<Map<String, dynamic>>();
      load = (_, _) => response.future;
      final refreshing = inbox.refresh();
      await tester.pump();
      expect(tester.element(card), same(element));
      identity = const InboxOwner('other-account', AppRole.citizen);
      inbox.notifyListeners();
      await tester.pump();
      expect(card, findsNothing);
      response.complete(page());
      await refreshing;
      await tester.pump();
      expect(card, findsNothing);
    },
  );
  testWidgets(
    'ready and empty live inbox use custom pull-to-refresh without a refresh button',
    (tester) async {
      var requests = 0;
      load = (_, _) async {
        requests++;
        return page();
      };
      await mount(tester);
      expect(find.text('Refresh inbox'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(find.byType(GhanaRefreshIndicator), findsOneWidget);
      final before = requests;
      await tester.drag(find.byType(ListView), const Offset(0, 420));
      await tester.pumpAndSettle();
      expect(requests, greaterThan(before));
      load = (_, _) async => page(rows: []);
      await inbox.refresh();
      await tester.pumpAndSettle();
      expect(find.text("You're all caught up"), findsOneWidget);
      final physics = tester.widget<ListView>(find.byType(ListView)).physics;
      expect(physics, isA<AlwaysScrollableScrollPhysics>());
      expect(find.text('Refresh inbox'), findsNothing);
    },
  );
  testWidgets(
    'denied OS permission preserves verified inbox and acknowledged navigation',
    (tester) async {
      var opens = 0;
      await mount(
        tester,
        opened: () async {
          opens++;
        },
      );
      expect(find.text('Device Notifications Are Off'), findsOneWidget);
      expect(find.text('Report one'), findsOneWidget);
      expect(find.text('4 unread'), findsOneWidget);
      await tester.tap(find.text('Report one'));
      await tester.pumpAndSettle();
      expect(opens, 1);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'failed write shows uncertainty and disables repeat actions until refresh',
    (tester) async {
      var calls = 0, opens = 0;
      write = (_, _, _) async {
        calls++;
        throw StateError('offline');
      };
      await mount(
        tester,
        opened: () async {
          opens++;
        },
      );
      await tester.tap(find.text('Report one'));
      await tester.pumpAndSettle();
      expect(inbox.uncertain, isTrue);
      expect(opens, 0);
      expect(calls, 1);
      expect(
        find.textContaining('This change could not be confirmed'),
        findsOneWidget,
      );
      final more = tester.widget<PopupMenuButton<String>>(
        find.byType(PopupMenuButton<String>).first,
      );
      expect(more.enabled, isFalse);
      await tester.scrollUntilVisible(
        find.text('Retry'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.text('Retry')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();
      expect(inbox.uncertain, isFalse);
    },
  );
  testWidgets('zero write acknowledgment cannot open a report', (tester) async {
    var opens = 0;
    write = (_, _, _) async => {'updated': 0};
    await mount(
      tester,
      opened: () async {
        opens++;
      },
    );
    await tester.tap(find.text('Report one'));
    await tester.pumpAndSettle();
    expect(opens, 0);
    expect(
      find.textContaining('This update could not be opened'),
      findsOneWidget,
    );
  });
  testWidgets('late acknowledgment after account switch never navigates', (
    tester,
  ) async {
    var opens = 0;
    final pending = Completer<Map<String, dynamic>>();
    write = (_, _, _) => pending.future;
    await mount(
      tester,
      opened: () async {
        opens++;
      },
    );
    await tester.tap(find.text('Report one'));
    await tester.pump();
    identity = const InboxOwner('other-account', AppRole.citizen);
    load = (_, _) async => page(rows: [row('two')]);
    await inbox.refresh();
    pending.complete({'updated': 1});
    await tester.pumpAndSettle();
    expect(opens, 0);
    expect(find.text('Report one'), findsNothing);
    expect(find.text('Report two'), findsOneWidget);
  });
  testWidgets('unverified load shows retry without synthesized notifications', (
    tester,
  ) async {
    load = (_, _) async => throw StateError('offline');
    await mount(tester);
    expect(find.textContaining('Could not load notifications'), findsOneWidget);
    expect(find.text('Report one'), findsNothing);
    load = (_, _) async => page(rows: [], unread: 0);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text("You're all caught up"), findsOneWidget);
    expect(find.text('Mark all read'), findsNothing);
    expect(find.text('Clear'), findsNothing);
    expect(find.text('Previous page'), findsNothing);
    expect(find.text('Next page'), findsNothing);
  });
  testWidgets(
    'bulk clear freezes displayed IDs and retains newly arriving updates',
    (tester) async {
      List<String>? cleared;
      write = (_, ids, action) async {
        expect(action, 'dismiss');
        cleared = ids;
        return {'updated': ids.length};
      };
      await mount(tester);
      await tester.tap(find.text('Clear'));
      await tester.pumpAndSettle();
      load = (_, _) async => page(rows: [row('one'), row('new')]);
      await inbox.refresh();
      await tester.tap(find.text('Clear').last);
      await tester.pumpAndSettle();
      expect(cleared, ['one']);
      await tester.scrollUntilVisible(
        find.text('Report new'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Report new'), findsOneWidget);
    },
  );
  testWidgets('swipe waits for server acknowledgment and removes only its ID', (
    tester,
  ) async {
    final pending = Completer<Map<String, dynamic>>();
    var calls = 0;
    write = (_, ids, action) {
      expect(ids, ['one']);
      expect(action, 'dismiss');
      calls++;
      return pending.future;
    };
    await mount(tester);
    expect(find.text('Dismiss'), findsNothing);
    await tester.drag(find.byType(Dismissible), const Offset(-650, 0));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 300));
    expect(calls, 1);
    expect(find.text('Report one'), findsOneWidget);
    load = (_, _) async => page(rows: [row('new')]);
    pending.complete({'updated': 1});
    await tester.pumpAndSettle();
    expect(find.text('Report one'), findsNothing);
    expect(find.text('Report new'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('failed swipe retains the notification and locks another write', (
    tester,
  ) async {
    var calls = 0;
    write = (_, _, _) async {
      calls++;
      throw StateError('offline');
    };
    await mount(tester);
    await tester.drag(find.byType(Dismissible), const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(find.text('Report one'), findsOneWidget);
    expect(inbox.uncertain, isTrue);
    await tester.drag(find.byType(Dismissible), const Offset(-650, 0));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets(
    'assistive dismissal uses the same verified action and uncertainty lock',
    (tester) async {
      var calls = 0;
      List<String>? writtenIds;
      String? writtenAction;
      write = (_, ids, operation) async {
        calls++;
        writtenIds = ids;
        writtenAction = operation;
        throw StateError('offline');
      };
      await mount(tester);
      final target = find.byKey(const ValueKey('notification-actions-one'));
      tester.widget<Semantics>(target).properties.onDismiss!();
      await tester.pump();
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(writtenIds, ['one']);
      expect(writtenAction, 'dismiss');
      expect(find.text('Report one'), findsOneWidget);
      expect(tester.widget<Semantics>(target).properties.onDismiss, isNull);
    },
  );

  for (final dark in [false, true]) {
    testWidgets(
      'small ${dark ? 'dark' : 'light'} inbox keeps actions readable',
      (tester) async {
        tester.view.physicalSize = const Size(320, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await mount(tester, theme: dark ? AppTheme.dark : AppTheme.light);
        expect(find.text('Report one'), findsOneWidget);
        expect(tester.takeException(), isNull);
        final card = tester.widget<Material>(
          find
              .descendant(
                of: find.byType(NotificationCard),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(card.elevation, 0);
        expect(card.color!.a, 1);
      },
    );
  }
}
