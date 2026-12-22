import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/notification_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> mount(WidgetTester tester, Widget card) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: Center(child: card)),
    ),
  );

  testWidgets('the whole card opens it; chip and dot show', (tester) async {
    var opens = 0;
    await mount(
      tester,
      NotificationCard(
        title: 'Work has started',
        message: 'CV-1: Pothole on Ring Road',
        timeLabel: '28 min ago',
        unread: true,
        category: 'Report',
        onTap: () => opens++,
      ),
    );
    expect(find.text('Report'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^Unread')), findsWidgets);
    expect(find.byType(PopupMenuButton<String>), findsNothing);
    await tester.tap(find.text('CV-1: Pothole on Ring Road'));
    expect(opens, 1);
  });

  testWidgets('the quiet menu marks read and deletes', (tester) async {
    var toggles = 0, deletes = 0;
    await mount(
      tester,
      NotificationCard(
        title: 'Report received',
        message: 'CV-2: Drain',
        timeLabel: 'Yesterday',
        unread: false,
        onTap: () {},
        onToggleRead: () => toggles++,
        onDelete: () => deletes++,
      ),
    );
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark unread'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect((toggles, deletes), (1, 1));
  });
}
