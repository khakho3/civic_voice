import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/widgets/assembly_admin_powers_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _data(bool deactivate) => {
  'assemblyAdminPowers': [
    {
      'id': 'createStaff',
      'title': 'Create staff accounts',
      'label': 'Create Municipal and Maintenance accounts',
      'on': true,
    },
    {
      'id': 'deactivateStaff',
      'title': 'Switch staff on or off',
      'label': 'Switch local staff accounts on or off',
      'on': deactivate,
    },
  ],
};

void main() {
  Future<void> pump(
    WidgetTester tester, {
    required Future<Map<String, dynamic>> Function(Map<String, bool>) save,
  }) async {
    var powers = AssemblyAdminPower.listFrom(_data(false))!;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: StatefulBuilder(
              builder: (context, setState) => AssemblyAdminPowersCard(
                powers: powers,
                save: save,
                onSaved: (value) => setState(() => powers = value),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('turning a power on needs ALLOW typed, then saves', (
    tester,
  ) async {
    final saved = <Map<String, bool>>[];
    await pump(
      tester,
      save: (changes) async {
        saved.add(changes);
        return _data(true);
      },
    );
    expect(find.text('Assembly Admin powers'), findsOneWidget);
    expect(find.text('Switch local staff accounts on or off'), findsOneWidget);
    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    expect(find.text('Type ALLOW to confirm'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'allow');
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Allow'));
    await tester.pumpAndSettle();
    expect(saved, [
      {'deactivateStaff': true},
    ]);
    expect(tester.widget<Switch>(find.byType(Switch).at(1)).value, isTrue);
  });

  testWidgets('turning a power off is a plain confirm', (tester) async {
    final saved = <Map<String, bool>>[];
    await pump(
      tester,
      save: (changes) async {
        saved.add(changes);
        return {};
      },
    );
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Turn off'));
    await tester.pumpAndSettle();
    expect(saved, [
      {'createStaff': false},
    ]);
  });
}
