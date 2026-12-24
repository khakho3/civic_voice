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
        return NoticeBar(
          key: const ValueKey('announcement-banner'),
          icon: AppIcons.announcement,
          message: current.message,
          closeLabel: 'Close announcement',
          closeKey: const ValueKey('announcement-dismiss'),
          onClose: () => unawaited(source.dismissAnnouncement(current.id)),
          child: child,
        );
      },
    );
  }
}

/// A closable notice at the very top, over the status bar's space, with the
/// app and its own bar moved down under it. It is outside every page, so it
/// stays put while they scroll or refresh.
class NoticeBar extends StatelessWidget {
  const NoticeBar({
    super.key,
    required this.icon,
    required this.message,
    required this.closeLabel,
    required this.onClose,
    required this.child,
    this.closeKey,
  });

  final IconData icon;
  final String message;
  final String closeLabel;
  final VoidCallback onClose;
  final Widget child;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Material(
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
                  Icon(icon, size: 18, color: scheme.onSecondaryContainer),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    // A long notice, or a large font, scrolls in the bar so
                    // the app below keeps most of the screen.
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: MediaQuery.sizeOf(context).height * .3,
                      ),
                      child: SingleChildScrollView(
                        child: Semantics(
                          container: true,
                          liveRegion: true,
                          child: Text(
                            message,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: scheme.onSecondaryContainer),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // No tooltip: the bar sits above the navigator, so there
                  // is no Overlay for one.
                  Semantics(
                    label: closeLabel,
                    button: true,
                    child: IconButton(
                      key: closeKey,
                      onPressed: onClose,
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
