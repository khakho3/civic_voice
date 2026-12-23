import 'dart:io';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/municipal/widgets/municipal_scaffold.dart';
import 'package:civic_voice/widgets/app_message.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The visible bar, without its margin.
Finder get _bar => find
    .descendant(of: find.byType(SnackBar).last, matching: find.byType(Material))
    .first;

void _size(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Widget _shell({VoidCallback? Function(BuildContext)? onTap}) => Builder(
  builder: (context) => MunicipalScaffold(
    selectedTab: MunicipalTab.dashboard,
    onTabSelected: (_) => onTap?.call(context)?.call(),
    body: const TextField(),
  ),
);

Future<BuildContext> _pump(
  WidgetTester tester,
  Widget home, {
  ThemeData? theme,
}) async {
  await tester.pumpWidget(
    MaterialApp(theme: theme ?? AppTheme.light, home: home),
  );
  await tester.pumpAndSettle();
  return tester.element(find.byType(TextField));
}

void main() {
  for (final (theme, name, fill, ink) in [
    (AppTheme.light, 'light', AppColorsLight.surfaceInverse, 0xFFFAFAFA),
    (AppTheme.dark, 'dark', AppColorsDark.primaryText, 0xFF171717),
  ]) {
    for (final (tone, icon, seconds) in [
      (AppMessageTone.success, AppIcons.success, 4),
      (AppMessageTone.info, AppIcons.info, 4),
      (AppMessageTone.error, AppIcons.error, 8),
      (AppMessageTone.warning, AppIcons.warning, 8),
    ]) {
      testWidgets('$name ${tone.name} has its icon, colours and time', (
        tester,
      ) async {
        final context = await _pump(
          tester,
          const Scaffold(body: TextField()),
          theme: theme,
        );
        showAppMessage(context, 'Something happened.', tone: tone);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        final glyph = tester.widget<Icon>(find.byIcon(icon));
        expect(glyph.color, Color(ink));
        expect(glyph.size, 24);
        expect(tester.widget<Material>(_bar).color, fill);
        expect(tester.getSize(_bar).height, 56);

        await tester.pump(Duration(seconds: seconds, milliseconds: -400));
        expect(find.text('Something happened.'), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pumpAndSettle();
        expect(find.text('Something happened.'), findsNothing);
      });
    }
  }

  testWidgets('a new message replaces the one showing and drops the queue', (
    tester,
  ) async {
    final context = await _pump(tester, const Scaffold(body: TextField()));
    for (final text in ['First.', 'Second.', 'Third.']) {
      showAppMessage(context, text, tone: AppMessageTone.info);
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();
    expect(find.text('Third.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('an action stays until it is used', (tester) async {
    final context = await _pump(tester, const Scaffold(body: TextField()));
    var copied = 0;
    showAppMessage(
      context,
      'Could not share.',
      tone: AppMessageTone.error,
      action: SnackBarAction(label: 'Copy', onPressed: () => copied++),
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(_bar).height, 56);
    await tester.pump(const Duration(seconds: 30));
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(copied, 1);
    expect(find.text('Could not share.'), findsNothing);
  });

  testWidgets('is announced to screen readers, without naming the icon', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final context = await _pump(tester, const Scaffold(body: TextField()));
    showAppMessage(context, 'Saved.', tone: AppMessageTone.success);
    await tester.pumpAndSettle();
    final node = tester.getSemantics(find.text('Saved.'));
    expect(node, isSemantics(label: 'Saved.', isLiveRegion: true));
    handle.dispose();
  });

  testWidgets('sits 24 above the bottom nav, which stays tappable', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    tester.view.padding = const FakeViewPadding(bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(bottom: 34);
    var taps = 0;
    final context = await _pump(
      tester,
      _shell(
        onTap: (_) =>
            () => taps++,
      ),
    );
    showAppMessage(context, 'Saved.', tone: AppMessageTone.success);
    await tester.pumpAndSettle();
    expect(tester.getRect(_bar), const Rect.fromLTRB(16, 650, 374, 706));
    await tester.tap(find.text('Inbox'));
    expect(taps, 1);
  });

  testWidgets('clears the keyboard, whether or not the page resizes', (
    tester,
  ) async {
    _size(tester, const Size(390, 844));
    for (final home in [_shell(), const Scaffold(body: TextField())]) {
      tester.view.viewInsets = FakeViewPadding.zero;
      final context = await _pump(tester, home);
      showAppMessage(context, 'Saved.', tone: AppMessageTone.success);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      expect(tester.getRect(_bar).bottom, 844 - 300 - 24);
      ScaffoldMessenger.of(context).removeCurrentSnackBar();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('sits beside the sidebar on wide screens, at most 768 wide', (
    tester,
  ) async {
    _size(tester, const Size(1280, 800));
    final context = await _pump(tester, _shell());
    showAppMessage(context, 'Saved.', tone: AppMessageTone.success);
    await tester.pumpAndSettle();
    final rect = tester.getRect(_bar);
    expect(rect.width, 768);
    expect(rect.left, greaterThan(232 + 32));
    expect(rect.bottom, 800 - 24);
  });

  testWidgets('moves above the nav of the page it lands on', (tester) async {
    _size(tester, const Size(390, 844));
    final context = await _pump(tester, const Scaffold(body: TextField()));
    showAppMessage(context, 'Saved.', tone: AppMessageTone.success);
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute<void>(builder: (_) => _shell()));
    await tester.pumpAndSettle();
    expect(tester.getRect(_bar).bottom, 844 - 80 - 24);
  });

  test('no screen builds its own SnackBar', () {
    final strays = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where(
          (file) =>
              file.path.endsWith('.dart') &&
              !file.path.endsWith('app_message.dart') &&
              RegExp(
                r'showSnackBar|\bSnackBar\(',
              ).hasMatch(file.readAsStringSync()),
        )
        .map((file) => file.path);
    expect(strays, isEmpty, reason: 'Use showAppMessage instead.');
  });
}
