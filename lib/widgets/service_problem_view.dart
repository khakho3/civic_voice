import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/service_reach.dart';
import '../services/startup_connection.dart';
import 'app_message.dart';
import 'app_state_message.dart';
import 'compact_records.dart';

/// Builds with the reason CivicVoice isn't answering, or null when the
/// failure was something else.
///
/// It holds on to the reason it was first shown with: another request
/// getting through must not reword a message still on screen.
class ServiceProblemBuilder extends StatefulWidget {
  const ServiceProblemBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, ServiceProblem? problem) builder;

  /// Whether something under [context] already says why loading failed.
  static bool isShownUnder(BuildContext context) {
    var found = false;
    void visit(Element element) {
      if (found) return;
      if (element.widget is ServiceProblemBuilder) {
        found = true;
      } else {
        element.visitChildElements(visit);
      }
    }

    context.visitChildElements(visit);
    return found;
  }

  @override
  State<ServiceProblemBuilder> createState() => _ServiceProblemBuilderState();
}

class _ServiceProblemBuilderState extends State<ServiceProblemBuilder> {
  final _reach = ServiceReach.instance.problem;
  late ServiceProblem? _problem = _reach.value;

  @override
  void initState() {
    super.initState();
    _reach.addListener(_changed);
  }

  @override
  void dispose() {
    _reach.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (_reach.value != null) setState(() => _problem = _reach.value);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _problem);
}

/// The full state for a page that has nothing to show because loading
/// failed. Says whether the phone is offline, CivicVoice can't be reached or
/// the service is down; [title] and [message] cover any other failure.
class LoadFailedMessage extends StatelessWidget {
  const LoadFailedMessage({
    super.key,
    required this.title,
    this.message = 'Please try again.',
    this.problem,
    this.known = false,
    required this.onRetry,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.bordered = false,
  });

  final String title;
  final String message;

  /// What this page's own read ran into, when it knows. Without it, the last
  /// failed request tells.
  final ServiceProblem? problem;

  /// The page read its own failure, so no [problem] means it was not the
  /// connection or the service.
  final bool known;
  final FutureOr<void> Function()? onRetry;
  final String? secondaryActionLabel;
  final FutureOr<void> Function()? onSecondaryAction;
  final bool bordered;

  @override
  Widget build(BuildContext context) => ServiceProblemBuilder(
    builder: (context, last) {
      final problem = switch (this.problem) {
        null => known ? null : last,
        final own => last == ServiceProblem.offline ? last : own,
      };
      return Semantics(
        liveRegion: true,
        child: AppStateMessage(
          icon: problem == null || problem == ServiceProblem.unavailable
              ? AppIcons.warning
              : AppIcons.offline,
          badgeColor: AppColors.error,
          title: problem?.title ?? title,
          message: problem?.message ?? message,
          primaryActionLabel: 'Try again',
          onPrimaryAction: onRetry == null
              ? null
              : () async {
                  // Still failing keeps this page up, which says it all.
                  try {
                    await onRetry!();
                  } catch (_) {}
                },
          primaryActionColor: AppColors.error,
          secondaryActionLabel: secondaryActionLabel,
          onSecondaryAction: onSecondaryAction,
          bordered: bordered,
        ),
      );
    },
  );
}

/// The line above content that stayed after a failed refresh, on screens
/// that keep one there. [stale] says what may be out of date.
class RefreshFailedNote extends StatelessWidget {
  const RefreshFailedNote({super.key, required this.stale, this.onRetry});

  final String stale;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ServiceProblemBuilder(
    builder: (context, problem) => CompactNotice(
      text: '${problem?.sentence ?? 'Could not refresh.'} $stale',
      icon: problem == null || problem == ServiceProblem.unavailable
          ? AppIcons.warning
          : AppIcons.offline,
      action: onRetry == null ? null : 'Try again',
      onAction: onRetry,
    ),
  );
}

/// Longest a refresh may look busy, even over several requests.
const refreshLimit = Duration(seconds: 20);

/// Runs [refresh] for the page at [context]. When it fails and the page
/// doesn't say so itself, the message bar does, with [retry] to try again.
///
/// Most directories keep a failure to themselves, so this also notices one
/// from [ServiceReach]. Returns the bar it showed, if any.
Future<RefreshMessage?> refreshOrSay(
  BuildContext context,
  Future<void> Function() refresh, {
  required VoidCallback retry,
}) async {
  final reach = ServiceReach.instance;
  final before = reach.failures;
  var failed = false;
  ServiceProblem? problem;
  try {
    await refresh().timeout(refreshLimit);
  } catch (error) {
    failed = true;
    problem = serviceProblemOf(error);
  }
  if (reach.failures > before) {
    failed = true;
    problem = reach.lastProblem;
  }
  if (!failed) {
    final startup = StartupConnection.instance;
    if (startup.unreachable.value) startup.onReachable?.call();
    return null;
  }
  // The page may be about to swap its content for a failure state.
  WidgetsBinding.instance.ensureVisualUpdate();
  await WidgetsBinding.instance.endOfFrame;
  if (!context.mounted || ServiceProblemBuilder.isShownUnder(context)) {
    return null;
  }
  // A page left behind a new one has nobody reading it.
  if (ModalRoute.isCurrentOf(context) == false) return null;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final bar = showAppMessage(
    context,
    '${problem?.sentence ?? "Couldn't refresh."} Showing saved data.',
    tone: AppMessageTone.warning,
    action: SnackBarAction(label: 'Try again', onPressed: retry),
  );
  return messenger == null || bar == null
      ? null
      : RefreshMessage(messenger, bar);
}

/// The message bar shown for one page, to take away when it no longer holds.
class RefreshMessage {
  RefreshMessage(this._messenger, this._bar) {
    unawaited(_bar.closed.then((_) => _open = false));
  }

  final ScaffoldMessengerState _messenger;
  final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> _bar;
  bool _open = true;

  void close() {
    if (_open && _messenger.mounted) _bar.close();
    _open = false;
  }
}
