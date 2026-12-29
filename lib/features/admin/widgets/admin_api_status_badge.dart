import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/breathing_dot.dart';
import '../models/admin_system_activity_data.dart';

/// The compact dashboard health badge. Sample state is explicit; live callers
/// supply only verified health. Reduced motion keeps the glow static.
class AdminApiStatusBadge extends StatelessWidget {
  const AdminApiStatusBadge({
    super.key,
    required this.stats,
    this.sample = false,
    this.offline = false,
    this.onTap,
  });

  final SystemHealthStats? stats;
  final bool sample;
  final bool offline;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final live = !sample;
    final online =
        !offline && stats?.apiOnline == true && stats?.databaseOnline == true;
    final unavailable = stats == null && !offline;
    final color = unavailable || !live
        ? Theme.of(context).colorScheme.onSurfaceVariant
        : online
        ? AppSemanticColors.of(context).successText
        : AppSemanticColors.of(context).errorText;
    return Material(
      color: color.withValues(alpha: 0.1),
      shape: StadiumBorder(
        side: BorderSide(color: color.withValues(alpha: 0.3)),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BreathingDot(
                color: color,
                // Down needs the attention as much as up; only an unknown state
                // and samples stand still.
                breathing: live && !unavailable,
                dotKey: const ValueKey('admin-api-status-dot'),
                haloKey: const ValueKey('admin-api-status-halo'),
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: Text(
                  'API: ${unavailable
                      ? 'Unavailable'
                      : !live
                      ? 'Sample'
                      : online
                      ? 'Online'
                      : 'Offline'}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: color,
                    fontWeight: AppFontWeight.semiBold,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
