import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/theme/app_icons.dart';
import '../core/theme/app_spacing.dart';
import '../services/app_version.dart';
import '../services/maintenance_status_service.dart';
import 'app_state_message.dart';
import 'app_message.dart';

/// Sits inside [MaintenanceGate]. When a Super Admin has set a minimum app
/// version newer than this install, everyone sees an update page: the API
/// refuses an older app anyway, so there is nothing to let through.
class AppUpdateGate extends StatefulWidget {
  const AppUpdateGate({
    super.key,
    required this.child,
    required this.installedVersion,
    this.storeUrl,
    this.service,
    this.openStore,
  });

  final Widget child;

  /// This install's version, or null when it couldn't be read (never blocks).
  final String? installedVersion;

  /// Where to update, when there is one for this platform.
  final Uri? storeUrl;
  final MaintenanceStatusService? service;
  final Future<bool> Function(Uri url)? openStore;

  /// The Play Store page for [packageName] on Android; null elsewhere, since
  /// the App Store needs an app id this build doesn't know.
  static Uri? storeUrlFor(String? packageName) =>
      defaultTargetPlatform == TargetPlatform.android &&
          packageName != null &&
          packageName.isNotEmpty
      ? Uri.https('play.google.com', '/store/apps/details', {'id': packageName})
      : null;

  @override
  State<AppUpdateGate> createState() => _AppUpdateGateState();
}

class _AppUpdateGateState extends State<AppUpdateGate> {
  bool _checking = false;

  MaintenanceStatusService get _service =>
      widget.service ?? MaintenanceStatusService.instance;

  Future<void> _retry() async {
    setState(() => _checking = true);
    await _service.refresh();
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _openStore() async {
    final url = widget.storeUrl;
    if (url == null) return;
    final open =
        widget.openStore ??
        (u) => launchUrl(u, mode: LaunchMode.externalApplication);
    final opened = await open(url).catchError((_) => false);
    if (!opened && mounted) {
      showAppMessage(
        context,
        'The store could not be opened.',
        tone: AppMessageTone.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: _service.minAppVersion,
      builder: (context, minimum, _) {
        if (!appUpdateRequired(
          installed: widget.installedVersion,
          minimum: minimum,
        )) {
          return widget.child;
        }
        final store = widget.storeUrl != null;
        return Scaffold(
          key: const ValueKey('app-update-page'),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: AppStateMessage(
                    icon: AppIcons.appUpdate,
                    title: 'Update CivicVoice',
                    message:
                        'This version (${widget.installedVersion}) is no longer supported. Update to $minimum or newer to keep using CivicVoice. Your saved drafts stay on this phone.',
                    primaryActionLabel: store
                        ? 'Update now'
                        : (_checking ? 'Checking' : 'Check again'),
                    onPrimaryAction: store
                        ? () => unawaited(_openStore())
                        : (_checking ? null : _retry),
                    secondaryActionLabel: store
                        ? (_checking ? 'Checking' : 'Check again')
                        : null,
                    onSecondaryAction: store && !_checking ? _retry : null,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
