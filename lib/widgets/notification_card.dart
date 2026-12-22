import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// One notification card for every inbox (Dec 22, Franz picked Option B):
/// icon, title, time and unread dot on the first line, the report line
/// under it, then a small category chip. The whole card opens it. When the
/// list supports read state, a quiet ⋯ offers Mark read/unread and Delete
/// (swipe left still deletes; see [NotificationDismissBackground]).
/// Web's NotificationCard has the same parts in the same places.
class NotificationCard extends StatelessWidget {
  const NotificationCard({
    super.key,
    required this.title,
    required this.message,
    required this.timeLabel,
    required this.unread,
    this.icon = AppIcons.notifications,
    this.color,
    this.category,
    this.onTap,
    this.onToggleRead,
    this.onDelete,
    this.semanticsLabel,
  });

  final String title, message, timeLabel;
  final bool unread;
  final IconData icon;

  /// Tint for the icon badge and chip; defaults to the app's action gold.
  final Color? color;
  final String? category;
  final VoidCallback? onTap, onToggleRead, onDelete;
  final String? semanticsLabel;

  bool get _hasMenu => onToggleRead != null || onDelete != null;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final tint = color ?? semantic.actionFill;
    final foreground = color == null
        ? semantic.actionText
        : semantic.foregroundFor(tint);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Material(
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppComponentRadius.card,
        side: BorderSide(
          color: unread
              ? semantic.actionText.withValues(alpha: .4)
              : semantic.glassBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        button: true,
        label: semanticsLabel ?? '${unread ? 'Unread. ' : ''}$title. $message',
        excludeSemantics: false,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppSpacing.sm,
              _hasMenu ? AppSpacing.xs : AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: .12),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: foreground, size: 20),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              title,
                              style: theme.textTheme.titleSmall,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xs),
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(
                              timeLabel,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: muted,
                              ),
                            ),
                          ),
                          if (unread) ...[
                            const SizedBox(width: AppSpacing.xs),
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Semantics(
                                label: 'Unread',
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: semantic.actionFill,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        message,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: muted,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (category != null) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tint.withValues(alpha: .12),
                            borderRadius: AppRadius.allXl,
                          ),
                          child: Text(
                            category!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: foreground,
                              fontWeight: AppFontWeight.semiBold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (_hasMenu)
                  PopupMenuButton<String>(
                    tooltip: 'More',
                    enabled: onTap != null,
                    icon: Icon(AppIcons.more, size: 18, color: muted),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 160),
                    onSelected: (value) {
                      if (value == 'read') onToggleRead?.call();
                      if (value == 'delete') onDelete?.call();
                    },
                    itemBuilder: (context) => [
                      if (onToggleRead != null)
                        PopupMenuItem(
                          value: 'read',
                          child: Text(unread ? 'Mark read' : 'Mark unread'),
                        ),
                      if (onDelete != null)
                        PopupMenuItem(
                          value: 'delete',
                          child: Text(
                            'Delete',
                            style: TextStyle(color: semantic.errorText),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Swipe-left background shared by every inbox: a red strip with Delete.
class NotificationDismissBackground extends StatelessWidget {
  const NotificationDismissBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      alignment: AlignmentDirectional.centerEnd,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.error,
        borderRadius: AppComponentRadius.card,
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            AppIcons.delete,
            color: Colors.white,
            size: AppIconSize.standard,
          ),
          SizedBox(width: AppSpacing.xs),
          Text(
            'Delete',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
