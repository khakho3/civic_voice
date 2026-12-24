import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/steady_keyboard.dart';
import 'package:civic_voice/features/admin/screens/admin_user_management_screen.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:civic_voice/features/admin/models/admin_user_management_data.dart';
import 'package:civic_voice/features/authentication/screens/login_screen.dart';
import 'package:civic_voice/features/citizen/models/civic_report.dart';
import 'package:civic_voice/features/citizen/screens/citizen_reports_screen.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/features/maintenance/screens/assigned_tasks_screen.dart';
import 'package:civic_voice/features/ministry/screens/ministry_reports_screen.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_inbox_screen.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Moves the keyboard to [height] the way a phone does: it also covers the
/// home indicator, so the bottom padding goes with it.
void _keyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  tester.view.padding = FakeViewPadding(
    top: 40,
    bottom: (24 - height).clamp(0, 24),
  );
}

void _phone(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 850);
  tester.view.devicePixelRatio = 1;
  tester.view.viewPadding = const FakeViewPadding(top: 40, bottom: 24);
  _keyboard(tester, 0);
  addTearDown(tester.view.reset);
}

Future<void> _show(WidgetTester tester, Widget page) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    builder: (_, child) => SteadyKeyboard(child: child!),
    home: page,
  ),
);

/// How many widgets were built again in the next frame.
Future<int> _rebuilt(WidgetTester tester) async {
  var count = 0;
  debugOnRebuildDirtyWidget = (_, _) => count++;
  await tester.pump(const Duration(milliseconds: 16));
  debugOnRebuildDirtyWidget = null;
  return count;
}

void main() {
  final pages = <String, Widget>{
    'Municipal': const MunicipalInboxScreen(),
    'Admin': const AdminUserManagementScreen(),
    'Maintenance': const AssignedTasksScreen(),
    'Ministry': const MinistryReportsScreen(),
    'Citizen': const CitizenReportsScreen(),
    'Sign in': const LoginScreen(),
  };

  setUp(() {
    final municipal = MunicipalReportDirectory.instance.reports;
    final citizen = ReportCrudService.instance.reports;
    final users = AdminUserDirectory.instance;
    final before = (
      municipal.value,
      citizen.value,
      users.users.value,
      users.hasLiveSnapshot,
      users.state.value,
    );
    addTearDown(() {
      municipal.value = before.$1;
      citizen.value = before.$2;
      users.users.value = before.$3;
      users.hasLiveSnapshot = before.$4;
      users.state.value = before.$5;
    });
    municipal.value = [
      for (var i = 0; i < 30; i++)
        IncomingReportItem.fromApi({
          'id': 'record-$i',
          'publicReference': 'CV-$i',
          'title': 'Blocked drain $i',
          'description': 'Water on the road.',
          'location': 'Community Road',
          'category': 'Sanitation',
          'status': 'SUBMITTED',
          'createdAt': '2026-12-01T09:00:00.000Z',
          'citizen': {'fullName': 'Test Citizen', 'phone': '+233500000000'},
        }),
    ];
    citizen.value = [
      for (var i = 0; i < 30; i++)
        CivicReport(
          title: 'Report $i',
          location: 'Osu',
          timeLabel: '2 hours ago',
          status: ReportStatus.submitted,
        ),
    ];
    users.users.value = mockAdminUsers();
    users.hasLiveSnapshot = true;
    users.state.value = AdminUserDirectoryState.loaded;
  });

  for (final MapEntry(key: role, value: page) in pages.entries) {
    testWidgets('$role: a moving keyboard does not rebuild the page', (
      tester,
    ) async {
      _phone(tester);
      await _show(tester, page);
      await tester.pumpAndSettle();
      _keyboard(tester, 30);
      await tester.pump(const Duration(milliseconds: 16));
      for (final height in [90.0, 180.0, 260.0, 300.0]) {
        _keyboard(tester, height);
        // The framework's own Scaffold and Scrollable take about fifty. The
        // page with its rows is several hundred.
        expect(await _rebuilt(tester), lessThan(90), reason: 'at $height');
      }
      await tester.pumpAndSettle();
    });
  }

  testWidgets('pages hear the height the keyboard ends at, then that it left', (
    tester,
  ) async {
    _phone(tester);
    final heard = <(double, double)>[];
    await _show(
      tester,
      Builder(
        builder: (context) {
          heard.add((
            SteadyKeyboard.insetOf(context),
            SteadyKeyboard.paddingOf(context).bottom,
          ));
          return const SizedBox();
        },
      ),
    );
    Future<void> slide(List<double> heights) async {
      for (final height in heights) {
        _keyboard(tester, height);
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pumpAndSettle();
    }

    expect(heard, [(0, 24)]);
    await slide([12, 120, 250, 310]);
    // The first time its height is a guess that is never too small.
    expect(heard, hasLength(3));
    expect(heard[1].$1, greaterThanOrEqualTo(310));
    expect(heard.last, (310, 0));

    heard.clear();
    await slide([250, 120, 12, 0]);
    expect(heard, [(0, 24)]);

    heard.clear();
    await slide([12, 120, 250, 310]);
    expect(heard, [(310, 0)], reason: 'known by now');
  });

  testWidgets('what travels with the keyboard follows every step', (
    tester,
  ) async {
    _phone(tester);
    var built = 0;
    await _show(
      tester,
      KeyboardPadding(
        child: Builder(
          builder: (_) {
            built++;
            return const SizedBox.expand();
          },
        ),
      ),
    );
    for (final height in [50.0, 200.0, 300.0]) {
      _keyboard(tester, height);
      await tester.pump();
      expect(tester.getSize(find.byType(SizedBox).last).height, 850 - height);
    }
    expect(built, 1);
    await tester.pumpAndSettle();
  });
}
