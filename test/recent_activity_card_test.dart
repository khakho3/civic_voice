import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_system_activity_data.dart';
import 'package:civic_voice/utils/time_ago.dart';
import 'package:civic_voice/widgets/recent_activity_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 21, 12);

ActivityItem _item(
  String id,
  ActivitySeverity severity,
  Duration ago, {
  String? actor,
  String? role,
}) => ActivityItem(
  id: id,
  title: 'Event $id',
  description: '',
  timestamp: _now.subtract(ago),
  severity: severity,
  category: ActivityCategory.userModification,
  tag: 'Security',
  actorName: actor,
  actorRole: role,
);

Future<void> _pump(WidgetTester tester, Widget child, {bool dark = false}) =>
    tester.pumpWidget(
      MaterialApp(
        theme: dark ? AppTheme.dark : AppTheme.light,
        home: Scaffold(body: SingleChildScrollView(child: child)),
      ),
    );

void main() {
  group('timeAgo matches the web rules', () {
    for (final (ago, text) in [
      (const Duration(seconds: 30), 'Just now'),
      (const Duration(minutes: 5), '5 min ago'),
      (const Duration(hours: 2), '2 hr ago'),
      (const Duration(hours: 30), 'Yesterday'),
      (const Duration(days: 3), '3 days ago'),
    ]) {
      test(text, () => expect(timeAgo(_now.subtract(ago), now: _now), text));
    }
    test('a week or more shows the date', () {
      expect(timeAgo(DateTime(2026, 12, 14, 9), now: _now), 'Dec 14');
    });
    test('a clock slightly ahead never shows a negative time', () {
      expect(
        timeAgo(_now.add(const Duration(minutes: 2)), now: _now),
        'Just now',
      );
    });
  });

  for (final dark in [false, true]) {
    testWidgets('five rows, pills only on critical and alert dark=$dark', (
      tester,
    ) async {
      var opened = false;
      await _pump(
        tester,
        RecentActivityCard(
          now: _now,
          onSeeAll: () => opened = true,
          events: [
            _item(
              '1',
              ActivitySeverity.critical,
              const Duration(minutes: 5),
              actor: 'Ama Mensah',
              role: 'MUNICIPAL',
            ),
            _item('2', ActivitySeverity.alert, const Duration(hours: 2)),
            _item('3', ActivitySeverity.info, const Duration(hours: 30)),
            _item('4', ActivitySeverity.standard, const Duration(days: 3)),
            _item('5', ActivitySeverity.info, const Duration(days: 4)),
            _item('6', ActivitySeverity.info, const Duration(days: 5)),
          ],
        ),
        dark: dark,
      );
      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('Event 5'), findsOneWidget);
      expect(find.text('Event 6'), findsNothing);
      expect(find.text('Critical'), findsOneWidget);
      expect(find.text('Alert'), findsOneWidget);
      expect(find.text('Ama Mensah (Municipal) · 5 min ago'), findsOneWidget);
      expect(find.text('System · 2 hr ago'), findsOneWidget);
      await tester.tap(find.text('See all'));
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a note replaces the rows when activity is turned off', (
    tester,
  ) async {
    await _pump(
      tester,
      const RecentActivityCard(
        events: [],
        note:
            'A Super Admin has turned off activity history for Assembly Admins.',
      ),
    );
    expect(
      find.text(
        'A Super Admin has turned off activity history for Assembly Admins.',
      ),
      findsOneWidget,
    );
    expect(find.text('No activity yet.'), findsNothing);
    expect(find.text('See all'), findsNothing);
  });

  testWidgets('nothing yet', (tester) async {
    await _pump(tester, const RecentActivityCard(events: []));
    expect(find.text('No activity yet.'), findsOneWidget);
  });

  testWidgets('fits a 320 px phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 900),
            textScaler: TextScaler.linear(2),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              child: RecentActivityCard(
                now: _now,
                onSeeAll: () {},
                events: [
                  _item(
                    '1',
                    ActivitySeverity.critical,
                    const Duration(minutes: 5),
                    actor: 'Ama Mensah Owusu-Boateng',
                    role: 'MAINTENANCE',
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a note can carry its explanation behind the info icon', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: RecentActivityCard(
            events: [],
            note: 'Audit collection is off',
            noteInfo: 'Existing history stays.',
          ),
        ),
      ),
    );
    expect(find.text('Audit collection is off'), findsOneWidget);
    expect(find.text('Existing history stays.'), findsNothing);
    await tester.tap(find.byTooltip('About Audit collection'));
    await tester.pumpAndSettle();
    expect(find.text('Existing history stays.'), findsOneWidget);
  });
}
