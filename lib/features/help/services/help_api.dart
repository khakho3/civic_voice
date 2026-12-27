import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../services/api_client.dart';
import '../../../services/notification_inbox_directory.dart';
import '../../admin/services/admin_resource.dart';
import '../models/help.dart';

/// Sent with a new request so a problem can be found: "App 1.0.5, Android".
String helpClient() => [
  'App ${ApiClient.appVersion ?? ''}'.trim(),
  switch (defaultTargetPlatform) {
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.android => 'Android',
    _ => 'other',
  },
].join(', ');

Future<String> _signedIn() async {
  final token = Firebase.apps.isEmpty
      ? null
      : await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) throw StateError('Sign in required');
  return token;
}

/// The sender's calls. Tests replace it.
class HelpApi {
  const HelpApi();

  AdminResource<HelpPage> requests() => AdminResource<HelpPage>(
    owner: () => currentInboxOwner()?.key,
    fetch: (token) => ApiClient.instance.helpRequests(idToken: token),
    parse: HelpPage.own,
  );

  AdminResource<HelpRequest> request(String id) => AdminResource<HelpRequest>(
    owner: () => currentInboxOwner()?.key,
    fetch: (token) => ApiClient.instance.helpRequest(id, idToken: token),
    parse: HelpRequest.one,
  );

  Future<HelpRequest> ask(String topic, String message, String? email) async =>
      HelpRequest.one(
        await ApiClient.instance.askForHelp(
          idToken: await _signedIn(),
          topic: topic,
          message: message,
          email: email,
          client: helpClient(),
        ),
      );

  Future<HelpRequest> reply(String id, String message) async => HelpRequest.one(
    await ApiClient.instance.addHelpMessage(
      id,
      idToken: await _signedIn(),
      message: message,
    ),
  );
}

/// The Help Desk's calls. Tests replace it.
class HelpDeskApi {
  const HelpDeskApi();

  static String? _superAdmin() => verifiedSuperAdmin ? adminRequestKey() : null;

  AdminResource<HelpPage> page(String state, String query, String? cursor) =>
      AdminResource<HelpPage>(
        owner: _superAdmin,
        fetch: (token) => ApiClient.instance.helpDesk(
          idToken: token,
          state: state,
          query: query,
          cursor: cursor,
        ),
        parse: HelpPage.desk,
      );

  AdminResource<HelpRequest> request(String id) => AdminResource<HelpRequest>(
    owner: _superAdmin,
    fetch: (token) => ApiClient.instance.helpDeskRequest(id, idToken: token),
    parse: (answer) {
      final request = HelpRequest.one(answer);
      if (request.id != id) throw const FormatException('Wrong request');
      return request;
    },
  );

  Future<void> answer(String token, HelpRequest request, String message) async {
    HelpRequest.one(
      await ApiClient.instance.answerHelp(
        request.id,
        idToken: token,
        message: message,
        expectedUpdatedAt: request.updatedStamp,
      ),
    );
  }

  Future<void> setState(String token, HelpRequest request, String state) async {
    HelpRequest.one(
      await ApiClient.instance.setHelpState(
        request.id,
        idToken: token,
        state: state,
        expectedUpdatedAt: request.updatedStamp,
      ),
    );
  }

  Future<void> resend(
    String token,
    HelpRequest request,
    String messageId,
  ) async {
    HelpRequest.one(
      await ApiClient.instance.resendHelpEmail(
        request.id,
        messageId,
        idToken: token,
      ),
    );
  }
}
