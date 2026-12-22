import 'package:civic_voice/core/widgets/press_scale.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/app_cache_service.dart';
import '../../../services/biometric_auth_service.dart';
import '../../../services/screen_privacy_service.dart';
import '../../../services/session_scope.dart';
import '../widgets/auth_presentation.dart';

class BioLockScreen extends StatefulWidget {
  const BioLockScreen({
    super.key,
    required this.onAuthenticated,
    required this.onLogOut,
    this.checkAvailability,
    this.authenticate,
  });

  /// Fires on biometric success, or once the screen determines biometrics
  /// are no longer usable on this device. The caller decides what
  /// "unlocked" means.
  final VoidCallback onAuthenticated;

  /// Wired to the app's real shared sign-out path.
  final VoidCallback onLogOut;
  final Future<BiometricAvailability> Function()? checkAvailability;
  final Future<BiometricAuthResult> Function()? authenticate;

  @override
  State<BioLockScreen> createState() => _BioLockScreenState();
}

enum _LockPhase { checkingAvailability, unavailable, prompting, failed }

class _BioLockScreenState extends State<BioLockScreen> {
  late final SessionScope _scope;
  _LockPhase _phase = _LockPhase.checkingAvailability;
  BiometricAuthFailureReason _failureReason = BiometricAuthFailureReason.other;

  @override
  void initState() {
    super.initState();
    _scope = SessionScope.capture();
    unawaited(ScreenPrivacyService.instance.setLocked(true));
    _checkAvailability();
  }

  @override
  void dispose() {
    unawaited(ScreenPrivacyService.instance.setLocked(false));
    super.dispose();
  }

  Future<void> _checkAvailability() async {
    final availability =
        await (widget.checkAvailability ??
            BiometricAuthService.instance.checkAvailability)();
    if (!mounted || !_scope.isCurrent) return;
    if (availability != BiometricAvailability.available) {
      setState(() => _phase = _LockPhase.unavailable);
      return;
    }
    setState(() => _phase = _LockPhase.prompting);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scope.isCurrent) _authenticate();
    });
  }

  Future<void> _authenticate() async {
    if (!_scope.isCurrent) return;
    if (_phase != _LockPhase.prompting) {
      setState(() => _phase = _LockPhase.prompting);
    }
    final result =
        await (widget.authenticate ??
            BiometricAuthService.instance.authenticate)();
    if (!mounted || !_scope.isCurrent) return;
    if (result.successful) {
      widget.onAuthenticated();
      return;
    }
    final reason = result.failureReason ?? BiometricAuthFailureReason.other;
    setState(() {
      _failureReason = reason;
      _phase = reason == BiometricAuthFailureReason.unavailable
          ? _LockPhase.unavailable
          : _LockPhase.failed;
    });
  }

  Future<void> _continueWithoutBiometrics() async {
    if (!_scope.isCurrent) return;
    await AppCacheService.instance.setBiometricLockEnabled(false);
    if (mounted && _scope.isCurrent) widget.onAuthenticated();
  }

  String get _failureMessage => switch (_failureReason) {
    BiometricAuthFailureReason.canceled => 'Not unlocked. Try again.',
    BiometricAuthFailureReason.lockedOut =>
      'Too many tries. Wait a moment, then try again.',
    BiometricAuthFailureReason.unavailable => _unavailableMessage,
    BiometricAuthFailureReason.other => "That didn't work. Try again.",
  };

  static const _unavailableMessage =
      'Biometrics are no longer available on this device.';

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: AuthBackdrop(
          child: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: constraints.maxHeight - (AppSpacing.lg * 2),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppBreakpoints.standardMobile,
                      ),
                      // One steady header for every state, one short
                      // status line, then the actions: Log Out above the
                      // main action (main action last).
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const AuthBrandHeader(
                            title: 'CivicVoice is locked',
                            supportingText:
                                'Unlock with your fingerprint or face.',
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          _LockContent(
                            phase: _phase,
                            failureMessage: _failureMessage,
                            unavailableMessage: _unavailableMessage,
                          ),
                          const SizedBox(height: AppSpacing.xl),
                          PressScale(
                            child: TextButton.icon(
                              onPressed: () {
                                if (_scope.isCurrent) widget.onLogOut();
                              },
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.error,
                              ),
                              icon: const Icon(AppIcons.logOut),
                              label: const Text('Log Out'),
                            ),
                          ),
                          if (_phase == _LockPhase.failed) ...[
                            const SizedBox(height: AppSpacing.sm),
                            PressScale(
                              child: FilledButton.icon(
                                onPressed: _authenticate,
                                icon: const Icon(AppIcons.biometricLock),
                                label: const Text('Unlock'),
                              ),
                            ),
                          ] else if (_phase == _LockPhase.unavailable) ...[
                            const SizedBox(height: AppSpacing.sm),
                            PressScale(
                              child: FilledButton(
                                onPressed: _continueWithoutBiometrics,
                                child: const Text('Continue'),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The fingerprint badge and one short line saying where things stand.
class _LockContent extends StatelessWidget {
  const _LockContent({
    required this.phase,
    required this.failureMessage,
    required this.unavailableMessage,
  });

  final _LockPhase phase;
  final String failureMessage;
  final String unavailableMessage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final problem =
        phase == _LockPhase.failed || phase == _LockPhase.unavailable;
    final status = switch (phase) {
      _LockPhase.checkingAvailability => 'Checking app lock…',
      _LockPhase.prompting => 'Waiting for your fingerprint or face…',
      _LockPhase.failed => failureMessage,
      _LockPhase.unavailable => unavailableMessage,
    };
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: (problem ? semantic.warning : theme.colorScheme.primary)
                .withValues(alpha: 0.14),
          ),
          child: Icon(
            AppIcons.biometricLock,
            size: AppIconSize.lg,
            color: problem ? semantic.warningText : semantic.actionText,
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          liveRegion: true,
          child: Text(
            status,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: problem
                  ? theme.colorScheme.onSurface
                  : theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
