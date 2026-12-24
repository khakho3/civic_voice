import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/press_scale.dart';
import 'account_menu_button.dart';
import 'count_badge.dart';
import 'role_sidebar.dart';

/// The 64 px bar above the page beside the sidebar, the same for every role
/// (Figma 15:24): Back and the parent page on detail pages, the title, then
/// the bell with its number and the account menu. Phones keep each role's own
/// header.
class WideTopBar extends StatelessWidget {
  const WideTopBar({
    super.key,
    required this.title,
    this.parent,
    this.onBack,
    this.unread,
    this.onNotifications,
    this.onShare,
    this.account,
    this.onProfile,
    this.showProfile = true,
    this.showAccount = true,
  });

  final String title;

  /// The page a detail page belongs to, small above the title.
  final String? parent;
  final VoidCallback? onBack;
  final LiveCount? unread;
  final VoidCallback? onNotifications;

  /// Puts Share at the top right, on a report that may be shared.
  final VoidCallback? onShare;

  /// The signed-in person's name, for the initials.
  final AccountName? account;
  final VoidCallback? onProfile;
  final bool showProfile;
  final bool showAccount;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final textTheme = Theme.of(context).textTheme;
    final colors = Theme.of(context).colorScheme;
    final account = this.account;
    // At large text sizes there is only room for the title.
    final showParent =
        parent != null && MediaQuery.textScalerOf(context).scale(1) <= 1.3;
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      shape: Border(bottom: BorderSide(color: semantic.glassBorder)),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppDimensions.headerHeight,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: WideContent.gutterOf(context) + AppSpacing.md,
            ),
            child: Row(
              children: [
                if (onBack != null) ...[
                  _BackButton(onPressed: onBack!),
                  const SizedBox(width: AppSpacing.md),
                ],
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (showParent)
                        Text(
                          parent!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onShare != null)
                  IconButton(
                    key: const ValueKey('citizen-share-top'),
                    tooltip: 'Share report',
                    onPressed: onShare,
                    icon: const Icon(AppIcons.share),
                  ),
                if (onNotifications != null)
                  _Bell(unread: unread, onPressed: onNotifications!),
                if (showAccount) ...[
                  const SizedBox(width: AppSpacing.sm),
                  if (account == null)
                    AccountMenuButton(
                      initials: '',
                      onProfile: onProfile,
                      showProfile: showProfile,
                    )
                  else
                    ListenableBuilder(
                      listenable: account.changes,
                      builder: (context, _) => AccountMenuButton(
                        initials: accountInitials(account.read()),
                        onProfile: onProfile,
                        showProfile: showProfile,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The signed-in person's name, wherever their role keeps it.
class AccountName {
  const AccountName(this.changes, this.read);

  final Listenable changes;
  final String Function() read;
}

/// First letters of the first and last name, or empty for no name.
String accountInitials(String name) {
  final parts = [
    for (final part in name.trim().split(RegExp(r'\s+')))
      if (part.isNotEmpty) part,
  ];
  if (parts.isEmpty) return '';
  final first = parts.first.characters.first;
  return (parts.length == 1 ? first : first + parts.last.characters.first)
      .toUpperCase();
}

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => PressScale(
    child: IconButton.outlined(
      tooltip: 'Back',
      onPressed: onPressed,
      icon: const Icon(AppIcons.back, size: AppIconSize.md),
      style: IconButton.styleFrom(
        foregroundColor: Theme.of(context).colorScheme.onSurface,
        fixedSize: const Size.square(40),
        minimumSize: const Size.square(40),
        padding: EdgeInsets.zero,
        side: BorderSide(color: AppSemanticColors.of(context).glassBorder),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.allSm),
      ),
    ),
  );
}

class _Bell extends StatelessWidget {
  const _Bell({required this.unread, required this.onPressed});

  final LiveCount? unread;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    Widget bell(int count) => Semantics(
      container: true,
      button: true,
      label: count > 0 ? 'Notifications, $count unread' : 'Notifications',
      onTap: onPressed,
      excludeSemantics: true,
      child: IconButton(
        tooltip: 'Notifications',
        onPressed: onPressed,
        icon: CountBadge.on(
          count: count,
          child: Icon(
            AppIcons.notifications,
            size: AppIconSize.standard,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
    final unread = this.unread;
    if (unread == null) return bell(0);
    return ListenableBuilder(
      listenable: unread.changes,
      builder: (context, _) => bell(unread.read()),
    );
  }
}
