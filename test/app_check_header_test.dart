import 'dart:convert';

import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/auth_failure_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  tearDown(() => ApiClient.appCheckToken = null);

  Future<List<http.Request>> capture(
    Future<void> Function() call, {
    int status = 200,
    Map<String, dynamic> body = const {'sent': true, 'customToken': 'ct'},
  }) async {
    final seen = <http.Request>[];
    await http.runWithClient(
      () async {
        try {
          await call();
        } catch (_) {
          // Only the outgoing request matters here, not the parsed reply.
        }
      },
      () => MockClient((request) async {
        seen.add(request);
        return http.Response(jsonEncode(body), status);
      }),
    );
    return seen;
  }

  test('bot-checked requests carry a fresh App Check token', () async {
    var issued = 0;
    ApiClient.appCheckToken = () async => 'token-${++issued}';
    final seen = await capture(() async {
      await ApiClient.instance.sendRegistrationOtp('0240000001');
      await ApiClient.instance.sendForgotPasswordOtp('0240000001');
      await ApiClient.instance.passwordLogin(
        phone: '0240000001',
        password: 'secret-pass',
      );
    });
    expect(seen.map((r) => r.headers['X-Firebase-AppCheck']), [
      'token-1',
      'token-2',
      'token-3',
    ]);
  });

  test('without App Check the requests still go out, with no header', () async {
    final seen = await capture(
      () => ApiClient.instance.sendRegistrationOtp('0240000001'),
    );
    expect(seen.single.headers.containsKey('X-Firebase-AppCheck'), isFalse);
  });

  test('other requests never ask for a token', () async {
    var asked = 0;
    ApiClient.appCheckToken = () async {
      asked++;
      return 'unused';
    };
    final seen = await capture(
      () => ApiClient.instance.syncUser(idToken: 'id'),
      body: const {'user': {}},
    );
    expect(asked, 0);
    expect(seen.single.headers.containsKey('X-Firebase-AppCheck'), isFalse);
  });

  test('starting a Guest session carries an App Check token', () async {
    ApiClient.appCheckToken = () async => 'guest-token';
    final seen = await capture(
      () => ApiClient.instance.syncUser(idToken: 'id', newGuest: true),
      body: const {'user': {}},
    );
    expect(seen.single.headers['X-Firebase-AppCheck'], 'guest-token');
  });

  test('a refused check becomes a plain message', () async {
    ApiException? caught;
    await http.runWithClient(
      () async {
        try {
          await ApiClient.instance.passwordLogin(
            phone: '0240000001',
            password: 'secret-pass',
          );
        } on ApiException catch (error) {
          caught = error;
        }
      },
      () => MockClient(
        (_) async => http.Response(
          jsonEncode({'error': 'x', 'code': 'HUMAN_CHECK_REQUIRED'}),
          403,
        ),
      ),
    );
    expect(caught?.code, 'HUMAN_CHECK_REQUIRED');
    expect(authFailureMessage(caught!), ApiClient.humanCheckFailedMessage);
  });
}
