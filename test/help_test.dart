import 'dart:async';

import 'package:civic_voice/core/theme/app_theme.dart';
import 'package:civic_voice/features/admin/screens/admin_help_desk_screen.dart';
import 'package:civic_voice/features/admin/services/admin_resource.dart';
import 'package:civic_voice/features/authentication/screens/forgot_password_screen.dart';
import 'package:civic_voice/features/authentication/screens/login_screen.dart';
import 'package:civic_voice/features/authentication/widgets/need_help_link.dart';
import 'package:civic_voice/features/citizen/screens/citizen_profile_screen.dart';
import 'package:civic_voice/features/help/models/help.dart';
import 'package:civic_voice/features/help/screens/help_screen.dart';
import 'package:civic_voice/features/help/services/help_api.dart';
import 'package:civic_voice/features/municipal/screens/municipal_profile_screen.dart';
import 'package:civic_voice/models/app_role.dart';
import 'package:civic_voice/models/notification_inbox.dart';
import 'package:civic_voice/services/notification_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _at = '2026-12-27T10:12:00.000Z';

Map<String, dynamic> _row({
  String id = 'help1',
  String state = 'WAITING',
  bool desk = false,
  bool detail = false,
  bool phoneOnly = false,
  bool replyHelp = true,
  String? replyEmail,
  bool emailOff = false,
}) => {
  'id': id,
  'reference': 'CV-H-000123',
  'topic': 'ACCOUNT',
  'state': state,
  'title': 'I cannot change my phone number',
  'createdAt': _at,
  'lastMessageAt': _at,
  'updatedAt': _at,
  if (desk) ...{
    'source': phoneOnly ? 'WEBSITE' : 'APP',
    'sender': {
      'name': 'Genny Amadapah',
      'role': phoneOnly ? null : 'CITIZEN',
      'isGuest': false,
    },
    'phoneOnly': phoneOnly,
  },
  if (detail) ...{
    'messages': [
      {
        'id': 'm1',
        'fromStaff': false,
        'body': 'I cannot change my phone number.',
        'createdAt': _at,
      },
    ],
    if (desk) ...{
      'email': replyEmail,
      'phone': '024 123 4567',
      // The API sends the region's key, not its name.
      'region': 'volta',
      'place': null,
      'client': 'App 1.0.5, Android',
      'writeFrom': 'civicvoice@example.com',
      'reply': {'help': replyHelp, 'email': replyEmail, 'emailOff': emailOff},
    },
  },
};

AdminResource<T> _resource<T>(
  Map<String, dynamic> Function() answer,
  T Function(Map<String, dynamic>) parse,
) => AdminResource<T>(
  owner: () => 'someone',
  credential: () async => 'token',
  fetch: (_) async => answer(),
  parse: parse,
);

class _FakeHelp extends HelpApi {
  _FakeHelp({this.rows = const []});
  final List<Map<String, dynamic>> rows;
  final asked = <(String, String, String?)>[];
  Object? failure;

  @override
  AdminResource<HelpPage> requests() =>
      _resource(() => {'requests': rows}, HelpPage.own);

  @override
  AdminResource<HelpRequest> request(String id) =>
      _resource(() => {'request': _row(id: id, detail: true)}, HelpRequest.one);

  @override
  Future<HelpRequest> ask(String topic, String message, String? email) async {
    if (failure != null) throw failure!;
    asked.add((topic, message, email));
    return HelpRequest.one({'request': _row(detail: true)});
  }
}

class _FakeDesk extends HelpDeskApi {
  _FakeDesk(this.row);
  Map<String, dynamic> row;
  final states = <String>[];
  final answers = <String>[];

  @override
  AdminResource<HelpPage> page(String state, String query, String? cursor) =>
      _resource(
        () => {
          'requests': [
            if (row['state'] == state) {...row}..remove('messages'),
          ],
          'total': 1,
          'counts': {'WAITING': 1, 'ANSWERED': 0, 'CLOSED': 0},
          'nextCursor': null,
        },
        HelpPage.desk,
      );

  @override
  AdminResource<HelpRequest> request(String id) =>
      _resource(() => {'request': row}, HelpRequest.one);

  @override
  Future<void> answer(String token, HelpRequest request, String message) async {
    answers.add(message);
  }

  @override
  Future<void> setState(String token, HelpRequest request, String state) async {
    states.add(state);
    row = {...row, 'state': state};
  }
}

void _phone(WidgetTester tester, [Size size = const Size(390, 1600)]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Future<void> _pump(WidgetTester tester, Widget home) async {
  await tester.pumpWidget(MaterialApp(theme: AppTheme.light, home: home));
  await tester.pumpAndSettle();
}

void main() {
  group('Help', () {
    testWidgets('only citizens are pointed to creating a report', (
      tester,
    ) async {
      _phone(tester);
      await _pump(
        tester,
        HelpScreen(api: _FakeHelp(), citizen: true, guest: false),
      );
      expect(find.textContaining('create a report'), findsOneWidget);
      expect(find.textContaining('guest session'), findsNothing);
      // Nothing sent yet: no empty list.
      expect(find.text('Your requests'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        HelpScreen(api: _FakeHelp(), citizen: false, guest: false),
      );
      expect(find.textContaining('create a report'), findsNothing);
      expect(find.textContaining('We answer here in Help.'), findsOneWidget);
    });

    testWidgets('a guest is told the request can be lost', (tester) async {
      _phone(tester);
      await _pump(
        tester,
        HelpScreen(api: _FakeHelp(), citizen: true, guest: true),
      );
      expect(find.textContaining('guest session'), findsOneWidget);
    });

    testWidgets('a short message and a bad email are not sent', (tester) async {
      _phone(tester);
      final api = _FakeHelp();
      await _pump(tester, HelpScreen(api: api, citizen: true, guest: false));
      await tester.enterText(find.byKey(const ValueKey('help-message')), 'Hi');
      await tester.enterText(
        find.byKey(const ValueKey('help-email')),
        'genny@',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(find.text('Please write at least 10 characters.'), findsOneWidget);
      expect(find.text('Please enter your email address.'), findsOneWidget);
      expect(api.asked, isEmpty);
    });

    testWidgets('typed words survive a failed send, then go', (tester) async {
      _phone(tester);
      final api = _FakeHelp()..failure = TimeoutException('slow');
      await _pump(tester, HelpScreen(api: api, citizen: true, guest: false));
      await tester.tap(find.text('My account'));
      await tester.enterText(
        find.byKey(const ValueKey('help-message')),
        'I cannot change my phone number.',
      );
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not send. Check your connection and try again.'),
        findsOneWidget,
      );
      expect(find.text('I cannot change my phone number.'), findsOneWidget);

      api.failure = null;
      await tester.tap(find.text('Send'));
      await tester.pumpAndSettle();
      expect(api.asked.single, (
        'ACCOUNT',
        'I cannot change my phone number.',
        null,
      ));
      // The new request opens.
      expect(find.byType(HelpRequestScreen), findsOneWidget);
    });

    testWidgets('earlier requests are listed and open', (tester) async {
      _phone(tester);
      await _pump(
        tester,
        HelpScreen(
          api: _FakeHelp(rows: [_row(state: 'ANSWERED')]),
          citizen: false,
          guest: false,
        ),
      );
      expect(find.text('Your requests'), findsOneWidget);
      await tester.tap(find.text('I cannot change my phone number'));
      await tester.pumpAndSettle();
      expect(find.byType(HelpRequestScreen), findsOneWidget);
      expect(find.text('CV-H-000123'), findsOneWidget);
    });
  });

  group('Help Desk', () {
    testWidgets('lists who is waiting', (tester) async {
      _phone(tester);
      await _pump(
        tester,
        AdminHelpDeskScreen(api: _FakeDesk(_row(desk: true, detail: true))),
      );
      expect(find.text('Waiting'), findsOneWidget);
      expect(find.text('CV-H-000123'), findsOneWidget);
      expect(find.textContaining('Genny Amadapah'), findsOneWidget);
    });

    testWidgets('closing a waiting request asks first', (tester) async {
      _phone(tester);
      final api = _FakeDesk(_row(desk: true, detail: true));
      await _pump(tester, AdminHelpRequestScreen(id: 'help1', api: api));
      expect(find.text('Goes to Help in their app.'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Close'));
      await tester.pumpAndSettle();
      expect(find.text('Close without answering?'), findsOneWidget);
      expect(api.states, isEmpty);
      await tester.tap(find.widgetWithText(FilledButton, 'Close'));
      await tester.pumpAndSettle();
      expect(api.states, ['CLOSED']);
      expect(find.text('Reopen'), findsOneWidget);
    });

    testWidgets('the region is written the way people do', (tester) async {
      _phone(tester);
      await _pump(
        tester,
        AdminHelpRequestScreen(
          id: 'help1',
          api: _FakeDesk(_row(desk: true, detail: true)),
        ),
      );
      expect(find.text('Volta'), findsOneWidget);
      expect(find.text('volta'), findsNothing);
    });

    testWidgets('a phone-only sender is called, not replied to', (
      tester,
    ) async {
      _phone(tester);
      await _pump(
        tester,
        AdminHelpRequestScreen(
          id: 'help1',
          api: _FakeDesk(
            _row(desk: true, detail: true, phoneOnly: true, replyHelp: false),
          ),
        ),
      );
      expect(find.text('Send reply'), findsNothing);
      expect(find.text('They left only a phone number.'), findsOneWidget);
      expect(find.text('Call 024 123 4567'), findsOneWidget);
      expect(find.text('Not signed in'), findsOneWidget);
    });

    testWidgets('wide screens show the request beside the list', (
      tester,
    ) async {
      _phone(tester, const Size(1280, 900));
      await _pump(
        tester,
        AdminHelpDeskScreen(api: _FakeDesk(_row(desk: true, detail: true))),
      );
      expect(find.text('Who sent it'), findsOneWidget);
      expect(find.text('Send reply'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the way in', () {
    for (final (name, screen) in [
      ('citizen', const CitizenProfileScreen() as Widget),
      ('municipal', const MunicipalProfileScreen()),
    ]) {
      testWidgets('$name Profile has Help above About', (tester) async {
        _phone(tester, const Size(428, 3000));
        await _pump(tester, screen);
        expect(
          find.text('Ask a question or tell us what isn’t working'),
          findsOneWidget,
        );
        expect(
          tester.getTopLeft(find.text('Help')).dy,
          lessThan(tester.getTopLeft(find.text('About CivicVoice')).dy),
        );
      });
    }

    testWidgets('password reset offers the website form', (tester) async {
      _phone(tester);
      await _pump(tester, ForgotPasswordScreen(onBackToLogin: () {}));
      expect(find.text('Need help?'), findsOneWidget);
    });

    testWidgets('sign-in offers the website form, below Register', (
      tester,
    ) async {
      _phone(tester);
      await _pump(tester, LoginScreen(onRegister: () {}));
      final register = tester.getRect(find.text('Register'));
      expect(
        tester.getTopLeft(find.text('Need help?')).dy,
        greaterThan(register.bottom),
      );
    });

    testWidgets('Need help? opens the form on Something else', (tester) async {
      final opened = <Uri>[];
      await _pump(
        tester,
        Scaffold(
          body: NeedHelpLink(
            launch: (uri) async {
              opened.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.tap(find.text('Need help?'));
      expect(opened.single.queryParameters['contact'], 'other');
      expect(opened.single.fragment, 'contact');
    });
  });

  group('notifications', () {
    InboxNotification item(String type, AppRole role, String destination) =>
        InboxNotification.parse(<String, dynamic>{
          'id': 'n1',
          'title': 't',
          'body': 'b',
          'createdAt': _at,
          'readAt': null,
          'destination': destination,
          'data': <String, dynamic>{'type': type, 'helpId': 'help1'},
        }, role);

    test('a reply opens the sender’s request', () async {
      final target = await resolveInboxNotification(
        item('help-reply', AppRole.citizen, '/app/reports'),
        AppRole.citizen,
      );
      expect((target.route, target.arguments), ('/help/request', 'help1'));
    });

    test('a new request opens on the Help Desk for a Super Admin', () async {
      final notice = item(
        'help-new',
        AppRole.systemAdministrator,
        '/app/admin/activity',
      );
      final target = await resolveInboxNotification(
        notice,
        AppRole.systemAdministrator,
        canOpenHelpDesk: true,
      );
      expect(
        (target.route, target.arguments),
        ('/admin/help-desk/request', 'help1'),
      );
      final other = await resolveInboxNotification(
        notice,
        AppRole.systemAdministrator,
        canOpenHelpDesk: false,
      );
      expect(other.route, '/admin/system-activity');
    });

    test('a new-request notice means nothing to other roles', () {
      final notice = item('help-new', AppRole.citizen, '/app/reports');
      expect(notice.helpId, isNull);
    });
  });

  test('the Help Desk names a flagged report as one', () {
    final row = {..._row(desk: true), 'topic': 'QUESTION'};
    expect(
      HelpRequest.parse({...row, 'aboutReport': true}).topicLabel,
      'Flagged report',
    );
    expect(HelpRequest.parse(row).topicLabel, helpTopics['QUESTION']);
  });
}
