import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/notification_inbox_directory.dart';
import 'package:civic_voice/widgets/notification_inbox_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'notification_inbox_directory_test.dart' show page, row;

void main() {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');

  Future<void> mount(WidgetTester tester, Map<String, dynamic> data) async {
    final inbox = NotificationInboxDirectory(
      owner: () => const InboxOwner('fixture-account', AppRole.citizen),
      token: () async => 'fixture',
      list: (_, _) async => data,
      write: (_, ids, _) async => {'updated': ids.length},
    );
    addTearDown(inbox.dispose);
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
        theme: AppTheme.light,
        home: Scaffold(
          body: NotificationInboxPanel(
            role: AppRole.citizen,
            directory: inbox,
            unreadFilter: true,
            groupByDay: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('one page: Unread chip filters rows and groups show', (
    tester,
  ) async {
    await mount(
      tester,
      page(rows: [row('one'), row('two', read: true)], unread: 1),
    );
    expect(find.text('All 2'), findsOne);
    expect(find.text('Earlier'), findsOne);
    await tester.tap(find.text('Unread 1'));
    await tester.pumpAndSettle();
    expect(find.text('Report one'), findsOne);
    expect(find.text('Report two'), findsNothing);
  });

  testWidgets('several pages hide the chips', (tester) async {
    await mount(tester, page(rows: [row('one')], next: 'cursor-2'));
    expect(find.byKey(const ValueKey('inbox-unread-filter')), findsNothing);
  });

  test('day label splits at local midnight', () {
    final now = DateTime(2026, 12, 16, 9);
    expect(inboxDayLabel(DateTime(2026, 12, 16, 1), now: now), 'Today');
    expect(inboxDayLabel(DateTime(2026, 12, 15, 23), now: now), 'Earlier');
  });
}
