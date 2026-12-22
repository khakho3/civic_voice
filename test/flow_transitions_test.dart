import 'package:civic_voice/core/theme/app_motion.dart';
import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/main.dart' show AppRoutes;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each flow gets its own transition, by route path', () {
    expect(
      FlowTransitions.of(AppRoutes.citizenPhotoUpload),
      FlowTransition.step,
    );
    expect(
      FlowTransitions.of('${AppRoutes.maintenanceUpdateProgress}?task=t1'),
      FlowTransition.step,
    );
    expect(
      FlowTransitions.of(AppRoutes.citizenReportSubmitted),
      FlowTransition.success,
    );
    expect(
      FlowTransitions.of(AppRoutes.maintenanceTaskCompleted),
      FlowTransition.success,
    );
    expect(FlowTransitions.of(AppRoutes.biometricLock), FlowTransition.calm);
    expect(FlowTransitions.of(AppRoutes.login), FlowTransition.calm);
    expect(
      FlowTransitions.of(AppRoutes.citizenReportTracking),
      FlowTransition.drillIn,
    );
    expect(FlowTransitions.of(null), FlowTransition.drillIn);
  });

  test('every step and success path is a real route', () {
    const all = <String>{
      AppRoutes.citizenCreateReport,
      AppRoutes.citizenLocationPicker,
      AppRoutes.citizenPhotoUpload,
      AppRoutes.citizenReviewReport,
      AppRoutes.registration,
      AppRoutes.forgotPassword,
      AppRoutes.forcePasswordReset,
      AppRoutes.changePassword,
      AppRoutes.municipalAssignTeam,
      AppRoutes.municipalVerification,
      AppRoutes.maintenanceUpdateProgress,
      AppRoutes.adminCreateUser,
      AppRoutes.adminMaintenanceTeamForm,
      AppRoutes.citizenReportSubmitted,
      AppRoutes.maintenanceTaskCompleted,
      AppRoutes.biometricLock,
      AppRoutes.welcome,
      AppRoutes.login,
    };
    expect({
      ...FlowTransitions.stepRoutes,
      ...FlowTransitions.successRoutes,
      ...FlowTransitions.calmRoutes,
    }, all);
  });

  for (final (name, label) in [
    (AppRoutes.citizenPhotoUpload, 'step'),
    (AppRoutes.citizenReportSubmitted, 'success'),
    (AppRoutes.login, 'calm'),
    ('/other', 'drill-in'),
  ]) {
    testWidgets('a $label route animates in and settles', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  settings: RouteSettings(name: name),
                  builder: (_) => const Scaffold(body: Text('next')),
                ),
              ),
              child: const Text('go'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 150));
      expect(find.text('next'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('next'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
