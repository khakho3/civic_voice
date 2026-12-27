import 'package:flutter/material.dart';

import '../core/widgets/ghana_refresh_indicator.dart';

/// Shown while a session is torn down, in place of the account's screens.
class SigningOutView extends StatelessWidget {
  const SigningOutView({super.key});

  /// Takes over at once, so the screens under it are gone before any record
  /// is cleared.
  static Route<void> route() => PageRouteBuilder<void>(
    settings: const RouteSettings(name: '/signing-out'),
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (_, _, _) => const SigningOutView(),
  );

  @override
  Widget build(BuildContext context) => const PopScope(
    canPop: false,
    child: Scaffold(body: GhanaLoadingIndicator(label: 'Signing out')),
  );
}
