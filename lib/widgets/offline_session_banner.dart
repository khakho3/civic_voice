import 'package:civic_voice/core/widgets/press_scale.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_icons.dart';
import '../core/theme/app_spacing.dart';
import '../services/startup_connection.dart';

/// Shown above the app when someone opened on their saved session but the
/// session check couldn't reach CivicVoice. Says the data on screen is the
/// saved copy and offers a retry. Hidden when nobody is signed in.
class OfflineSessionBanner extends StatelessWidget {
  const OfflineSessionBanner({
    super.key,
    required this.child,
    required this.isSignedIn,
    required this.onRetry,
    this.connection,
  });

  final Widget child;
  final bool Function() isSignedIn;
  final Future<void> Function() onRetry;
  final StartupConnection? connection;

  @override
  Widget build(BuildContext context) {
    final source = connection ?? StartupConnection.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([source.unreachable, source.retrying]),
      builder: (context, _) {
        if (!source.unreachable.value || !isSignedIn()) return child;
        final retrying = source.retrying.value;
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        return Column(
          children: [
            Material(
              key: const ValueKey('offline-session-banner'),
              color: scheme.surfaceContainerHighest,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSpacing.md,
                    right: AppSpacing.xs,
                    top: AppSpacing.xs,
                    bottom: AppSpacing.xs,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        AppIcons.offline,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            "Can't reach CivicVoice. Showing saved data.",
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                      ),
                      // No tooltip: the banner sits above the navigator, so
                      // there is no Overlay for one.
                      PressScale(child: TextButton(
                        key: const ValueKey('offline-session-retry'),
                        onPressed: retrying ? null : () => unawaited(onRetry()),
                        child: Text(retrying ? 'Trying' : 'Retry'),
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
      },
    );
  }
}
