import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/screens/admin_profile_screen.dart';
import 'package:civic_voice/features/authentication/screens/about_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_profile_screen.dart';
import 'package:civic_voice/features/citizen/screens/citizen_tab_routes.dart';
import 'package:civic_voice/features/maintenance/screens/profile_screen.dart'
    as maintenance;
import 'package:civic_voice/features/ministry/screens/ministry_profile_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_profile_screen.dart';
import 'package:civic_voice/services/maintenance_status_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';

void main() {
  PackageInfo loadPackageInfo() => PackageInfo(
    appName: 'CivicVoice',
    packageName: 'com.eraaxis.civic_voice',
    version: '1.2.3',
    buildNumber: '45',
  );

  testWidgets('About screen shows the approved copy and live version', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(428, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AboutScreen(packageInfoLoader: () async => loadPackageInfo()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(Image), findsOneWidget);
    expect(
      find.text(
        'A direct line between citizens and the assemblies that serve them.',
      ),
      findsOneWidget,
    );
    // Dec 22 redesign: three steps and one short line on the principle.
    for (final step in ['Report', 'Track', 'Resolved']) {
      expect(find.text(step), findsOneWidget);
    }
    expect(
      find.textContaining('Every report is judged on its evidence'),
      findsOneWidget,
    );
    expect(find.text('Privacy Notice'), findsOneWidget);
    expect(find.textContaining('\u2014'), findsNothing);
    expect(find.text('Team and thanks'), findsOneWidget);
    // With no support contact set there are no help rows to offer.
    expect(find.text('Contact support'), findsNothing);
    expect(find.text('Version 1.2.3 (45)'), findsOneWidget);
    expect(find.textContaining('https://'), findsNothing);

    await tester.tap(find.text('Team and thanks'));
    await tester.pumpAndSettle();
    for (final name in [
      'Kingsley Anorful',
      'Amoako Kingsben Ofosu',
      'Abdul Aziz Hassan',
      'Abdul Latif Osmani Sani',
      'Francis Kekeli Afun',
      'Mark Kofi Amoani Mensah',
      'ERA AXIS',
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text('With thanks to'), findsOneWidget);
    expect(find.textContaining('\u2014'), findsNothing);
  });

  testWidgets('About shows help rows once a support contact is set', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(428, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final support = MaintenanceStatusService.instance.supportContact;
    support.value = (email: 'help@example.com', phone: '+233 30 000 0000');
    addTearDown(() => support.value = null);

    final launched = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AboutScreen(
          packageInfoLoader: () async => loadPackageInfo(),
          linkLauncher: (uri) async {
            launched.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Contact support'));
    await tester.tap(find.text('Call support'));
    await tester.tap(find.text('Report a problem'));
    await tester.pumpAndSettle();

    expect(launched[0], Uri(scheme: 'mailto', path: 'help@example.com'));
    expect(launched[1], Uri(scheme: 'tel', path: '+233300000000'));
    expect(launched[2].scheme, 'mailto');
    expect(launched[2].path, 'help@example.com');
    expect(launched[2].query, contains('1.2.3'));
  });

  testWidgets('About links launch their clean public URLs', (tester) async {
    tester.view.physicalSize = const Size(428, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final launched = <Uri>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AboutScreen(
          packageInfoLoader: () async => loadPackageInfo(),
          linkLauncher: (uri) async {
            launched.add(uri);
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Team and thanks'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kingsley Anorful'));
    await tester.tap(find.text('Mark Kofi Amoani Mensah'));
    await tester.tap(find.text('ERA AXIS'));
    await tester.pump();

    expect(launched, [
      Uri.parse('https://www.linkedin.com/in/kingsley-anorful-9070a3350'),
      Uri.parse('https://www.linkedin.com/in/mark-kofi-amoani-mensah-7a7072b1'),
      Uri.parse('https://eraaxis.com'),
    ]);
    expect(launched.every((uri) => !uri.hasQuery), isTrue);
  });

  testWidgets('About header back arrow invokes its callback', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AboutScreen(
          onBack: () => tapped = true,
          packageInfoLoader: () async => loadPackageInfo(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(AppIcons.back));

    expect(tapped, isTrue);
  });

  group('role profiles expose About CivicVoice', () {
    Future<void> expectAboutAction(
      WidgetTester tester,
      Widget Function(VoidCallback onAbout) buildScreen,
    ) async {
      tester.view.physicalSize = const Size(428, 3000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: buildScreen(() => tapped = true),
        ),
      );
      await tester.pumpAndSettle();

      final action = find.text('About CivicVoice');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pump();

      // About CivicVoice sits in an untitled group: no "About" heading.
      expect(find.text('About'), findsNothing);
      expect(tapped, isTrue);
    }

    testWidgets('Admin', (tester) async {
      await expectAboutAction(
        tester,
        (onAbout) => AdminProfileScreen(onAbout: onAbout),
      );
    });

    testWidgets('Municipal', (tester) async {
      await expectAboutAction(
        tester,
        (onAbout) => MunicipalProfileScreen(onAbout: onAbout),
      );
    });

    testWidgets('Ministry', (tester) async {
      await expectAboutAction(
        tester,
        (onAbout) => MinistryProfileScreen(onAbout: onAbout),
      );
    });

    testWidgets('Maintenance', (tester) async {
      await expectAboutAction(
        tester,
        (onAbout) => maintenance.ProfileScreen(onAbout: onAbout),
      );
    });

    testWidgets('Citizen', (tester) async {
      await expectAboutAction(
        tester,
        (onAbout) => CitizenProfileScreen(onAbout: onAbout),
      );
    });
  });

  testWidgets('Citizen bottom-tab profile opens About CivicVoice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(428, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        routes: {
          '/about': (_) =>
              AboutScreen(packageInfoLoader: () async => loadPackageInfo()),
        },
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () =>
                  Navigator.of(context).push(citizenProfileTabRoute(context)),
              child: const Text('Open Profile'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Profile'));
    await tester.pumpAndSettle();

    final aboutAction = find.text('About CivicVoice');
    await tester.ensureVisible(aboutAction);
    await tester.tap(aboutAction);
    await tester.pumpAndSettle();

    expect(find.byType(AboutScreen), findsOneWidget);
    expect(
      find.text(
        'A direct line between citizens and the assemblies that serve them.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
