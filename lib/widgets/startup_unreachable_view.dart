import 'package:flutter/material.dart';

import '../core/theme/app_icons.dart';
import 'app_state_message.dart';

/// Launch fallback when someone is signed in but there's no saved session
/// to open and CivicVoice can't be reached. Replaces an endless wait with a
/// clear message, a retry, and a way back to Login.
class StartupUnreachableView extends StatelessWidget {
  const StartupUnreachableView({
    super.key,
    required this.retrying,
    required this.onRetry,
    required this.onSignInAgain,
  });

  final bool retrying;
  final Future<void> Function() onRetry;
  final Future<void> Function() onSignInAgain;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Semantics(
        liveRegion: true,
        child: AppStateMessage(
          key: const ValueKey('startup-unreachable'),
          icon: AppIcons.offline,
          title: "Can't reach CivicVoice",
          message: retrying
              ? 'Trying again…'
              : 'Check your connection and try again.',
          secondaryActionLabel: 'Sign in again',
          onSecondaryAction: retrying ? null : onSignInAgain,
          primaryActionLabel: 'Retry',
          onPrimaryAction: retrying ? null : onRetry,
        ),
      ),
    );
  }
}
