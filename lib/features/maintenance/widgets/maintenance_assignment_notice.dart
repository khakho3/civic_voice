import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/compact_records.dart';

/// "No team yet" on Home, Tasks and Profile, the same words as the web.
class MaintenanceAssignmentNotice extends StatelessWidget {
  const MaintenanceAssignmentNotice({super.key, this.onRetry});

  static const title = 'No team yet';
  static const message =
      'Ask an administrator to add your account to a maintenance team. '
      'Your tasks will show here.';

  final Future<void> Function()? onRetry;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    liveRegion: true,
    child: CompactCard(
      child: AppStateMessage(
        icon: AppIcons.task,
        badgeColor: AppColors.primary,
        title: title,
        message: message,
        primaryActionLabel: onRetry == null ? null : 'Retry',
        onPrimaryAction: onRetry,
      ),
    ),
  );
}
