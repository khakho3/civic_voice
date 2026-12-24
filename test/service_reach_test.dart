import 'dart:async';
import 'dart:io';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/core/widgets/ghana_refresh_indicator.dart';
import 'package:civic_voice/features/citizen/services/report_crud_service.dart';
import 'package:civic_voice/features/municipal/models/incoming_report.dart';
import 'package:civic_voice/features/municipal/screens/municipal_dashboard_screen.dart';
import 'package:civic_voice/features/municipal/screens/municipal_inbox_screen.dart';
import 'package:civic_voice/features/municipal/services/municipal_report_directory.dart';
import 'package:civic_voice/services/api_client.dart';
import 'package:civic_voice/services/service_reach.dart';
import 'package:civic_voice/services/startup_connection.dart';
import 'package:civic_voice/widgets/service_problem_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final reach = ServiceReach.instance;
  setUp(() {
    reach.reset();
    StartupConnection.instance.reset();
  });
  tearDown(() {
    reach.reset();
    ServiceReach.isOnline = null;
    StartupConnection.instance.reset();
    StartupConnection.instance.onReachable = null;
  });

  group('ApiClient says why nothing came back', () {
    late String baseUrl;
    late Duration readTimeout;
    late HttpOverrides? overrides;
    setUp(() {
      // Widget tests answer every request with a 400.
      overrides = HttpOverrides.current;
      HttpOverrides.global = null;
      baseUrl = ApiClient.baseUrl;
      readTimeout = ApiClient.readTimeout;
    });
    tearDown(() {
      HttpOverrides.global = overrides;
      ApiClient.baseUrl = baseUrl;
      ApiClient.readTimeout = readTimeout;
    });
    Future<void> read(Matcher status) => expectLater(
      ApiClient.instance.listReports(idToken: 'fixture'),
      throwsA(
        isA<ApiException>().having((e) => e.statusCode, 'status', status),
      ),
    );

    test('a refused connection', () async {
      final port = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      ApiClient.baseUrl = 'http://127.0.0.1:${port.port}';
      await port.close();
      await read(equals(0));
      expect(reach.problem.value, ServiceProblem.unreachable);
      expect(reach.failures, 1);
    });

    test('a server that takes the call and stays silent', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((_) {});
      addTearDown(server.close);
      ApiClient.baseUrl = 'http://127.0.0.1:${server.port}';
      ApiClient.readTimeout = const Duration(milliseconds: 200);
      await read(equals(408));
      expect(reach.problem.value, ServiceProblem.unreachable);
    });

    test('a server that hangs up', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((socket) => socket.destroy());
      addTearDown(server.close);
      ApiClient.baseUrl = 'http://127.0.0.1:${server.port}';
      await read(equals(0));
      expect(reach.problem.value, ServiceProblem.unreachable);
    });

    test('a server that answers with an error, then recovers', () async {
      var status = 503;
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) {
        request.response
          ..statusCode = status
          ..write('{"reports":[]}')
          ..close();
      });
      addTearDown(server.close);
      ApiClient.baseUrl = 'http://127.0.0.1:${server.port}';
      await read(equals(503));
      expect(reach.problem.value, ServiceProblem.unavailable);
      status = 200;
      await ApiClient.instance.listReports(idToken: 'fixture');
      expect(reach.problem.value, isNull);
    });

    test('a phone without internet is told apart', () async {
      ServiceReach.isOnline = () async => false;
      final port = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      ApiClient.baseUrl = 'http://127.0.0.1:${port.port}';
      await port.close();
      await read(equals(0));
      expect(reach.problem.value, ServiceProblem.offline);
    });

    test('connecting gives up long before a request does', () {
      final client = HttpOverrides.runWithHttpOverrides(
        HttpClient.new,
        ConnectTimeoutOverrides(),
      );
      addTearDown(client.close);
      expect(client.connectionTimeout, const Duration(seconds: 8));
    });
  });

  group('pull to refresh', () {
    Future<void> pump(
      WidgetTester tester,
      Future<void> Function() onRefresh, {
      Widget? child,
    }) => tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: GhanaRefreshIndicator(
            onRefresh: onRefresh,
            child:
                child ??
                ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  children: const [Text('Saved row')],
                ),
          ),
        ),
      ),
    );
    Future<void> pull(WidgetTester tester) async {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    final bar = find.byKey(const ValueKey('ghana-refresh-bar'));

    for (final (problem, words) in [
      (ServiceProblem.offline, "You're offline. Showing saved data."),
      (
        ServiceProblem.unreachable,
        "Can't reach CivicVoice. Showing saved data.",
      ),
      (
        ServiceProblem.unavailable,
        'The service is unavailable. Showing saved data.',
      ),
    ]) {
      testWidgets('${problem.name}: keeps the content, says so, tries again', (
        tester,
      ) async {
        var down = true, calls = 0;
        // The directories keep a failure to themselves.
        await pump(tester, () async {
          calls++;
          if (down) reach.failed(problem);
        });
        await pull(tester);
        await tester.pumpAndSettle();
        expect(bar, findsNothing);
        expect(find.text('Saved row'), findsOneWidget);
        expect(find.text(words), findsOneWidget);

        down = false;
        reach.answered();
        await tester.tap(find.text('Try again'));
        await tester.pumpAndSettle();
        expect(calls, 2);
        expect(find.text(words), findsNothing);
      });
    }

    testWidgets('a refresh that never answers ends by itself', (tester) async {
      await pump(tester, () => Completer<void>().future);
      await pull(tester);
      expect(bar, findsOneWidget);
      await tester.pump(refreshLimit);
      await tester.pumpAndSettle();
      expect(bar, findsNothing);
      expect(
        find.text("Can't reach CivicVoice. Showing saved data."),
        findsOneWidget,
      );
    });

    testWidgets('any other failure does not blame the connection', (
      tester,
    ) async {
      await pump(tester, () async => throw StateError('unreadable'));
      await pull(tester);
      await tester.pumpAndSettle();
      expect(
        find.text("Couldn't refresh. Showing saved data."),
        findsOneWidget,
      );
    });

    testWidgets('a page that says it itself gets no second message', (
      tester,
    ) async {
      await pump(
        tester,
        () async => reach.failed(ServiceProblem.unreachable),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            LoadFailedMessage(title: 'Unable to load', onRetry: () {}),
          ],
        ),
      );
      await pull(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(find.text("Can't reach CivicVoice"), findsOneWidget);
      // Another request getting through does not reword it.
      reach.answered();
      await tester.pump();
      expect(find.text("Can't reach CivicVoice"), findsOneWidget);
    });

    testWidgets('leaving the page takes its message along', (tester) async {
      await pump(tester, () async => reach.failed(ServiceProblem.unreachable));
      await pull(tester);
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(body: Text('Other page')),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('getting through again checks the session behind the banner', (
      tester,
    ) async {
      var checks = 0;
      StartupConnection.instance
        ..onReachable = (() => checks++)
        ..markUnreachable();
      await pump(tester, () async {});
      await pull(tester);
      await tester.pumpAndSettle();
      expect(checks, 1);
    });
  });

  group('an officer', () {
    final directory = MunicipalReportDirectory.instance;
    late List<IncomingReportItem> before;
    setUp(() => before = directory.reports.value);
    tearDown(() {
      directory.reports.value = before;
      directory.error.value = null;
      directory.hasLiveSnapshot = false;
    });
    Future<void> show(WidgetTester tester, Widget page) =>
        tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: page));

    testWidgets('is not told the inbox is empty when it never loaded', (
      tester,
    ) async {
      directory.reports.value = const [];
      directory.error.value = 'fixture';
      reach.failed(ServiceProblem.unreachable);
      await show(tester, const MunicipalInboxScreen());
      await tester.pump(const Duration(seconds: 1));
      expect(find.text("Can't reach CivicVoice"), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('No incoming reports'), findsNothing);
    });

    testWidgets('is told so when it did load', (tester) async {
      directory.reports.value = const [];
      directory.error.value = 'fixture';
      directory.hasLiveSnapshot = true;
      await show(tester, const MunicipalInboxScreen());
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('No incoming reports'), findsOneWidget);
    });

    testWidgets('sees the same full state on Home', (tester) async {
      reach.failed(ServiceProblem.offline);
      await show(
        tester,
        const MunicipalDashboardScreen(
          initialState: MunicipalDashboardViewState.error,
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      expect(find.text("You're offline"), findsOneWidget);
    });
  });

  test('a citizen without an answer has not got zero reports', () {
    final service = ReportCrudService.instance;
    final before = service.reports.value;
    addTearDown(() => service.reports.value = before);
    service.reports.value = const [];
    expect(service.nothingLoaded, isFalse);
    StartupConnection.instance.markUnreachable();
    expect(service.nothingLoaded, isTrue);
  });
}
