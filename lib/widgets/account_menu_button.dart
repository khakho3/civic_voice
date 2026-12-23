import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../services/session_actions.dart' as session;
import '../services/notification_inbox_directory.dart' show currentInboxOwner;
import 'confirm_dialog.dart';
import 'kebab_menu_button.dart';
import 'app_message.dart';

Future<void> _confirmLogout(
  BuildContext context,
  Future<void> Function(BuildContext) endSession,
) async {
  final owner = currentInboxOwner()?.key;
  final confirmed = await showConfirmDialog(
    context,
    title: 'Log out?',
    message: "You'll need to sign back in to access CivicVoice.",
    confirmLabel: 'Log Out',
    destructive: true,
  );
  if (confirmed && context.mounted && owner == currentInboxOwner()?.key) {
    try {
      await endSession(context);
    } catch (_) {
      if (context.mounted) {
        showAppMessage(
          context,
          'Could not finish signing out. Please try again.',
          tone: AppMessageTone.error,
        );
      }
    }
  }
}

/// Account actions retain the shared native popup positioning and motion.
class AccountMenuButton extends StatefulWidget {
  const AccountMenuButton({
    super.key,
    this.onProfile,
    this.onSignOut,
    this.showProfile = true,
    this.initials,
  });

  /// Wide screens show these in a circle with a chevron instead of the three
  /// dots; empty shows a person icon. Null keeps the dots.
  final String? initials;
  final VoidCallback? onProfile;
  final Future<void> Function(BuildContext)? onSignOut;
  final bool showProfile;
  @override
  State<AccountMenuButton> createState() => _AccountMenuButtonState();
}

class _AccountMenuButtonState extends State<AccountMenuButton> {
  bool _pending = false;
  Future<void> _logout() async {
    if (_pending) return;
    setState(() => _pending = true);
    try {
      await _confirmLogout(context, widget.onSignOut ?? session.signOut);
    } finally {
      if (mounted) setState(() => _pending = false);
    }
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: _pending,
    child: KebabMenuButton<String>(
      enabled: !_pending,
      tooltip: 'Account options',
      trigger: widget.initials == null
          ? null
          : _AccountAvatar(initials: widget.initials!),
      onSelected: (value) {
        if (value == 'profile') {
          widget.onProfile?.call();
        } else {
          _logout();
        }
      },
      itemBuilder: (context) => [
        if (widget.showProfile)
          PopupMenuItem(
            value: 'profile',
            enabled: widget.onProfile != null,
            child: const Row(
              children: [
                Icon(AppIcons.profile),
                SizedBox(width: AppSpacing.sm),
                Text('Profile'),
              ],
            ),
          ),
        PopupMenuItem(
          value: 'logout',
          child: Row(
            children: [
              Icon(
                AppIcons.logOut,
                color: AppSemanticColors.of(context).errorText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                'Log Out',
                style: TextStyle(
                  color: AppSemanticColors.of(context).errorText,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    return SizedBox(
      height: AppDimensions.controlHeightStandard,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: AppIconSize.lg,
            height: AppIconSize.lg,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: semantic.iconBadgeSurface,
              shape: BoxShape.circle,
            ),
            child: initials.isEmpty
                ? Icon(
                    AppIcons.profile,
                    size: AppIconSize.md,
                    color: semantic.actionText,
                  )
                : ExcludeSemantics(
                    child: Text(
                      initials,
                      textScaler: TextScaler.noScaling,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: semantic.actionText,
                        fontWeight: AppFontWeight.semiBold,
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: AppSpacing.xs),
          Icon(
            AppIcons.chevronDown,
            size: AppIconSize.sm,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}

/// Pinned drawer action, sharing the profile page's confirmation and teardown.
class AccountLogoutButton extends StatefulWidget {
  const AccountLogoutButton({super.key, this.onSignOut});
  final Future<void> Function(BuildContext)? onSignOut;
  @override
  State<AccountLogoutButton> createState() => _AccountLogoutButtonState();
}

class _AccountLogoutButtonState extends State<AccountLogoutButton> {
  bool _pending = false;
  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(
      AppIcons.logOut,
      color: AppSemanticColors.of(context).errorText,
    ),
    title: Text(
      'Log Out',
      style: TextStyle(color: AppSemanticColors.of(context).errorText),
    ),
    enabled: !_pending,
    onTap: _pending
        ? null
        : () async {
            setState(() => _pending = true);
            try {
              await _confirmLogout(
                context,
                widget.onSignOut ?? session.signOut,
              );
            } finally {
              if (mounted) setState(() => _pending = false);
            }
          },
  );
}
