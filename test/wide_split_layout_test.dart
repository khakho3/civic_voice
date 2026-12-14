import 'package:civic_voice/widgets/wide_split_layout.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(double width) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: width,
        child: const SingleChildScrollView(
          child: WideSplitLayout(
            spacing: 16,
            primary: [SizedBox(height: 40, child: Text('Alert'))],
            secondary: [SizedBox(height: 40, child: Text('Editor'))],
            primaryAfter: [SizedBox(height: 40, child: Text('History'))],
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('stacks alert, editor, history on narrow space', (tester) async {
    await tester.pumpWidget(_host(400));
    final a = tester.getTopLeft(find.text('Alert'));
    final e = tester.getTopLeft(find.text('Editor'));
    final h = tester.getTopLeft(find.text('History'));
    expect(a.dy < e.dy && e.dy < h.dy, isTrue);
    expect(a.dx, e.dx);
  });

  testWidgets('puts the editor beside the record on wide space', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(_host(1200));
    final a = tester.getTopLeft(find.text('Alert'));
    final e = tester.getTopLeft(find.text('Editor'));
    final h = tester.getTopLeft(find.text('History'));
    expect(e.dy, a.dy);
    expect(e.dx > a.dx, isTrue);
    expect(h.dx, a.dx);
    expect(h.dy > a.dy, isTrue);
    expect(tester.takeException(), isNull);
  });
}
