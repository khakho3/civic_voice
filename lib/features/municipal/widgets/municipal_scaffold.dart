import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';
import '../../../widgets/account_menu_button.dart';
import '../../../widgets/nav_selected_pill.dart';
import '../../../widgets/count_badge.dart';
import '../../../widgets/wide_top_bar.dart';
import '../../../widgets/role_sidebar.dart';

import '../../../services/app_haptics.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/notification_directory.dart';
import '../../../widgets/glass_bar.dart';
import '../../../widgets/unread_dot_badge.dart';
import '../services/municipal_report_directory.dart';
import '../services/municipal_session.dart';

/// Primary bottom-navigation destinations for the Municipal Officer module —
/// exactly the four shown in the approved Figma frames. Do not add
/// destinations that aren't in the approved navigation architecture
/// (see docs/DEVELOPMENT_RULES.md — Navigation).
enum MunicipalTab {
  dashboard(label: 'Home', icon: AppIcons.home, headerTitle: 'CivicVoice'),
  inbox(label: 'Inbox', icon: AppIcons.inbox, headerTitle: 'Incoming Reports'),
  active(
    label: 'Active',
    icon: AppIcons.analytics,
    headerTitle: 'Active Reports',
  ),
  resolved(
    label: 'Closed',
    icon: AppIcons.statusResolved,
    headerTitle: 'Closed Reports',
  );

  const MunicipalTab({
    required this.label,
    required this.icon,
    required this.headerTitle,
  });

  /// Short label under the bottom-nav icon.
  final String label;
  final IconData icon;

  /// Full screen title shown in the header. Unused for [dashboard], whose
  /// header is the brand mark instead of a text title.
  final String headerTitle;
}

/// Shared shell (header + bottom navigation) for Municipal Officer screens —
/// the "Header ↓ Primary Content ↓ Navigation" pattern from the Design
/// System Requirements (§19.9 Screen Structure), reused across the module.
///
/// Only [MunicipalTab.dashboard] shows the CivicVoice brand mark in its
/// header — every other tab shows its own [MunicipalTab.headerTitle]
/// instead (e.g. "Incoming Reports", "Active Reports"), the same convention
/// most tab-based apps use: the brand mark lives on the home tab, and every
/// other tab is titled for what it actually shows. Besides matching that
/// convention, repeating the logo bar *and* an in-body headline on every
/// list screen was redundant chrome that ate vertical space the actual
/// content (search, filters, cards) needed more.
///
/// Header and bottom nav are [GlassBar]s (real backdrop blur, not just a
/// translucent color) floating in a [Stack] above [body] — [body] is
/// positioned edge-to-edge behind them, so its content actually scrolls
/// underneath and gets frosted, rather than the blur having nothing behind
/// it to blur. [body] is expected to reserve
/// `MediaQuery.paddingOf(context).top + AppDimensions.headerHeight` of top
/// padding and `MediaQuery.paddingOf(context).bottom +
/// AppDimensions.bottomNavHeight` of bottom padding in its own scrollable
/// content so nothing renders permanently hidden underneath the chrome.
class MunicipalScaffold extends StatelessWidget {
  const MunicipalScaffold({
    super.key,
    required this.body,
    required this.selectedTab,
    this.headerSubtitle,
    this.onNotificationsTap,
    this.onProfileTap,
    this.onTabSelected,
  });

  final Widget body;
  final MunicipalTab selectedTab;

  /// Optional second line under the screen title (e.g. a zone/district
  /// scope) — ignored for [MunicipalTab.dashboard], whose header is the
  /// brand mark rather than a text title.
  final String? headerSubtitle;
  final VoidCallback? onNotificationsTap;

  /// Opens Municipal Profile (MUN-009) — the only entry point to it, shown
  /// on every tab rather than just Dashboard, since account access isn't
  /// tied to any one tab's content.
  final VoidCallback? onProfileTap;
  final ValueChanged<MunicipalTab>? onTabSelected;

  /// The top/bottom inset every [body] must reserve in its own scrollable
  /// content so nothing sits permanently hidden behind the glass header/nav
  /// — see the class doc comment. Screens add this to their own padding
  /// rather than [MunicipalScaffold] wrapping [body] in a `Padding` itself,
  /// since an outer wrapper would just shrink the scrollable's box instead
  /// of letting its content actually scroll underneath the chrome.
  static EdgeInsets contentPadding(BuildContext context) {
    final viewPadding = SteadyKeyboard.paddingOf(context);
    final keyboard = SteadyKeyboard.insetOf(context);
    return EdgeInsets.only(
      top: viewPadding.top + AppDimensions.headerHeight,
      bottom:
          viewPadding.bottom +
          (keyboard > 0
              ? keyboard
              : RoleShellLayout.navReserve(context, bottomNavHeight(context))),
    );
  }

  /// Insets for report lists that start below the search and filter rail.
  static EdgeInsets reportListPadding(BuildContext context) =>
      EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.sm,
        AppSpacing.md,
        contentPadding(context).bottom + AppSpacing.xl,
      );

  static double bottomNavHeight(BuildContext context) =>
      AppDimensions.bottomNavHeight *
      (MediaQuery.textScalerOf(context).scale(AppFontSize.caption) /
              AppFontSize.caption)
          .clamp(1.0, double.infinity);

  @override
  Widget build(BuildContext context) {
    // Hide the bottom nav while the keyboard is up: it has nothing to do
    // with text entry, and leaving it pinned above the keyboard both wastes
    // scarce vertical space and risks pushing scrollable content into
    // overflow (e.g. an empty/no-results illustration that assumed the
    // nav's ~80px was available).
    final keyboardVisible = SteadyKeyboard.isOpen(context);
    return Scaffold(
      // Header/nav are Align-positioned in a Stack, not real Scaffold slots
      // — the default (true) resize shrank the whole Stack a frame behind
      // keyboardVisible above during the keyboard's open/close animation,
      // producing a brief mismatched-position flash. False keeps them
      // pinned to the true screen edges always; [contentPadding] reserves
      // the keyboard's own height instead so scrollable content still
      // clears it.
      resizeToAvoidBottomInset: false,
      body: GestureDetector(
        // Tapping anywhere outside a focused text field dismisses the
        // keyboard, on top of the keyboard's own close button — standard
        // mobile convention, and without it the only way to dismiss is that
        // button (or focusing another field).
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: RoleShellLayout(
          body: body,
          header: RoleSidebar.showsFor(context)
              ? WideTopBar(
                  title: selectedTab == MunicipalTab.dashboard
                      ? selectedTab.label
                      : selectedTab.headerTitle,
                  unread: _unread,
                  onNotifications: onNotificationsTap,
                  account: AccountName(
                    MunicipalSession.instance.profile,
                    () => MunicipalSession.instance.profile.value.name,
                  ),
                  onProfile: onProfileTap,
                )
              : _Header(
                  tab: selectedTab,
                  subtitle: headerSubtitle,
                  onNotificationsTap: onNotificationsTap,
                  onProfileTap: onProfileTap,
                ),
          bottomNav: !keyboardVisible
              ? _BottomNav(selected: selectedTab, onSelected: onTabSelected)
              : null,
          sidebarItems: [
            for (final tab in MunicipalTab.values)
              RoleSidebarItem(
                icon: tab.icon,
                label: tab.label,
                selected: tab == selectedTab,
                onTap: onTabSelected == null
                    ? null
                    : () {
                        AppHaptics.activate();
                        onTabSelected!(tab);
                      },
                count: tab == MunicipalTab.inbox ? _unread : null,
              ),
          ],
        ),
      ),
    );
  }

  static final _unread = LiveCount(
    Listenable.merge([
      MunicipalReportDirectory.instance.reports,
      NotificationDirectory.instance.readIds,
    ]),
    () => NotificationDirectory.instance.unreadCount(
      NotificationDirectory.instance.forMunicipal(),
    ),
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.tab,
    this.subtitle,
    this.onNotificationsTap,
    this.onProfileTap,
  });

  final MunicipalTab tab;
  final String? subtitle;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onProfileTap;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    final textTheme = Theme.of(context).textTheme;
    return GlassBar(
      border: Border(bottom: BorderSide(color: semantic.glassBorder)),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppDimensions.headerHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: tab == MunicipalTab.dashboard
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              AppAssets.logoApp,
                              width: AppIconSize.lg,
                              height: AppIconSize.lg,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'CivicVoice',
                                style: textTheme.titleLarge,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tab.headerTitle,
                              style: textTheme.titleMedium,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (subtitle != null)
                              Text(
                                subtitle!,
                                style: textTheme.labelSmall?.copyWith(
                                  letterSpacing: 0.96,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                ),
                AnimatedBuilder(
                  animation: Listenable.merge([
                    MunicipalReportDirectory.instance.reports,
                    NotificationDirectory.instance.readIds,
                  ]),
                  builder: (context, _) => UnreadDotBadge.button(
                    show: NotificationDirectory.instance.hasUnread(
                      NotificationDirectory.instance.forMunicipal(),
                    ),
                    child: _IconButton(
                      icon: AppIcons.notifications,
                      onPressed: onNotificationsTap,
                      semantic: semantic,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                AccountMenuButton(onProfile: onProfileTap),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Opens Municipal Profile — a small circular avatar rather than a plain
/// icon, so it visually reads as "your account" distinct from the bell.
class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.semantic,
    this.onPressed,
  });

  final IconData icon;
  final AppSemanticColors semantic;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: AppDimensions.controlHeightStandard,
      height: AppDimensions.controlHeightStandard,
      child: Material(
        color: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.allLg),
        child: InkWell(
          borderRadius: AppRadius.allLg,
          onTap: onPressed,
          child: Icon(
            icon,
            size: AppIconSize.md,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.selected, this.onSelected});

  final MunicipalTab selected;
  final ValueChanged<MunicipalTab>? onSelected;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    return StillBottomNav(
      child: GlassBar(
        border: Border(top: BorderSide(color: semantic.glassBorder)),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: MunicipalScaffold.bottomNavHeight(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                children: [
                  for (final tab in MunicipalTab.values) ...[
                    Expanded(
                      child: _NavItem(
                        tab: tab,
                        isSelected: tab == selected,
                        onTap: onSelected == null
                            ? null
                            : () {
                                AppHaptics.activate();
                                onSelected!(tab);
                              },
                      ),
                    ),
                    if (tab != MunicipalTab.values.last)
                      const SizedBox(width: AppSpacing.sm),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Active state is a color/weight change plus the shared [NavPillIcon]
/// grow-out pill, matching Citizen's `CivicBottomNav` and the web nav bars (web #20).
class _NavItem extends StatelessWidget {
  const _NavItem({required this.tab, required this.isSelected, this.onTap});

  final MunicipalTab tab;
  final bool isSelected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = isSelected
        ? AppSemanticColors.of(context).actionText
        : (isDark ? AppColorsDark.secondaryText : AppColorsLight.secondaryText);

    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            NavPillIcon(
              id: tab,
              selected: isSelected,
              child: tab == MunicipalTab.inbox
                  ? AnimatedBuilder(
                      animation: Listenable.merge([
                        MunicipalReportDirectory.instance.reports,
                        NotificationDirectory.instance.readIds,
                      ]),
                      builder: (context, _) => UnreadDotBadge(
                        show: NotificationDirectory.instance.hasUnread(
                          NotificationDirectory.instance.forMunicipal(),
                        ),
                        child: Icon(
                          tab.icon,
                          size: AppIconSize.standard,
                          color: foreground,
                        ),
                      ),
                    )
                  : Icon(
                      tab.icon,
                      size: AppIconSize.standard,
                      color: foreground,
                    ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              tab.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: isSelected
                    ? AppFontWeight.semiBold
                    : AppFontWeight.medium,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
