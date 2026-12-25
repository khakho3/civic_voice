import 'dart:async';

import 'package:civic_voice/services/live_reads.dart';
import 'package:civic_voice/services/screen_hold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ScreenHold hold;
  late int reads;
  late ValueNotifier<List<String>> rows;
  late List<String> server;

  setUp(() {
    reads = 0;
    server = [for (var i = 0; i < 60; i++) 'row $i'];
    rows = ValueNotifier([...server]);
  });

  /// Reads the way every directory does: through a request that
  /// [ScreenHold.duringLiveRead] wraps.
  LiveRead listRead({Duration answersIn = Duration.zero}) => LiveRead(
    topics: const {'reports'},
    hold: hold,
    read: () async {
      reads++;
      final answer = await hold.duringLiveRead(() async {
        final now = [...server];
        if (answersIn > Duration.zero) await Future<void>.delayed(answersIn);
        return now;
      });
      rows.value = answer;
    },
  );

  Future<void> open(WidgetTester tester, {bool field = false}) async {
    hold = ScreenHold(now: tester.binding.clock.now)..watch();
    addTearDown(hold.reset);
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [hold.observer],
        home: NotificationListener<ScrollNotification>(
          onNotification: hold.scrolled,
          child: Scaffold(
            appBar: field ? AppBar(title: const TextField()) : null,
            body: ValueListenableBuilder(
              valueListenable: rows,
              builder: (_, rows, _) => ListView.builder(
                itemCount: rows.length,
                itemBuilder: (_, i) => SizedBox(
                  key: ValueKey(rows[i]),
                  height: 80,
                  child: Text(rows[i]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('only a change it is about is read', (tester) async {
    await open(tester);
    final read = LiveRead(
      topics: const {'reports'},
      concerns: (changes) =>
          changes['reports'] == true ||
          (changes['reports']! as List).contains('mine'),
      hold: hold,
      read: () async => reads++,
    );
    read.hear({'alerts': true});
    read.hear({
      'reports': ['theirs'],
    });
    await tester.pump();
    expect(reads, 0);
    read.hear({
      'reports': ['mine'],
    });
    await tester.pump();
    expect(reads, 1);
    read.hear(null);
    await tester.pump();
    expect(reads, 2);
    read.end();
    read.hear(null);
    await tester.pump();
    expect(reads, 2);
  });

  testWidgets('changes that come during a read make one more', (tester) async {
    await open(tester);
    final read = listRead(answersIn: const Duration(seconds: 1));
    for (var i = 0; i < 5; i++) {
      read.hear(null);
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 3));
    expect(reads, 2);
  });

  testWidgets('waits for a finger, and for the list to settle', (tester) async {
    await open(tester);
    server.insert(0, 'new');
    final finger = await tester.startGesture(const Offset(200, 300));
    listRead().hear({'reports': true});
    await tester.pump(const Duration(seconds: 5));
    expect(reads, 0);
    await finger.up();
    await tester.pump(const Duration(milliseconds: 500));
    expect(reads, 0);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump();
    expect(find.text('new'), findsOneWidget);
  });

  testWidgets('a screen in use when the answer comes reads it again', (
    tester,
  ) async {
    await open(tester);
    listRead(
      answersIn: const Duration(milliseconds: 500),
    ).hear({'reports': true});
    await tester.pump(const Duration(milliseconds: 100));
    final finger = await tester.startGesture(const Offset(200, 300));
    server = ['later'];
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('row 0'), findsOneWidget);
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(reads, 2);
    expect(find.text('later'), findsOneWidget);
  });

  testWidgets('waits behind a dialog, a form and a save', (tester) async {
    await open(tester);
    final context = tester.element(find.text('row 0'));
    unawaited(
      showDialog<void>(context: context, builder: (_) => const Text('sure?')),
    );
    await tester.pump();
    listRead().hear(null);
    await tester.pump(const Duration(seconds: 5));
    expect(reads, 0);
    Navigator.of(context).pop();
    await tester.pump(const Duration(seconds: 1));
    expect(reads, 1);

    var typed = true;
    final release = hold.holdWhile(() => typed);
    listRead().hear(null);
    await tester.pump(const Duration(minutes: 20));
    expect(reads, 1);
    typed = false;
    await tester.pump(const Duration(seconds: 1));
    expect(reads, 2);
    release();

    final saving = Completer<void>();
    unawaited(hold.during(() => saving.future));
    listRead().hear(null);
    await tester.pump(const Duration(seconds: 5));
    expect(reads, 2);
    saving.complete();
    await tester.pump(const Duration(seconds: 1));
    expect(reads, 3);
  });

  testWidgets('waits a moment after typing', (tester) async {
    await open(tester, field: true);
    await tester.enterText(find.byType(TextField), 'dr');
    listRead().hear(null);
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), 'drain');
    await tester.pump(const Duration(milliseconds: 1200));
    expect(reads, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(reads, 1);
  });

  testWidgets('the row being read stays where it is', (tester) async {
    await open(tester);
    await tester.drag(find.byType(ListView), const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));
    final before = tester.getTopLeft(find.text('row 15'));
    server.insertAll(0, ['new a', 'new b']);
    listRead().hear({'reports': true});
    // Never seen out of its place, not even for one frame.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.getTopLeft(find.text('row 15')), before);
    }
    expect(rows.value.first, 'new a');

    server.removeRange(0, 4);
    await tester.pump(const Duration(seconds: 1));
    listRead().hear({'reports': true});
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(rows.value.first, 'row 2');
    expect(tester.getTopLeft(find.text('row 15')), before);
  });

  testWidgets('at the top, what is new shows at once', (tester) async {
    await open(tester);
    server.insert(0, 'new');
    listRead().hear({'reports': true});
    await tester.pump();
    await tester.pump();
    expect(find.text('new'), findsOneWidget);
  });

  testWidgets('a pull to refresh never waits', (tester) async {
    await open(tester);
    final finger = await tester.startGesture(const Offset(200, 300));
    server = ['pulled'];
    expect(await hold.duringLiveRead(() async => server), ['pulled']);
    await finger.up();
    await tester.pump(const Duration(seconds: 1));
  });
}
