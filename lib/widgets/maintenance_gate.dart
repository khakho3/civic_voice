import 'package:civic_voice/core/widgets/press_scale.dart';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_icons.dart';
import '../core/theme/app_spacing.dart';
import '../services/maintenance_status_service.dart';
import 'announcement_banner.dart';
import 'app_state_message.dart';
import 'app_message.dart';

/// Sits above the app's navigator. While maintenance mode is on, everyone
/// but a Super Admin sees the maintenance page; a Super Admin keeps using
/// the app under a banner. "Go to sign-in" lets the sign-in screens
/// through, under a banner too, until someone else signs in or the next 503
/// MAINTENANCE reply.
///
/// The app stays loaded, hidden, behind the page: what someone was typing is
/// still there when CivicVoice is back.
class MaintenanceGate extends StatefulWidget {
  const MaintenanceGate({
    super.key,
    required this.child,
    required this.isSuperAdmin,
    required this.onAdminSignIn,
    this.onOpenSettings,
    this.settingsOpen,
    this.isSignedIn,
    this.isSigningIn,
    this.onReopened,
    this.roleChanges,
    this.service,
  });

  final Widget child;
  final bool Function() isSuperAdmin;
  final Future<void> Function() onAdminSignIn;
  final VoidCallback? onOpenSettings;

  /// True while System Settings is the open screen, where the banner's own
  /// link to it would do nothing.
  final ValueListenable<bool>? settingsOpen;
  final bool Function()? isSignedIn;

  /// True while a sign-in is running, so a status read that lands meanwhile
  /// doesn't take the sign-in screen away from an administrator.
  final bool Function()? isSigningIn;

  /// Called when the maintenance page gives way to the app again.
  final VoidCallback? onReopened;
  final Listenable? roleChanges;
  final MaintenanceStatusService? service;

  @override
  State<MaintenanceGate> createState() => _MaintenanceGateState();
}

class _MaintenanceGateState extends State<MaintenanceGate> {
  bool _signInAllowed = false;

  /// Sign-in is being opened behind the page, which stays until it is there.
  bool _opening = false;
  bool _checking = false;
  int _seenBlocks = 0;
  bool _covered = false;

  MaintenanceStatusService get _service =>
      widget.service ?? MaintenanceStatusService.instance;

  Future<void> _retry() async {
    setState(() => _checking = true);
    await _service.refresh();
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _adminSignIn() async {
    setState(() => _opening = true);
    try {
      await widget.onAdminSignIn();
      // Only now: until the session is closed, someone is signed in, and the
      // sign-out itself may be answered with "under maintenance". Either would
      // take this permission back.
      _seenBlocks = _service.blockedCount.value;
      _signInAllowed = true;
    } finally {
      _opening = false;
      if (mounted) setState(() {});
    }
  }

  @override
  void initState() {
    super.initState();
    unawaited(_service.loadDismissedNotice());
  }

  /// Keeps the app at one place in the tree, shown or [covered].
  Widget _withPage(Widget child, {Widget? page}) {
    final covered = page != null;
    if (_covered && !covered) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onReopened?.call();
      });
    }
    _covered = covered;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeFocus(
          excluding: covered,
          child: TickerMode(
            enabled: !covered || _opening,
            child: Offstage(offstage: covered, child: child),
          ),
        ),
        ?page,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _service.status,
        _service.blockedCount,
        _service.dismissedNotice,
        ?widget.roleChanges,
      ]),
      builder: (context, _) {
        final status = _service.status.value;
        if (_service.blockedCount.value != _seenBlocks) {
          _seenBlocks = _service.blockedCount.value;
          _signInAllowed = false;
        }
        final signedIn = widget.isSignedIn?.call() ?? false;
        if (!signedIn && (widget.isSigningIn?.call() ?? false)) {
          _signInAllowed = true;
        }
        if (!status.maintenanceMode) {
          _signInAllowed = false;
          final dismissed = _service.dismissedNotice.value;
          if (status.hasUpcoming &&
              (dismissed == null ||
                  !dismissed.isAtSameMomentAs(status.upcomingStartsAt!))) {
            return _withPage(
              _UpcomingNotice(
                status: status,
                onDismiss: () =>
                    unawaited(_service.dismissNotice(status.upcomingStartsAt!)),
                child: widget.child,
              ),
            );
          }
          return _withPage(widget.child);
        }
        if (widget.isSuperAdmin()) {
          return _withPage(
            _MaintenanceBar(
              message:
                  'Maintenance mode is on${_until(context, status.endsAt)}. Only Super Admins can use CivicVoice.',
              onOpenSettings: widget.onOpenSettings,
              settingsOpen: widget.settingsOpen,
              child: widget.child,
            ),
          );
        }
        // Signed in as anyone else: the page comes before their dashboard.
        if (signedIn) _signInAllowed = false;
        if (_signInAllowed) {
          return _withPage(
            _MaintenanceBar(
              // It doesn't say who can still get in.
              message:
                  "Under maintenance${_until(context, status.endsAt)}. You can't sign in or report yet.",
              child: widget.child,
            ),
          );
        }
        return _withPage(
          widget.child,
          page: _MaintenancePage(
            status: status,
            checking: _checking,
            onRetry: _retry,
            onAdminSignIn: _adminSignIn,
          ),
        );
      },
    );
  }
}

class _MaintenancePage extends StatelessWidget {
  const _MaintenancePage({
    required this.status,
    required this.checking,
    required this.onRetry,
    required this.onAdminSignIn,
  });

  final MaintenanceStatus status;
  final bool checking;
  final Future<void> Function() onRetry;
  final Future<void> Function() onAdminSignIn;

  @override
  Widget build(BuildContext context) {
    final started = status.startedAt;
    final ends = status.endsAt;
    final startedText = started == null
        ? ''
        : ' Started ${_formatTime(context, started)}.';
    final endsText = ends == null
        ? ''
        : ' Expected back ${_formatTime(context, ends)}.';
    return Scaffold(
      key: const ValueKey('maintenance-page'),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: AppStateMessage(
                icon: AppIcons.maintenanceTeam,
                breathing: true,
                title: 'CivicVoice is under maintenance',
                message:
                    '${status.message ?? 'CivicVoice is down for planned maintenance. Please try again soon.'}$startedText$endsText',
                primaryActionLabel: checking ? 'Checking' : 'Retry',
                onPrimaryAction: checking ? null : onRetry,
                secondaryActionLabel: 'Go to sign-in',
                onSecondaryAction: onAdminSignIn,
                details: status.hasSupport
                    ? _SupportContact(
                        email: status.supportEmail,
                        phone: status.supportPhone,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The support contact a Super Admin set, as tappable mail and phone links,
/// so people know who to reach while CivicVoice is down.
class _SupportContact extends StatelessWidget {
  const _SupportContact({this.email, this.phone});

  final String? email;
  final String? phone;

  Future<void> _launch(BuildContext context, Uri uri) async {
    // A device with no mail or phone handler throws rather than returning
    // false; both show the same short message.
    var launched = false;
    try {
      launched = await launchUrl(uri);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      showAppMessage(
        context,
        'Could not open ${uri.scheme} on this device.',
        tone: AppMessageTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final email = this.email;
    final phone = this.phone;
    return Column(
      key: const ValueKey('maintenance-support'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Need help?',
          style: textTheme.bodySmall,
          textAlign: TextAlign.center,
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: AppSpacing.xs,
          children: [
            if (email != null)
              PressScale(
                child: TextButton(
                  key: const ValueKey('maintenance-support-email'),
                  onPressed: () =>
                      _launch(context, Uri(scheme: 'mailto', path: email)),
                  child: Text(email),
                ),
              ),
            if (phone != null)
              PressScale(
                child: TextButton(
                  key: const ValueKey('maintenance-support-phone'),
                  onPressed: () => _launch(
                    context,
                    Uri(
                      scheme: 'tel',
                      path: phone.replaceAll(RegExp(r'[^\d+]'), ''),
                    ),
                  ),
                  child: Text(phone),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

String _formatTime(BuildContext context, DateTime time) {
  final l = MaterialLocalizations.of(context);
  return '${l.formatMediumDate(time)}, ${l.formatTimeOfDay(TimeOfDay.fromDateTime(time))}';
}

/// Shown to everyone from 24 hours before a planned window. Closing it
/// hides it for that window only.
class _UpcomingNotice extends StatelessWidget {
  const _UpcomingNotice({
    required this.status,
    required this.onDismiss,
    required this.child,
  });

  final MaintenanceStatus status;
  final VoidCallback onDismiss;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final message = status.message == null ? '' : ' ${status.message}';
    return NoticeBar(
      key: const ValueKey('maintenance-notice'),
      icon: AppIcons.calendar,
      message:
          'Planned maintenance from ${_formatTime(context, status.upcomingStartsAt!)} to ${_formatTime(context, status.upcomingEndsAt!)}. CivicVoice will be unavailable then.$message',
      closeLabel: 'Close maintenance notice',
      closeKey: const ValueKey('maintenance-notice-dismiss'),
      onClose: onDismiss,
      child: child,
    );
  }
}

final _settingsClosed = ValueNotifier(false);

String _until(BuildContext context, DateTime? endsAt) =>
    endsAt == null ? '' : ' until ${_formatTime(context, endsAt)}';

/// Stays above the app for as long as maintenance lasts. It can't be closed.
class _MaintenanceBar extends StatelessWidget {
  const _MaintenanceBar({
    required this.message,
    required this.child,
    this.onOpenSettings,
    this.settingsOpen,
  });

  final String message;
  final Widget child;
  final VoidCallback? onOpenSettings;
  final ValueListenable<bool>? settingsOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
          key: const ValueKey('maintenance-banner'),
          color: scheme.tertiaryContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    AppIcons.maintenanceTeam,
                    size: 18,
                    color: scheme.onTertiaryContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Semantics(
                      container: true,
                      liveRegion: true,
                      child: Text(
                        message,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onTertiaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  if (onOpenSettings != null)
                    ValueListenableBuilder(
                      valueListenable: settingsOpen ?? _settingsClosed,
                      builder: (context, open, child) =>
                          // Keeps the bar the same height on every screen.
                          Visibility(
                            visible: !open,
                            maintainState: true,
                            maintainAnimation: true,
                            maintainSize: true,
                            child: child!,
                          ),
                      child: PressScale(
                        child: TextButton(
                          onPressed: onOpenSettings,
                          child: const Text('Settings'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: child,
          ),
        ),
      ],
    );
  }
}
