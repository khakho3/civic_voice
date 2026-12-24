import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';

import '../../../core/theme/app_theme.dart';
import '../../../services/app_haptics.dart';
import '../../../services/notification_directory.dart';
import '../../../widgets/glass_bar.dart';
import '../../../widgets/nav_selected_pill.dart';
import '../../../widgets/count_badge.dart';
import '../../../widgets/wide_top_bar.dart';
import '../../../widgets/role_sidebar.dart';
import '../../../widgets/unread_dot_badge.dart';
import '../services/profile_crud_service.dart';
import '../services/report_crud_service.dart';

/// Header chrome for citizen screens — a [GlassBar] floating in a [Stack]
/// above scrollable content, matching Admin/Municipal/Ministry's own
/// header exactly (never [Scaffold.appBar]/`flexibleSpace`, since
/// [GlassBar] is built to sit over content that scrolls underneath its
/// blur, not inside an AppBar's own opaque layout slot).
///
/// Only [isHomeTab] shows the logo — inline next to the "CivicVoice"
/// wordmark, left-aligned, the same lockup Municipal's dashboard tab uses.
/// Citizen has no drawer, so there's no leading hamburger to visually
/// balance a centered logo against the way Admin's does — every other
/// screen (tab root or back-button drill-down alike) shows a plain
/// [TextTheme.titleMedium] title. The wordmark itself is neutral text: the
/// 32px approved logo supplies the brand color (gold text would be 1.47:1
/// on the light header).
class CivicTopBar extends StatelessWidget {
  const CivicTopBar({
    super.key,
    this.title = 'CivicVoice',
    this.showNotifications = true,
    this.onBack,
    this.onNotificationsTap,
    this.onShare,
    this.isHomeTab = false,
  });

  final String title;
  final bool showNotifications;
  final VoidCallback? onBack;
  final VoidCallback? onNotificationsTap;

  /// Puts Share at the top right, on a report that may be shared.
  final VoidCallback? onShare;
  final bool isHomeTab;

  @override
  Widget build(BuildContext context) {
    final nav = _CivicNavScope.of(context);
    if (nav != null) {
      final profile = ProfileCrudService.instance.profile;
      return WideTopBar(
        title: isHomeTab ? 'Home' : title,
        onBack: onBack,
        onShare: onShare,
        unread: _citizenUnread,
        onNotifications: () => nav(3),
        account: AccountName(
          profile,
          () => profile.value.isGuest ? '' : profile.value.fullName,
        ),
        onProfile: () => nav(4),
      );
    }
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
                if (onBack != null) ...[
                  _ChromeIconButton(
                    icon: AppIcons.back,
                    tooltip: 'Back',
                    onPressed: onBack,
                  ),
                  const SizedBox(width: AppSpacing.xs),
                ],
                Expanded(
                  child: isHomeTab
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              AppAssets.logoApp,
                              width: AppIconSize.lg,
                              height: AppIconSize.lg,
                              excludeFromSemantics: true,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Text('CivicVoice', style: textTheme.titleLarge),
                          ],
                        )
                      : Text(
                          title,
                          style: textTheme.titleMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                ),
                if (onShare != null)
                  _ChromeIconButton(
                    key: const ValueKey('citizen-share-top'),
                    icon: AppIcons.share,
                    tooltip: 'Share report',
                    onPressed: onShare,
                  ),
                if (showNotifications)
                  AnimatedBuilder(
                    animation: Listenable.merge([
                      ReportCrudService.instance.reports,
                      NotificationDirectory.instance.readIds,
                    ]),
                    builder: (context, _) => UnreadDotBadge.button(
                      show: NotificationDirectory.instance.hasUnread(
                        NotificationDirectory.instance.forCitizen(),
                      ),
                      child: _ChromeIconButton(
                        icon: AppIcons.notifications,
                        tooltip: 'Notifications',
                        onPressed: onNotificationsTap,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The top/bottom inset every citizen screen's scrollable content must
/// reserve in its own padding so nothing renders permanently hidden behind
/// the glass header/nav — mirrors `MunicipalScaffold.contentPadding`
/// exactly. Screens add this to their own [ListView]/[SingleChildScrollView]
/// padding rather than wrapping `body` in an outer [Padding], since an
/// outer wrapper would shrink the scrollable's box instead of letting its
/// content actually scroll underneath the chrome.
EdgeInsets civicContentPadding(BuildContext context) {
  final viewPadding = SteadyKeyboard.paddingOf(context);
  final keyboard = SteadyKeyboard.insetOf(context);
  return EdgeInsets.only(
    top: viewPadding.top + AppDimensions.headerHeight,
    bottom:
        viewPadding.bottom +
        (keyboard > 0
            ? keyboard
            : RoleShellLayout.navReserve(
                context,
                AppDimensions.bottomNavHeight,
              )),
  );
}

final _citizenUnread = LiveCount(
  Listenable.merge([
    ReportCrudService.instance.reports,
    NotificationDirectory.instance.readIds,
  ]),
  () => NotificationDirectory.instance.unreadCount(
    NotificationDirectory.instance.forCitizen(),
  ),
);

/// Lets [CivicTopBar] reach the sidebar's destinations. Only there on wide
/// screens inside a [CivicNavFrame].
class _CivicNavScope extends InheritedWidget {
  const _CivicNavScope({required this.go, required super.child});

  final ValueChanged<int> go;

  static ValueChanged<int>? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_CivicNavScope>()?.go;

  @override
  bool updateShouldNotify(_CivicNavScope oldWidget) => go != oldWidget.go;
}

/// A Citizen page's scrolling content: fills the page's [Stack] on phones,
/// and lines up with the top bar's title beside the sidebar.
class CivicPageBody extends StatelessWidget {
  const CivicPageBody({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Positioned.fill(child: WideContent(child: child));
}

/// Puts a Citizen screen beside the shared [RoleSidebar] on tablets and up,
/// using the same destinations as [nav]; phones get [child] as is, with
/// [nav] still floating at the bottom of it. [CivicBottomNav] hides itself
/// on those widths, so each screen keeps a single nav definition.
class CivicNavFrame extends StatelessWidget {
  const CivicNavFrame({required this.nav, required this.child, super.key});

  final CivicBottomNav nav;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!RoleSidebar.showsFor(context)) return child;
    final go = nav.onDestinationSelected;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoleSidebar(
          action: RoleSidebarAction(
            icon: AppIcons.add,
            label: 'Create report',
            onTap: () => go(2),
          ),
          items: [
            RoleSidebarItem(
              icon: AppIcons.home,
              label: 'Home',
              selected: nav.selectedIndex == 0,
              onTap: () => go(0),
            ),
            RoleSidebarItem(
              icon: AppIcons.report,
              label: 'My Reports',
              selected: nav.selectedIndex == 1,
              onTap: () => go(1),
            ),
            RoleSidebarItem(
              icon: AppIcons.notifications,
              label: 'Notifications',
              selected: nav.selectedIndex == 3,
              onTap: () => go(3),
              count: _citizenUnread,
            ),
            RoleSidebarItem(
              icon: AppIcons.profile,
              label: 'Profile',
              selected: nav.selectedIndex == 4,
              onTap: () => go(4),
            ),
          ],
        ),
        Expanded(
          child: _CivicNavScope(go: go, child: child),
        ),
      ],
    );
  }
}

class CivicBottomNav extends StatelessWidget {
  const CivicBottomNav({
    required this.selectedIndex,
    required this.onDestinationSelected,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    // Tablets and up use the sidebar from [CivicNavFrame] instead.
    if (RoleSidebar.showsFor(context)) return const SizedBox.shrink();
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return StillBottomNav(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 360;
          final barHeight = (compact ? 74.0 : 80.0) + bottomInset;

          return GlassBar(
            borderRadius: AppComponentRadius.bottomSheet,
            border: Border.all(
              color: Theme.of(
                context,
              ).colorScheme.outlineVariant.withValues(alpha: 0.36),
            ),
            child: Container(
              width: double.infinity,
              height: barHeight,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm,
                AppSpacing.sm + bottomInset,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _BottomNavItem(
                      icon: AppIcons.home,
                      label: 'Home',
                      selected: selectedIndex == 0,
                      compact: compact,
                      onTap: () => onDestinationSelected(0),
                    ),
                  ),
                  Expanded(
                    child: _BottomNavItem(
                      icon: AppIcons.report,
                      label: 'Reports',
                      selected: selectedIndex == 1,
                      compact: compact,
                      onTap: () => onDestinationSelected(1),
                    ),
                  ),
                  Expanded(
                    child: _CreateNavItem(
                      compact: compact,
                      onTap: () => onDestinationSelected(2),
                    ),
                  ),
                  Expanded(
                    child: AnimatedBuilder(
                      animation: Listenable.merge([
                        ReportCrudService.instance.reports,
                        NotificationDirectory.instance.readIds,
                      ]),
                      builder: (context, _) => _BottomNavItem(
                        icon: AppIcons.notifications,
                        label: 'Alerts',
                        selected: selectedIndex == 3,
                        compact: compact,
                        showDot: NotificationDirectory.instance.hasUnread(
                          NotificationDirectory.instance.forCitizen(),
                        ),
                        onTap: () => onDestinationSelected(3),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _BottomNavItem(
                      icon: AppIcons.profile,
                      label: 'Profile',
                      selected: selectedIndex == 4,
                      compact: compact,
                      onTap: () => onDestinationSelected(4),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The citizen's primary action: a gold pill in the row with its label, the
/// same shape and place as web's Create. Always gold, so it never takes the
/// growing selected pill the other tabs share.
class _CreateNavItem extends StatelessWidget {
  const _CreateNavItem({required this.compact, required this.onTap});

  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final iconSize = compact ? AppIconSize.md : AppIconSize.standard;

    return Semantics(
      button: true,
      label: 'Create report',
      child: Tooltip(
        message: 'Create report',
        excludeFromSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () {
            AppHaptics.activate();
            onTap();
          },
          // Same height, text cap and icon box as [_BottomNavItem], so the
          // icons and labels line up across the row.
          child: SizedBox(
            height: compact ? 52 : 56,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox.square(
                    dimension: iconSize,
                    child: OverflowBox(
                      minWidth: NavPillIcon.pillWidth,
                      maxWidth: NavPillIcon.pillWidth,
                      minHeight: NavPillIcon.pillHeight,
                      maxHeight: NavPillIcon.pillHeight,
                      // Dark ink on gold is 11.47:1; white would be 1.47:1.
                      child: Material(
                        color: semantic.actionFill,
                        shape: const StadiumBorder(),
                        child: Icon(
                          AppIcons.add,
                          color: semantic.onAction,
                          size: iconSize,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: compact ? 2 : AppSpacing.xs),
                  ExcludeSemantics(
                    child: Text(
                      'Create',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onSurface,
                        fontSize: compact ? 10 : null,
                        fontWeight: AppFontWeight.semiBold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.compact,
    required this.onTap,
    this.showDot = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  /// A plain "new stuff" dot, never a count — see [UnreadDotBadge].
  final bool showDot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Active destination uses the accessible action ink (6.91:1 light),
    // not the gold fill.
    final color = selected
        ? AppSemanticColors.of(context).actionText
        : theme.colorScheme.secondary;

    return Tooltip(
      message: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () {
          AppHaptics.activate();
          onTap();
        },
        // Tab labels stop growing at 1.3x text: past that, icon and label
        // no longer fit the fixed-height bar (at 1.5x the label overflowed).
        // The tooltip still gives the full label at any size.
        child: SizedBox(
          height: compact ? 52 : 56,
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.3,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                NavPillIcon(
                  id: label,
                  selected: selected,
                  child: UnreadDotBadge(
                    show: showDot,
                    child: Icon(
                      icon,
                      color: color,
                      size: compact ? AppIconSize.md : AppIconSize.standard,
                    ),
                  ),
                ),
                SizedBox(height: compact ? 2 : AppSpacing.xs),
                Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: color,
                    fontSize: compact ? 10 : null,
                    fontWeight: selected
                        ? AppFontWeight.semiBold
                        : AppFontWeight.medium,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChromeIconButton extends StatelessWidget {
  const _ChromeIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onPressed,
  });

  final IconData icon;
  final String tooltip;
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
          child: Tooltip(
            message: tooltip,
            child: Icon(
              icon,
              size: AppIconSize.md,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}
