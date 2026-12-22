import 'package:flutter/material.dart';

import '../core/theme/app_icons.dart';
import '../core/theme/app_spacing.dart';
import '../services/maintenance_status_service.dart';
import 'app_state_message.dart';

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
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _service.status,
        _service.blockedCount,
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
          return widget.child;
        }
        if (widget.isSuperAdmin()) {
          return _SuperAdminBanner(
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
    final startedText = started == null
        ? ''
        : ' Started ${MaterialLocalizations.of(context).formatMediumDate(started)}, '
              '${MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(started))}.';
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
                    '${status.message ?? 'CivicVoice is down for planned maintenance. Please try again soon.'}$startedText',
                primaryActionLabel: checking ? 'Checking' : 'Retry',
                onPrimaryAction: checking ? null : onRetry,
                secondaryActionLabel: 'Administrator sign-in',
                onSecondaryAction: onAdminSignIn,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SuperAdminBanner extends StatelessWidget {
  const _SuperAdminBanner({required this.child, this.onOpenSettings});

  final Widget child;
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
                      'Maintenance mode is on. Only Super Admins can use CivicVoice.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onTertiaryContainer,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (onOpenSettings != null)
                    TextButton(
                      onPressed: onOpenSettings,
                      child: const Text('Settings'),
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
