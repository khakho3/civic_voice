import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_icons.dart';
import '../core/theme/app_spacing.dart';
import '../services/maintenance_status_service.dart';

/// A Super Admin's announcement as a banner above the app. Closing it hides
/// that announcement on this device; a new or edited one shows again.
class AnnouncementBanner extends StatelessWidget {
  const AnnouncementBanner({super.key, required this.child, this.service});

  final Widget child;
  final MaintenanceStatusService? service;

  @override
  Widget build(BuildContext context) {
    final source = service ?? MaintenanceStatusService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([
        source.announcement,
        source.dismissedAnnouncement,
      ]),
      builder: (context, _) {
        final current = source.announcement.value;
        if (current == null ||
            source.dismissedAnnouncement.value == current.id) {
          return child;
        }
        final scheme = Theme.of(context).colorScheme;
        return Column(
          children: [
            Material(
              key: const ValueKey('announcement-banner'),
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
                        AppIcons.announcement,
                        size: 18,
                        color: scheme.onSecondaryContainer,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          current.message,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: scheme.onSecondaryContainer),
                        ),
                      ),
                      // No tooltip: the banner sits above the navigator, so
                      // there is no Overlay for one.
                      Semantics(
                        label: 'Close announcement',
                        button: true,
                        excludeSemantics: true,
                        child: IconButton(
                          key: const ValueKey('announcement-dismiss'),
                          onPressed: () =>
                              unawaited(source.dismissAnnouncement(current.id)),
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
      },
    );
  }
}
