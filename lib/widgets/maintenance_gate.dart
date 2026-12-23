import 'package:civic_voice/core/widgets/press_scale.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_icons.dart';
import '../core/theme/app_spacing.dart';
import '../services/maintenance_status_service.dart';
import 'app_state_message.dart';
import 'app_message.dart';

/// Sits above the app's navigator. While maintenance mode is on, everyone
/// but a Super Admin sees the maintenance page; a Super Admin keeps using
/// the app under a banner. "Administrator sign-in" lets the sign-in screens
/// through until the next 503 MAINTENANCE reply.
class MaintenanceGate extends StatefulWidget {
  const MaintenanceGate({
    super.key,
    required this.child,
    required this.isSuperAdmin,
    required this.onAdminSignIn,
    this.onOpenSettings,
    this.roleChanges,
    this.service,
  });

  final Widget child;
  final bool Function() isSuperAdmin;
  final Future<void> Function() onAdminSignIn;
  final VoidCallback? onOpenSettings;
  final Listenable? roleChanges;
  final MaintenanceStatusService? service;

  @override
  State<MaintenanceGate> createState() => _MaintenanceGateState();
}

class _MaintenanceGateState extends State<MaintenanceGate> {
  bool _signInAllowed = false;
  bool _checking = false;
  int _seenBlocks = 0;

  MaintenanceStatusService get _service =>
      widget.service ?? MaintenanceStatusService.instance;

  Future<void> _retry() async {
    setState(() => _checking = true);
    await _service.refresh();
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _adminSignIn() async {
    setState(() => _signInAllowed = true);
    await widget.onAdminSignIn();
  }

  @override
  void initState() {
    super.initState();
    unawaited(_service.loadDismissedNotice());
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
        if (!status.maintenanceMode) {
          _signInAllowed = false;
          final dismissed = _service.dismissedNotice.value;
          if (status.hasUpcoming &&
              (dismissed == null ||
                  !dismissed.isAtSameMomentAs(status.upcomingStartsAt!))) {
            return _UpcomingNotice(
              status: status,
              onDismiss: () =>
                  unawaited(_service.dismissNotice(status.upcomingStartsAt!)),
              child: widget.child,
            );
          }
          return widget.child;
        }
        if (widget.isSuperAdmin()) {
          return _SuperAdminBanner(
            endsAt: status.endsAt,
            onOpenSettings: widget.onOpenSettings,
            child: widget.child,
          );
        }
        if (_signInAllowed) return widget.child;
        return _MaintenancePage(
          status: status,
          checking: _checking,
          onRetry: _retry,
          onAdminSignIn: _adminSignIn,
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
                title: 'CivicVoice is under maintenance',
                message:
                    '${status.message ?? 'CivicVoice is down for planned maintenance. Please try again soon.'}$startedText$endsText',
                primaryActionLabel: checking ? 'Checking' : 'Retry',
                onPrimaryAction: checking ? null : onRetry,
                secondaryActionLabel: 'Administrator sign-in',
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
              PressScale(child: TextButton(
                key: const ValueKey('maintenance-support-email'),
                onPressed: () =>
                    _launch(context, Uri(scheme: 'mailto', path: email)),
                child: Text(email),
              )),
            if (phone != null)
              PressScale(child: TextButton(
                key: const ValueKey('maintenance-support-phone'),
                onPressed: () => _launch(
                  context,
                  Uri(
                    scheme: 'tel',
                    path: phone.replaceAll(RegExp(r'[^\d+]'), ''),
                  ),
                ),
                child: Text(phone),
              )),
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
    final scheme = Theme.of(context).colorScheme;
    final message = status.message == null ? '' : ' ${status.message}';
    return Column(
      children: [
        Material(
          key: const ValueKey('maintenance-notice'),
          color: scheme.secondaryContainer,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(
                left: AppSpacing.md,
                top: AppSpacing.xs,
                bottom: AppSpacing.xs,
              ),
              child: Row(
                children: [
                  Icon(
                    AppIcons.calendar,
                    size: 18,
                    color: scheme.onSecondaryContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Planned maintenance from ${_formatTime(context, status.upcomingStartsAt!)} to ${_formatTime(context, status.upcomingEndsAt!)}. CivicVoice will be unavailable then.$message',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                  // No tooltip: the gate sits above the navigator, so
                  // there is no Overlay for one.
                  Semantics(
                    label: 'Dismiss maintenance notice',
                    button: true,
                    excludeSemantics: true,
                    child: IconButton(
                      key: const ValueKey('maintenance-notice-dismiss'),
                      onPressed: onDismiss,
                      icon: Icon(
                        AppIcons.close,
                        size: 18,
                        color: scheme.onSecondaryContainer,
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

class _SuperAdminBanner extends StatelessWidget {
  const _SuperAdminBanner({
    required this.child,
    this.endsAt,
    this.onOpenSettings,
  });

  final Widget child;
  final DateTime? endsAt;
  final VoidCallback? onOpenSettings;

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
                    child: Text(
                      'Maintenance mode is on${endsAt == null ? '' : ' until ${_formatTime(context, endsAt!)}'}. Only Super Admins can use CivicVoice.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onTertiaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (onOpenSettings != null)
                    PressScale(child: TextButton(
                      onPressed: onOpenSettings,
                      child: const Text('Settings'),
                    )),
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
