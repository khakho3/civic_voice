import 'dart:async';
import 'dart:convert';

import 'package:civic_voice/services/live_updates.dart';
import 'package:flutter_test/flutter_test.dart';

/// A server that says what the test tells it to.
class _Server {
  final gaps = <int>[];
  final links = <_Link>[];
  int status = 200;
  String? code;
  bool silent = false;

  Future<LiveReply> open(int gap, LiveCancel cancel) async {
    gaps.add(gap);
    if (silent) return Completer<LiveReply>().future;
    final link = _Link();
    links.add(link);
    return LiveReply(
      status: status,
      code: code,
      bytes: link.bytes.stream,
      close: () => link.closed = true,
    );
  }

  _Link get last => links.last;
}

class _Link {
  final bytes = StreamController<List<int>>();
  bool closed = false;
  void raw(String text) => bytes.add(utf8.encode(text));
  void say(String event, Object data) =>
      raw('event: $event\ndata: ${jsonEncode(data)}\n\n');
  void ready({bool resync = false}) =>
      say('ready', {'resync': resync, 'heartbeatMs': 25000});
  void changed(Map<String, Object> topics) =>
      say('changed', {'topics': topics});
  void end(String reason) => say('end', {'reason': reason});
}

void main() {
  late _Server server;
  late LiveUpdates live;
  late List<LiveChanges> heard;
  late int rechecks;

  void setUpLive(WidgetTester tester) {
    server = _Server();
    heard = [];
    rechecks = 0;
    live = LiveUpdates(
      open: server.open,
      random: () => 1,
      now: tester.binding.clock.now,
      recheckAccount: () async => rechecks++,
    )..subscribe(heard.add);
    addTearDown(live.stop);
  }

  testWidgets('passes on what changed, however the bytes are cut', (
    tester,
  ) async {
    setUpLive(tester);
    live.follow('a');
    await tester.pump();
    expect(live.live, isFalse);
    server.last.ready();
    await tester.pump();
    expect(live.live, isTrue);

    final text =
        ': still here\n\nevent: changed\ndata: '
        '${jsonEncode({
          'topics': {
            'reports': ['r1'],
          },
        })}\n\n';
    for (final part in text.split('')) {
      server.last.raw(part);
    }
    await tester.pump();
    expect(heard, [
      {
        'reports': ['r1'],
      },
    ]);
    server.last
      ..raw('event: changed\ndata: {oops\n\n')
      ..say('later', {'topics': true});
    await tester.pump();
    expect(heard, hasLength(1));
    live.stop();
  });

  testWidgets('keeps account news to itself and spreads news for everyone', (
    tester,
  ) async {
    setUpLive(tester);
    live.follow('a');
    await tester.pump();
    server.last
      ..ready()
      ..changed({'account': true, 'status': true, 'alerts': true});
    await tester.pump();
    expect(rechecks, 1);
    expect(heard, [
      {'alerts': true},
    ]);
    await tester.pump(const Duration(milliseconds: 1500));
    expect(heard.last, {'status': true});
    live.stop();
  });

  testWidgets('sign-out closes at once and nothing more is heard', (
    tester,
  ) async {
    setUpLive(tester);
    live.follow('a');
    await tester.pump();
    server.last
      ..ready()
      ..changed({'status': true});
    await tester.pump();
    live.follow(null);
    expect(server.last.closed, isTrue);
    server.last.changed({'reports': true});
    await tester.pump(const Duration(minutes: 5));
    expect(heard, isEmpty);
    expect(server.links, hasLength(1));

    live.follow('b');
    live.follow('b');
    await tester.pump();
    expect(server.links, hasLength(2));
    live.stop();
  });

  testWidgets('lets go in the background and catches up on return', (
    tester,
  ) async {
    setUpLive(tester);
    live.follow('a');
    await tester.pump();
    server.last.ready();
    await tester.pump();
    live.setVisible(false);
    await tester.pump(const Duration(seconds: 4));
    expect(server.last.closed, isFalse, reason: 'the camera, a quick look');
    await tester.pump(const Duration(seconds: 1));
    expect(server.last.closed, isTrue);
    await tester.pump(const Duration(minutes: 30));
    expect(server.links, hasLength(1), reason: 'nothing runs meanwhile');
    expect(heard, isEmpty);

    live.setVisible(true);
    await tester.pump();
    expect(server.links, hasLength(2));
    expect(server.gaps.last, greaterThan(30 * 60));
    server.last.ready(resync: true);
    await tester.pump();
    expect(heard, [null]);
    live.stop();
  });

  testWidgets('a connection that died while the phone slept is replaced', (
    tester,
  ) async {
    setUpLive(tester);
    var ahead = Duration.zero;
    live = LiveUpdates(
      open: server.open,
      random: () => 1,
      now: () => tester.binding.clock.now().add(ahead),
    );
    addTearDown(live.stop);
    live.follow('a');
    await tester.pump();
    server.last.ready();
    await tester.pump();
    // Timers stand still while a phone sleeps; the clock does not.
    ahead = const Duration(hours: 1);
    live.setVisible(true);
    await tester.pump();
    expect(server.links, hasLength(2));
    expect(server.links.first.closed, isTrue);
    live.stop();
  });

  testWidgets('silence means it is gone', (tester) async {
    setUpLive(tester);
    live.follow('a');
    await tester.pump();
    server.last.ready();
    await tester.pump(const Duration(seconds: 60));
    server.last.raw(': still here\n\n');
    await tester.pump(const Duration(seconds: 60));
    expect(live.live, isTrue);
    await tester.pump(const Duration(seconds: 3));
    expect(live.live, isFalse);
    expect(server.first.closed, isTrue);
    live.stop();
  });

  testWidgets('waits longer after each failure, up to a minute', (
    tester,
  ) async {
    setUpLive(tester);
    server.status = 502;
    live.follow('a');
    await tester.pump();
    for (final (seconds, tries) in [
      (1, 2),
      (2, 3),
      (4, 4),
      (8, 5),
      (16, 6),
      (32, 7),
      (60, 8),
      (60, 9),
    ]) {
      await tester.pump(Duration(milliseconds: seconds * 1000 - 100));
      expect(server.gaps, hasLength(tries - 1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(server.gaps, hasLength(tries));
    }
    live.stop();
  });

  testWidgets('no answer at all is given up after 15 seconds', (tester) async {
    setUpLive(tester);
    server.silent = true;
    live.follow('a');
    await tester.pump(const Duration(seconds: 15));
    await tester.pump(const Duration(seconds: 1));
    expect(server.gaps, hasLength(2));
    live.stop();
  });

  testWidgets('without a connection everything is checked once a minute', (
    tester,
  ) async {
    setUpLive(tester);
    server
      ..status = 503
      ..code = 'LIVE_UNAVAILABLE';
    live.follow('a');
    await tester.pump();
    await tester.pump(const Duration(seconds: 75));
    expect(heard, [null]);
    live.setVisible(false);
    await tester.pump(const Duration(minutes: 10));
    expect(heard, [null], reason: 'never in the background');
    live.stop();
  });

  testWidgets('a refused account is checked before trying again', (
    tester,
  ) async {
    setUpLive(tester);
    server.status = 401;
    live.follow('a');
    await tester.pump();
    expect(rechecks, 1);
    await tester.pump(const Duration(seconds: 29));
    expect(server.gaps, hasLength(1));
    await tester.pump(const Duration(seconds: 1));
    expect(server.gaps, hasLength(2));
    live.stop();
  });

  testWidgets('each goodbye has its own wait', (tester) async {
    for (final (reason, wait) in [
      ('renew', const Duration(milliseconds: 500)),
      ('account', const Duration(seconds: 5)),
      ('maintenance', const Duration(seconds: 75)),
    ]) {
      setUpLive(tester);
      live.follow(reason);
      await tester.pump();
      server.last.ready();
      await tester.pump(const Duration(seconds: 11));
      server.last.end(reason);
      unawaited(server.last.bytes.close());
      await tester.pump();
      expect(server.gaps, hasLength(1), reason: reason);
      expect(rechecks, reason == 'account' ? 1 : 0);
      await tester.pump(wait);
      expect(server.gaps, hasLength(2), reason: reason);
      live.stop();
    }
  });

  testWidgets('one connection too many waits until the app is opened again', (
    tester,
  ) async {
    setUpLive(tester);
    live.follow('a');
    await tester.pump();
    server.last
      ..ready()
      ..end('replaced');
    unawaited(server.last.bytes.close());
    await tester.pump(const Duration(minutes: 10));
    expect(server.gaps, hasLength(1));
    live.setVisible(true);
    await tester.pump();
    expect(server.gaps, hasLength(2));
    live.stop();
  });
}

extension on _Server {
  _Link get first => links.first;
}
