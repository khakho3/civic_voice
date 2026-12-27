import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../services/api_client.dart';
import '../../../services/live_reads.dart';
import '../../../services/live_updates.dart';
import 'admin_resource.dart';

/// How many requests wait on the Help Desk, for the sidebar's count. Only the
/// Super Admin who asked sees the answer.
class HelpDeskCount extends ChangeNotifier {
  HelpDeskCount._();
  static final HelpDeskCount instance = HelpDeskCount._();

  String? _owner, _asked;
  int _waiting = 0;
  bool _reading = false, _listening = false;

  int get waiting =>
      _owner != null && _owner == adminRequestKey() ? _waiting : 0;

  /// Reads it once for this account; changes to Help read it again.
  void ensure() {
    if (Firebase.apps.isEmpty || !verifiedSuperAdmin) return;
    if (!_listening) {
      _listening = true;
      LiveUpdates.instance.subscribe(
        LiveRead(topics: const {'help'}, read: _read).hear,
      );
    }
    // Asked once per account, so a failed read is not repeated on every
    // rebuild.
    if (_asked != adminRequestKey()) {
      _asked = adminRequestKey();
      unawaited(_read());
    }
  }

  Future<void> _read() async {
    final owner = adminRequestKey();
    if (owner == null || !verifiedSuperAdmin || _reading) return;
    _reading = true;
    try {
      final token = await FirebaseAuth.instance.currentUser?.getIdToken();
      if (token == null) return;
      final answer = await ApiClient.instance.helpDesk(idToken: token);
      final counts = answer['counts'];
      if (owner != adminRequestKey() || counts is! Map) return;
      _owner = owner;
      _waiting = counts['WAITING'] is int ? counts['WAITING'] as int : 0;
      notifyListeners();
    } catch (_) {
      // The count is left off; the Help Desk itself says what went wrong.
    } finally {
      _reading = false;
    }
  }
}
