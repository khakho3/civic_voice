import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/app_cache_service.dart';
import 'package:civic_voice/services/mock_auth_service.dart';
import 'package:civic_voice/services/notification_directory.dart';
import 'package:civic_voice/services/session_actions.dart';
import 'package:civic_voice/widgets/signing_out_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stands in for any account screen: it shows a failure once the session it
/// reads from is gone, as the Ministry and Admin screens do.
class _AccountScreen extends StatelessWidget {
  const _AccountScreen();

  @override
  Widget build(BuildContext context) => Scaffold(
    body: ValueListenableBuilder<int>(
      valueListenable: MockAuthService().changes,
      builder: (context, _, _) => Center(
        child: MockAuthService().getCurrentRole() == null
            ? const Text('Could not load')
            : TextButton(
                onPressed: () => signOut(context),
                child: const Text('Log Out'),
              ),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppCacheService.instance.initialize(accountId: 'staff-fixture');
    await NotificationDirectory.instance.initialize();
    await MockAuthService().initialize();
    final original = ApiClient.baseUrl;
    ApiClient.baseUrl = 'http://127.0.0.1:1';
    addTearDown(() => ApiClient.baseUrl = original);
  });

  for (final role in AppRole.values) {
    testWidgets('signing out as ${role.name} never flashes a failure', (
      tester,
    ) async {
      await MockAuthService().selectRole(role);
      await tester.pumpWidget(
        MaterialApp(
          home: const _AccountScreen(),
          routes: {'/login': (_) => const Scaffold(body: Text('Login page'))},
        ),
      );

      await tester.tap(find.text('Log Out'));
      // Look at every frame until Login has fully taken over.
      var covered = false;
      for (var frame = 0; frame < 60; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(find.text('Could not load'), findsNothing);
        covered = covered || find.byType(SigningOutView).evaluate().isNotEmpty;
      }

      expect(find.text('Login page'), findsOneWidget);
      expect(find.byType(SigningOutView), findsNothing);
      expect(covered, isTrue);
      expect(MockAuthService().getCurrentRole(), isNull);
    });
  }
}
