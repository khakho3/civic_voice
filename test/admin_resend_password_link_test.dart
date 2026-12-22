import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/models/admin_role_management_data.dart';
import 'package:civic_voice/features/admin/models/admin_user_management_data.dart';
import 'package:civic_voice/features/admin/screens/admin_user_details_screen.dart';
import 'package:civic_voice/features/admin/services/admin_user_directory.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/mock_auth_service.dart';

AdminUserItem staff({
  AppRole role = AppRole.maintenanceTeam,
  AdminUserStatus status = AdminUserStatus.active,
  String apiId = 'worker-record',
}) => AdminUserItem(
  apiId: apiId,
  name: 'Actual Worker',
  phone: '+233200000002',
  role: role,
  status: status,
  userId: 'MNT-WORKER',
  lastSignIn: null,
  accountCreated: DateTime(2026, 10, 2),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final directory = AdminUserDirectory.instance;
  final calls = <String>[];
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await MockAuthService().initialize();
    await MockAuthService().selectRole(
      AppRole.systemAdministrator,
      adminTier: AdminTier.superAdmin,
    );
    calls.clear();
    directory.currentApiUserId = 'owner-record';
    directory.firebaseAvailableForTesting = true;
    directory.tokenProviderForTesting = () async => 'fixture';
  });
  tearDown(() async {
    directory.invalidateAndClear();
    directory.firebaseAvailableForTesting = null;
    directory.tokenProviderForTesting = null;
    directory.sendPasswordLinkForTesting = null;
    await MockAuthService().clearUser();
  });

  Future<void> open(WidgetTester tester, AdminUserItem user) async {
    tester.view.physicalSize = const Size(412, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: AdminUserDetailsScreen(user: user),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Resend link asks first, then sends a new link for a staff account',
    (tester) async {
      directory.sendPasswordLinkForTesting = (id, token) async {
        calls.add('$id:$token');
        return {'sent': true, 'expiresAt': '2026-12-24T12:00:00Z'};
      };
      await open(tester, staff());
      await tester.ensureVisible(find.text('Resend link'));
      await tester.tap(find.text('Resend link'));
      await tester.pumpAndSettle();
      expect(find.text('Send a new set-password link?'), findsOneWidget);
      expect(
        find.textContaining(
          'Actual Worker gets a new link by SMS at +233200000002',
        ),
        findsOneWidget,
      );
      expect(calls, isEmpty);
      await tester.tap(find.text('Send link'));
      await tester.pumpAndSettle();
      expect(calls, ['worker-record:fixture']);
      expect(
        find.text(
          'New link sent to Actual Worker. Any earlier link no longer works.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets('a failed SMS says so', (tester) async {
    directory.sendPasswordLinkForTesting = (_, _) async =>
        throw const ApiException(
          statusCode: 502,
          message: 'The SMS could not be sent. Try again.',
        );
    await open(tester, staff());
    await tester.ensureVisible(find.text('Resend link'));
    await tester.tap(find.text('Resend link'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send link'));
    await tester.pumpAndSettle();
    expect(find.text('The SMS could not be sent. Try again.'), findsOneWidget);
  });

  testWidgets(
    'not offered for citizens, inactive accounts or your own account',
    (tester) async {
      for (final user in [
        staff(role: AppRole.citizen),
        staff(status: AdminUserStatus.inactive),
        staff(apiId: 'owner-record'),
      ]) {
        await open(tester, user);
        expect(find.text('Resend link'), findsNothing, reason: user.toString());
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}
