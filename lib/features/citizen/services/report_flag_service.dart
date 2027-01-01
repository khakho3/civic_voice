import 'package:firebase_auth/firebase_auth.dart';

import '../../../services/api_client.dart';
import '../../help/services/help_api.dart' show helpClient;
import '../models/posting_rules.dart';

typedef FlagReport = Future<void> Function(String reportId, FlagReason reason);

/// Flags someone else's report. Super Admins get it on the Help Desk, and the
/// API stops showing that report to this person.
Future<void> flagReport(String reportId, FlagReason reason) async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) {
    throw const ApiException(
      statusCode: 401,
      message: 'Sign in again to flag this report.',
    );
  }
  await ApiClient.instance.flagReport(
    reportId,
    idToken: token,
    reason: reason.key,
    client: helpClient(),
  );
}
