import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_spacing.dart';
import '../features/admin/models/admin_system_activity_data.dart';
import '../utils/time_ago.dart';
import 'info_button.dart';

const _roles = {
  'ADMIN': 'Admin',
  'MUNICIPAL': 'Municipal',
  'MAINTENANCE': 'Maintenance',
  'MINISTRY': 'Ministry',
  'CITIZEN': 'Citizen',
};

/// Both admin homes: the latest events, newest first. A dot shows how
/// serious each one is (red critical, amber alert, grey otherwise), and only
/// critical and alert events get a pill, so the serious ones stand out.
/// See all opens the Activity tab. Same layout and wording as the web's
/// RecentActivity.
class RecentActivityCard extends StatelessWidget {
  const RecentActivityCard({
    super.key,
    required this.events,
    this.note,
    this.noteInfo,
    this.onSeeAll,
    this.now,
    this.limit = 5,
  });

  final List<ActivityItem> events;
  final String? note;

  /// Longer explanation of [note], behind the shared info icon beside it.
  final String? noteInfo;
  final VoidCallback? onSeeAll;
  final DateTime? now;
  final int limit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final rows = events.take(limit).toList();
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  'Recent activity',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            if (onSeeAll != null)
              PressScale(child: TextButton(onPressed: onSeeAll, child: const Text('See all'))),
          ],
        ),
        if (note != null) ...[
          const SizedBox(height: AppSpacing.xs),
          if (noteInfo == null)
            Text(note!, style: muted)
          else
            Row(
              children: [
                Flexible(child: Text(note!, style: muted)),
                InfoButton(title: 'Audit collection', message: noteInfo!),
              ],
            ),
        ],
        if (rows.isEmpty && note == null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text('No activity yet.', style: muted),
        ],
        if (rows.isNotEmpty) const SizedBox(height: AppSpacing.xs),
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) Divider(height: 1, color: semantic.glassBorder),
          _Row(event: rows[i], now: now),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.event, this.now});

  final ActivityItem event;
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final (Color tone, Color ink, String? label) = switch (event.severity) {
      ActivitySeverity.critical => (
        semantic.error,
        semantic.errorText,
        'Critical',
      ),
      ActivitySeverity.alert => (
        semantic.warning,
        semantic.warningText,
        'Alert',
      ),
      _ => (
        theme.colorScheme.onSurfaceVariant,
        theme.colorScheme.onSurfaceVariant,
        null,
      ),
    };
    final role = _roles[event.actorRole];
    final who = event.actorName == null
        ? 'System'
        : role == null
        ? event.actorName!
        : '${event.actorName} ($role)';
    final meta = '$who · ${timeAgo(event.timestamp, now: now)}';
    return Padding(
      key: ValueKey('recent-activity-${event.id ?? event.title}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: tone, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(event.title, style: theme.textTheme.labelLarge),
                const SizedBox(height: 2),
                Text(
                  meta,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (label != null) ...[
            const SizedBox(width: AppSpacing.sm),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: tone.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
