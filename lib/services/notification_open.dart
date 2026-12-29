import 'dart:async';

import 'package:flutter/widgets.dart';

import '../models/app_role.dart';
import '../models/notification_inbox.dart';
import 'notification_inbox_directory.dart';
import 'notification_navigation.dart';

/// Opens what a tapped notification is about, whether the tap was on the
/// phone's notification or on the banner inside the app. The row comes from a
/// freshly read inbox and is marked read first. One that can't be opened goes
/// to [fallback], the person's notifications page. Nothing opens once
/// [canOpen] is false.
Future<void> openNotification({
  required NotificationInboxDirectory inbox,
  required Object? id,
  required AppRole role,
  required String? fallback,
  required bool Function() canOpen,
  required void Function(String route, Object? arguments) push,
  Future<InboxNavigation> Function(InboxNotification item, AppRole role)
      resolve =
      resolveInboxNotification,
}) async {
  await inbox.refresh(reset: true);
  await _settled(inbox);
  if (!canOpen()) return;
  final matches = inbox.page?.rows.where((row) => row.id == id);
  if (matches != null && matches.isNotEmpty) {
    try {
      final item = matches.first;
      if (!await inbox.act([item.id], 'read')) {
        throw StateError('Unconfirmed update');
      }
      if (!canOpen()) return;
      final target = await resolve(item, role);
      if (!canOpen()) return;
      push(target.route, target.arguments);
      return;
    } catch (_) {
      // Unavailable records and older-page rows open the owner's inbox.
    }
  }
  if (!canOpen()) return;
  if (fallback != null) push(fallback, null);
}

/// Opens [route] for a tapped notification. A record that is already on screen
/// is opened again in its own place: a second copy on top would leave the old
/// one behind it, waiting at the next Back.
void showOpened(NavigatorState navigator, String route, Object? arguments) {
  Route<dynamic>? top;
  navigator.popUntil((current) {
    top = current;
    return true;
  });
  final open = top?.settings.name == route && Uri.parse(route).hasQuery;
  if (open) {
    navigator.pushReplacementNamed(route, arguments: arguments);
  } else {
    navigator.pushNamed(route, arguments: arguments);
  }
}

/// Waits for the inbox to stop reading. Coming back to the app reads it too,
/// and that newer read replaces the one asked for here, which then returns
/// with the old page still in place.
Future<void> _settled(NotificationInboxDirectory inbox) async {
  bool busy() => inbox.status == InboxStatus.loading || inbox.writing;
  if (!busy()) return;
  final done = Completer<void>();
  void listen() {
    if (!busy() && !done.isCompleted) done.complete();
  }

  inbox.addListener(listen);
  try {
    await done.future.timeout(const Duration(seconds: 20), onTimeout: () {});
  } finally {
    inbox.removeListener(listen);
  }
}
