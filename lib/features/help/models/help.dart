/// Help (the sender's side) and the Help Desk (the Super Admin's). The API
/// decides who sees what; this reads what it answers, and the words for it.
/// The web says the same things.
library;

const helpTopics = {
  'NOT_WORKING': 'Something isn’t working',
  'ACCOUNT': 'My account',
  'QUESTION': 'A question',
  'BRING_CIVICVOICE': 'Bring CivicVoice',
  'OTHER': 'Something else',
};

/// What someone can pick in Help. The website's two come from its own form.
const askTopics = ['NOT_WORKING', 'ACCOUNT', 'QUESTION'];

const helpStates = {
  'WAITING': 'Waiting',
  'ANSWERED': 'Answered',
  'CLOSED': 'Closed',
};

final helpEmail = RegExp(
  r'^[^\s@,;:<>"()\[\]\\]+@[^\s@,;:<>"()\[\]\\]+\.[^\s@,;:<>"()\[\]\\]{2,}$',
);

bool helpId(Object? value) =>
    value is String && RegExp(r'^[A-Za-z0-9_-]{1,100}$').hasMatch(value);

Never _unverified() => throw const FormatException('Unverified help request');

String _text(Object? value) => value is String ? value : _unverified();
String? _optional(Object? value) => value == null ? null : _text(value);
DateTime _time(Object? value) =>
    DateTime.tryParse(_text(value)) ?? _unverified();

class HelpMessage {
  const HelpMessage({
    required this.id,
    required this.fromStaff,
    required this.body,
    required this.createdAt,
    this.email,
  });
  final String id, body;
  final bool fromStaff;
  final DateTime createdAt;

  /// Where its email stands on the Help Desk: SENDING, SENT, FAILED or none.
  final String? email;

  factory HelpMessage.parse(Object? value) {
    if (value is! Map || !helpId(value['id']) || value['fromStaff'] is! bool) {
      _unverified();
    }
    return HelpMessage(
      id: value['id'] as String,
      fromStaff: value['fromStaff'] as bool,
      body: _text(value['body']),
      createdAt: _time(value['createdAt']),
      email: _optional(value['email']),
    );
  }
}

/// Who sent a request, as the Help Desk shows it.
class HelpSender {
  const HelpSender({this.name, this.role, this.isGuest = false, this.assembly});
  final String? name, role, assembly;
  final bool isGuest;

  String get displayName =>
      (name?.isNotEmpty ?? false) ? name! : (isGuest ? 'Guest' : 'No name');

  /// "Citizen", "Officer, Ahanta West", or "Website" for someone signed out.
  String get account {
    String at(String label) =>
        (assembly?.isNotEmpty ?? false) ? '$label, $assembly' : label;
    return switch (role) {
      null => 'Website',
      'CITIZEN' => isGuest ? 'Guest' : 'Citizen',
      'ADMIN' => at('Admin'),
      'MUNICIPAL' => at('Officer'),
      'MAINTENANCE' => at('Maintenance'),
      _ => 'Ministry',
    };
  }
}

class HelpRequest {
  const HelpRequest({
    required this.id,
    required this.reference,
    required this.topic,
    required this.state,
    required this.title,
    required this.createdAt,
    required this.lastMessageAt,
    required this.updatedAt,
    required this.updatedStamp,
    this.messages = const [],
    this.sender = const HelpSender(),
    this.phoneOnly = false,
    this.aboutReport = false,
    this.email,
    this.phone,
    this.region,
    this.place,
    this.client,
    this.writeFrom,
    this.replyInHelp = false,
    this.replyEmail,
    this.emailOff = false,
  });

  final String id, reference, topic, state, title;
  final DateTime createdAt, lastMessageAt, updatedAt;

  /// As the server wrote it, to send back with a reply or a change.
  final String updatedStamp;
  final List<HelpMessage> messages;
  final HelpSender sender;
  final bool phoneOnly, aboutReport, replyInHelp, emailOff;
  final String? email, phone, region, place, client, writeFrom, replyEmail;

  /// Someone flagged another person's report.
  String get topicLabel => aboutReport ? 'Flagged report' : helpTopics[topic]!;
  String get stateLabel => helpStates[state]!;

  /// With neither, there is nothing to type a reply into.
  bool get canReply => replyInHelp || replyEmail != null;

  factory HelpRequest.parse(Object? value, {bool detail = false}) {
    if (value is! Map ||
        !helpId(value['id']) ||
        !helpTopics.containsKey(value['topic']) ||
        !helpStates.containsKey(value['state']) ||
        (detail && value['messages'] is! List)) {
      _unverified();
    }
    final sender = value['sender'];
    final reply = value['reply'];
    return HelpRequest(
      id: value['id'] as String,
      reference: _text(value['reference']),
      topic: value['topic'] as String,
      state: value['state'] as String,
      title: _text(value['title']),
      createdAt: _time(value['createdAt']),
      lastMessageAt: _time(value['lastMessageAt']),
      updatedAt: _time(value['updatedAt']),
      updatedStamp: value['updatedAt'] as String,
      messages: [
        if (value['messages'] case final List messages)
          for (final message in messages) HelpMessage.parse(message),
      ],
      sender: sender is Map
          ? HelpSender(
              name: _optional(sender['name']),
              role: _optional(sender['role']),
              isGuest: sender['isGuest'] == true,
              assembly: _optional(sender['assembly']),
            )
          : const HelpSender(),
      phoneOnly: value['phoneOnly'] == true,
      aboutReport: value['aboutReport'] == true,
      email: _optional(value['email']),
      phone: _optional(value['phone']),
      region: _optional(value['region']),
      place: _optional(value['place']),
      client: _optional(value['client']),
      writeFrom: _optional(value['writeFrom']),
      replyInHelp: reply is Map && reply['help'] == true,
      replyEmail: reply is Map ? _optional(reply['email']) : null,
      emailOff: reply is Map && reply['emailOff'] == true,
    );
  }

  /// The `{request}` answer of a read or a change.
  static HelpRequest one(Map<String, dynamic> answer) =>
      HelpRequest.parse(answer['request'], detail: true);
}

/// A list of requests: the sender's own, or a page of the Help Desk.
class HelpPage {
  const HelpPage(
    this.requests, {
    this.total = 0,
    this.counts = const {},
    this.nextCursor,
  });
  final List<HelpRequest> requests;
  final int total;
  final Map<String, int> counts;
  final String? nextCursor;

  static List<HelpRequest> _rows(Object? value) {
    if (value is! List || value.length > 50) _unverified();
    final rows = [for (final row in value) HelpRequest.parse(row)];
    if (rows.map((row) => row.id).toSet().length != rows.length) _unverified();
    return rows;
  }

  factory HelpPage.own(Map<String, dynamic> answer) =>
      HelpPage(_rows(answer['requests']));

  factory HelpPage.desk(Map<String, dynamic> answer) {
    final counts = answer['counts'];
    final next = answer['nextCursor'];
    if (answer['total'] is! int ||
        counts is! Map ||
        helpStates.keys.any((state) => counts[state] is! int) ||
        !(next == null || next is String)) {
      _unverified();
    }
    return HelpPage(
      _rows(answer['requests']),
      total: answer['total'] as int,
      counts: {
        for (final state in helpStates.keys) state: counts[state] as int,
      },
      nextCursor: next as String?,
    );
  }
}
