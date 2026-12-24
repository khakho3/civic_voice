import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/widgets/app_dropdown_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _keyboard = 320.0;

// `skipOffstage: false` because the row that owns the open menu can be scrolled
// out of view while the menu itself is on the screen; [_onScreen] checks that.
Finder get _search => find.byWidgetPredicate(
  (w) => w is TextField && w.decoration?.hintText == 'Search…',
  skipOffstage: false,
);
Finder _text(String text) => find.text(text, skipOffstage: false);

/// Whether a finger at the middle of [finder] reaches it.
bool _onScreen(WidgetTester tester, Finder finder) => tester
    .hitTestOnBinding(tester.getCenter(finder))
    .path
    .any((entry) => entry.target == tester.renderObject(finder));

/// The menu's own surface.
Rect _menu(WidgetTester tester) => tester.getRect(
  find
      .ancestor(
        of: _search,
        matching: find.byType(Material, skipOffstage: false),
      )
      .at(1),
);

/// Slides the keyboard to [height], a few steps on the way as a phone does.
Future<void> _slideKeyboard(WidgetTester tester, double height) async {
  final from = tester.view.viewInsets.bottom;
  for (var i = 1; i <= 4; i++) {
    tester.view.viewInsets = FakeViewPadding(
      bottom: from + (height - from) * i / 4,
    );
    await tester.pump(const Duration(milliseconds: 16));
  }
  await tester.pumpAndSettle();
}

class _Field extends StatefulWidget {
  const _Field();
  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  int? value;
  @override
  Widget build(BuildContext context) => AppDropdownField<int>(
    label: 'Assembly',
    hint: 'Select assembly',
    value: value,
    items: [
      for (var i = 0; i < 40; i++)
        AppDropdownItem(value: i, label: 'Assembly $i'),
    ],
    onChanged: (next) => setState(() => value = next),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  required Size size,
  required Widget home,
  double banner = 0,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 24);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      builder: (context, child) => Column(
        children: [
          SizedBox(height: banner),
          Expanded(child: child!),
        ],
      ),
      home: home,
    ),
  );
}

void main() {
  for (final size in const [Size(320, 568), Size(412, 917)]) {
    for (final resizes in [true, false]) {
      for (final part in [0.1, 0.5, 0.95]) {
        testWidgets(
          'menu stays in front of the keyboard: $size, page resizes=$resizes, '
          'field at $part',
          (tester) async {
            await _pump(
              tester,
              size: size,
              home: Scaffold(
                resizeToAvoidBottomInset: resizes,
                // Tall enough that opening the keyboard does not move it.
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    SizedBox(height: (size.height - 140) * part),
                    const _Field(),
                    const SizedBox(height: 900),
                  ],
                ),
              ),
            );
            await tester.tap(find.text('Select assembly'));
            await tester.pumpAndSettle();
            await _slideKeyboard(tester, _keyboard);

            final free = size.height - _keyboard;
            var menu = _menu(tester);
            expect(menu.bottom, lessThanOrEqualTo(free));
            expect(menu.top, greaterThanOrEqualTo(24));

            // Typing shortens the list and leaves the search field in place.
            final field = tester.getRect(_search);
            await tester.enterText(_search, 'Assembly 37');
            await tester.pumpAndSettle();
            expect(tester.getRect(_search), field);
            final result = _text('Assembly 37').last;
            expect(tester.getRect(result).bottom, lessThan(free));
            expect(_onScreen(tester, result), isTrue);
            expect(_menu(tester).height, lessThan(menu.height));

            await tester.enterText(_search, 'nowhere');
            await tester.pumpAndSettle();
            expect(tester.getRect(_search), field);
            expect(tester.getRect(_text('No matches')).bottom, lessThan(free));

            await tester.enterText(_search, '37');
            await tester.pumpAndSettle();
            await tester.tap(_text('Assembly 37'));
            await tester.pumpAndSettle();
            expect(_search, findsNothing);
            expect(_text('Assembly 37'), findsOneWidget);
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }

  testWidgets('never jumps to the other side while the keyboard slides', (
    tester,
  ) async {
    await _pump(
      tester,
      size: const Size(412, 917),
      home: const Scaffold(
        body: Padding(
          padding: EdgeInsets.fromLTRB(16, 430, 16, 0),
          child: SingleChildScrollView(child: _Field()),
        ),
      ),
    );
    await tester.tap(find.text('Select assembly'));
    await tester.pumpAndSettle();
    final trigger = tester.getRect(find.byType(_Field));
    final resting = _menu(tester);
    expect(resting.top, closeTo(trigger.bottom + 4, 0.1));

    var last = resting.top;
    for (var inset = 20.0; inset <= _keyboard; inset += 20) {
      tester.view.viewInsets = FakeViewPadding(bottom: inset);
      await tester.pump();
      final top = _menu(tester).top;
      expect(last - top, inInclusiveRange(0, 20.1));
      last = top;
    }
    await _slideKeyboard(tester, 0);
    expect(_menu(tester), resting);
  });

  testWidgets('inside a bottom sheet, under a banner', (tester) async {
    await _pump(
      tester,
      size: const Size(360, 640),
      banner: 60,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => const Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [_Field(), SizedBox(height: 120)],
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select assembly'));
    await tester.pumpAndSettle();
    await _slideKeyboard(tester, _keyboard);
    final menu = _menu(tester);
    expect(menu.bottom, lessThanOrEqualTo(640 - _keyboard));
    expect(menu.top, greaterThanOrEqualTo(60));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a tap outside closes the menu', (tester) async {
    await _pump(
      tester,
      size: const Size(412, 917),
      home: const Scaffold(body: Center(child: _Field())),
    );
    await tester.tap(find.text('Select assembly'));
    await tester.pumpAndSettle();
    expect(_search, findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(_search, findsNothing);
  });
}
