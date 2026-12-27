import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'busy_indicator.dart';

/// Shown while a session is torn down, in place of the account's screens.
class SigningOutView extends StatelessWidget {
  const SigningOutView({super.key});

  /// The same size as the web app's page loader.
  static const double _orbSize = 64;

  /// Takes over at once, so the screens under it are gone before any record
  /// is cleared.
  static Route<void> route() => PageRouteBuilder<void>(
    settings: const RouteSettings(name: '/signing-out'),
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => const SigningOutView(),
  );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Center(
          child: Semantics(
            liveRegion: true,
            label: 'Signing out…',
            child: ExcludeSemantics(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const BusyIndicator(size: _orbSize),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    'Signing out…',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
