import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_client.dart';

/// What changed: a topic with `true`, or with the ids of the reports it is
/// about. Null means that anything may have changed.
typedef LiveChanges = Map<String, Object?>?;

/// The answer to one try to connect.
class LiveReply {
  const LiveReply({
    required this.status,
    required this.bytes,
    required this.close,
    this.code,
  });

  final int status;

  /// The API's machine-readable reason when [status] isn't 200.
  final String? code;
  final Stream<List<int>> bytes;
  final void Function() close;
}

/// Signals that a try was given up before the server answered.
class LiveCancel {
  void Function()? _close;
  bool cancelled = false;

  /// What ends the request that is on its way.
  set onCancel(void Function() close) {
    if (cancelled) {
      close();
    } else {
      _close = close;
    }
  }

  void cancel() {
    cancelled = true;
    _close?.call();
    _close = null;
  }
}

/// Keeps one connection to GET /api/live while someone is signed in and the
/// app is on screen. It only ever hears "this changed"; whoever shows that
/// record reads it again through the normal API. When the connection can't be
/// made, everything on screen is read again about once a minute instead.
///
/// The web's `liveUpdates.js` follows the same rules; change both together.
class LiveUpdates {
  LiveUpdates({
    Future<LiveReply> Function(int gapSeconds, LiveCancel cancel)? open,
    this.recheckAccount,
    double Function()? random,
    DateTime Function()? now,
  }) : _open = open ?? _openApi,
       _random = random ?? math.Random().nextDouble,
       _now = now ?? DateTime.now;

  static final LiveUpdates instance = LiveUpdates();

  /// A phone keeps no connection for an app nobody is looking at. The short
  /// wait is for a glance at another app, the camera or the photo picker.
  static const hiddenFor = Duration(seconds: 5);
  static const _openFor = Duration(seconds: 15);
  static const _defaultHeartbeat = Duration(seconds: 25);
  static const _marginSeconds = 3;
  static const _retryMin = 1000, _retryMax = 60000;
  static const _steady = Duration(seconds: 10);
  static const _fallbackAfter = Duration(seconds: 20);

  final Future<LiveReply> Function(int gapSeconds, LiveCancel cancel) _open;
  final double Function() _random;
  final DateTime Function() _now;

  /// Checks who is signed in again: their account changed, or the server
  /// refused it. Set by the app.
  Future<void> Function()? recheckAccount;

  final _listeners = <void Function(LiveChanges)>[];
  final _later = <Timer>{};
  Object? _session;
  _Connection? _connection;
  Timer? _retry, _hide, _fallback;
  bool _live = false, _visible = true;
  int _failures = 0;
  DateTime _heardAt = DateTime(0), _offSince = DateTime(0);

  /// Too many connections for this account: wait until the app is opened again.
  bool _parked = false;

  /// Whether changes are arriving, so nothing needs checking on a timer.
  bool get live => _live;

  /// Told what changed. The returned function ends it.
  VoidCallback subscribe(void Function(LiveChanges) listener) {
    _listeners.add(listener);
    return () => _listeners.remove(listener);
  }

  Duration _noise(int milliseconds) =>
      Duration(milliseconds: (_random() * milliseconds).round());

  void _tell(LiveChanges changes) {
    for (final listener in [..._listeners]) {
      listener(changes);
    }
  }

  void _tellLater(LiveChanges changes, Duration delay) {
    if (delay <= Duration.zero) return _tell(changes);
    late final Timer timer;
    timer = Timer(delay, () {
      _later.remove(timer);
      _tell(changes);
    });
    _later.add(timer);
  }

  void _setLive(bool next) {
    if (_live && !next) _offSince = _now();
    _live = next;
  }

  /// Starts for a signed-in [session], any value that is different for every
  /// sign-in. Null, or the same one again, changes nothing it shouldn't.
  void follow(Object? session) {
    if (session == _session) return;
    stop();
    if (session == null) return;
    _session = session;
    _failures = 0;
    _parked = false;
    _heardAt = _offSince = _now();
    _planFallback();
    _connect();
  }

  /// Signed out: closes the connection at once and forgets the person.
  void stop() {
    _session = null;
    _disconnect();
    _hide?.cancel();
    _hide = null;
    _fallback?.cancel();
    for (final timer in _later) {
      timer.cancel();
    }
    _later.clear();
  }

  /// The app came to the screen, or left it.
  void setVisible(bool visible) {
    if (visible) {
      _visible = true;
      wake();
    } else if (_visible) {
      _visible = false;
      _hide?.cancel();
      _hide = Timer(hiddenFor, _disconnect);
    }
  }

  /// Tries at once, however long the wait was: the app was opened again, the
  /// service answers again, or maintenance ended.
  void wake() {
    if (_session == null || !_visible) return;
    _hide?.cancel();
    _hide = null;
    _parked = false;
    // A phone that slept may still hold a connection that died meanwhile.
    final connection = _connection;
    if (connection != null &&
        _live &&
        _now().difference(_heardAt) > connection.heartbeat * 1.5) {
      _disconnect();
    }
    if (_connection == null) {
      _failures = 0;
      _connect(woke: true);
    }
  }

  void _disconnect() {
    _retry?.cancel();
    _retry = null;
    final old = _connection;
    _connection = null;
    _setLive(false);
    old?.close();
  }

  void _retryIn(Duration delay) {
    if (_session == null) return;
    _retry?.cancel();
    _retry = Timer(delay, _connect);
  }

  /// Longer after each failure, and never everyone at the same moment.
  void _backOff() {
    final most = math.min(_retryMin << math.min(_failures, 6), _retryMax);
    _failures++;
    _retryIn(Duration(milliseconds: most ~/ 2) + _noise(most ~/ 2));
  }

  void _connect({bool woke = false}) {
    if (_session == null || _connection != null || _parked || !_visible) {
      return;
    }
    _retry?.cancel();
    _retry = null;
    final own = _connection = _Connection(woke);
    unawaited(_run(own));
  }

  Future<void> _run(_Connection own) async {
    LiveReply? reply;
    try {
      own.watch(_openFor);
      final gap =
          (_now().difference(_heardAt).inMilliseconds / 1000).ceil() +
          _marginSeconds;
      // Not every request ends when it is cancelled, so don't wait for it.
      final answer = await Future.any([
        _open(gap, own.cancel),
        own.closed.then<LiveReply>((_) => throw const _Silent()),
      ]);
      reply = answer;
      if (own.isClosed) {
        answer.close();
      } else if (answer.status == 200) {
        own.cancel.onCancel = answer.close;
        await _listen(own, answer.bytes);
      }
    } catch (_) {
      // Dropped, refused or silent. What follows is the same.
    }
    own.close();
    if (!identical(_connection, own)) return; // closed on purpose
    _connection = null;
    _setLive(false);
    if (own.readyAt == null) {
      await _refused(reply);
    } else {
      await _ended(own);
    }
  }

  Future<void> _listen(_Connection own, Stream<List<int>> bytes) async {
    var text = '';
    final done = Completer<void>();
    final reading = bytes
        .cast<List<int>>()
        .transform(const Utf8Decoder(allowMalformed: true))
        .listen(
          (part) {
            if (!identical(_connection, own)) return;
            _heardAt = _now();
            text += part;
            final blocks = text.split('\n\n');
            text = blocks.removeLast();
            for (final block in blocks) {
              _block(own, block);
            }
            own.watch(own.readyAt == null ? _openFor : own.heartbeat * 2.5);
          },
          onError: (Object _) {
            if (!done.isCompleted) done.complete();
          },
          onDone: () {
            if (!done.isCompleted) done.complete();
          },
          cancelOnError: true,
        );
    await Future.any([done.future, own.closed]);
    unawaited(reading.cancel().catchError((Object _) {}));
  }

  void _block(_Connection own, String block) {
    String? name, data;
    for (final line in block.split('\n')) {
      if (line.startsWith('event: ')) name = line.substring(7);
      if (line.startsWith('data: ')) data = line.substring(6);
    }
    if (name == null || data == null) return;
    final Object? parsed;
    try {
      parsed = jsonDecode(data);
    } on FormatException {
      return;
    }
    if (parsed is Map<String, dynamic>) _heard(own, name, parsed);
  }

  void _heard(_Connection own, String name, Map<String, dynamic> data) {
    if (name == 'ready') {
      own.readyAt = _now();
      final beat = data['heartbeatMs'];
      if (beat is int && beat > 0) own.heartbeat = Duration(milliseconds: beat);
      _setLive(true);
      if (data['resync'] == true) {
        _tellLater(null, own.woke ? Duration.zero : _noise(3000));
      }
    } else if (name == 'changed') {
      final topics = data['topics'];
      if (topics is! Map<String, dynamic>) return;
      if (topics['account'] == true) unawaited(_recheck());
      // These go to everyone at once, so the answers are spread out a little.
      final forAll = {
        for (final topic in ['status', 'settings'])
          if (topics[topic] == true) topic: true,
      };
      final own = {
        for (final MapEntry(:key, :value) in topics.entries)
          if (!const {'account', 'status', 'settings'}.contains(key))
            key: value,
      };
      if (own.isNotEmpty) _tell(own);
      if (forAll.isNotEmpty) _tellLater(forAll, _noise(1500));
    } else if (name == 'end') {
      own.reason = data['reason'] as String? ?? 'unavailable';
    }
  }

  Future<void> _recheck() async {
    try {
      await recheckAccount?.call();
    } catch (_) {
      // Checked again on the next refusal.
    }
  }

  Future<void> _recheckThenRetryIn(Duration delay) async {
    final session = _session;
    await _recheck();
    if (session != null && session == _session && _connection == null) {
      _retryIn(delay);
    }
  }

  Future<void> _refused(LiveReply? reply) async {
    switch (reply) {
      case LiveReply(status: 401):
        // The account check decides what the person sees.
        await _recheckThenRetryIn(const Duration(seconds: 30));
      case LiveReply(status: 403):
        await _recheckThenRetryIn(const Duration(seconds: 60));
      case LiveReply(code: 'MAINTENANCE' || 'LIVE_UNAVAILABLE'):
        // Not a fault to hurry back from.
        if (reply.code == 'MAINTENANCE') _tell(const {'status': true});
        _retryIn(const Duration(seconds: 60) + _noise(15000));
      case LiveReply(status: 404 || 426):
        // An older API has no live address.
        _retryIn(const Duration(seconds: 60) + _noise(60000));
      default:
        _backOff();
    }
  }

  Future<void> _ended(_Connection own) async {
    final steady = _now().difference(own.readyAt!) >= _steady;
    if (steady) _failures = 0;
    switch (own.reason) {
      case 'renew' when steady:
        _retryIn(_noise(500));
      case 'account':
        await _recheckThenRetryIn(const Duration(seconds: 2) + _noise(3000));
      case 'maintenance':
        _tell(const {'status': true});
        _retryIn(const Duration(seconds: 60) + _noise(15000));
      case 'replaced':
        _parked = true;
      default:
        _backOff();
    }
  }

  void _planFallback() {
    _fallback?.cancel();
    _fallback = Timer(const Duration(seconds: 60) + _noise(15000), () {
      if (!_live && _visible && _now().difference(_offSince) > _fallbackAfter) {
        _tell(null);
      }
      if (_session != null) _planFallback();
    });
  }

  static Future<LiveReply> _openApi(int gap, LiveCancel cancel) async {
    final client = http.Client();
    cancel.onCancel = client.close;
    try {
      final reply = await client.send(
        await ApiClient.instance.liveRequest(gap),
      );
      String? code;
      if (reply.statusCode != 200) {
        final body = await reply.stream.bytesToString();
        try {
          final decoded = jsonDecode(body);
          if (decoded is Map) code = decoded['code'] as String?;
        } on FormatException {
          // The status says enough.
        }
      }
      return LiveReply(
        status: reply.statusCode,
        code: code,
        bytes: reply.stream,
        close: client.close,
      );
    } catch (_) {
      client.close();
      rethrow;
    }
  }
}

class _Silent implements Exception {
  const _Silent();
}

class _Connection {
  _Connection(this.woke);

  /// Made because the person came back, so what they missed can't wait.
  final bool woke;
  final cancel = LiveCancel();
  final _closed = Completer<void>();
  Duration heartbeat = LiveUpdates._defaultHeartbeat;
  DateTime? readyAt;
  String? reason;
  Timer? _watchdog;

  Future<void> get closed => _closed.future;
  bool get isClosed => _closed.isCompleted;

  void watch(Duration silence) {
    _watchdog?.cancel();
    if (!isClosed) _watchdog = Timer(silence, close);
  }

  void close() {
    _watchdog?.cancel();
    if (isClosed) return;
    _closed.complete();
    cancel.cancel();
  }
}
