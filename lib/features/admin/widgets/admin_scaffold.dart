import '../../../services/notification_inbox_directory.dart';
import '../../../widgets/count_badge.dart';
import '../../../widgets/unread_dot_badge.dart';
import '../../../widgets/wide_top_bar.dart';
import '../../../widgets/nav_selected_pill.dart';
import '../../../widgets/role_sidebar.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';
import '../../../widgets/account_menu_button.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../services/app_haptics.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/glass_bar.dart';
import '../services/admin_overview_directory.dart';
import '../services/admin_session.dart';
import '../services/help_desk_count.dart';
import '../services/admin_resource.dart' show verifiedSuperAdmin;

/// Primary bottom-navigation destinations for the System Administrator
/// module — revised from the originally-approved Figma nav ("Dashboard /
/// Users / Roles / Settings") per Francis's own usage-frequency call: Role
/// Management is reviewed rarely (it's a fixed, read-only tier catalog —
/// see [AdminRoleManagementScreen]'s own doc comment) and moved to the
/// drawer, while ADM-006 System Activity — an audit log an admin plausibly
/// checks every session — takes the freed tab slot instead. ADM-001 Admin
/// Dashboard, ADM-002 User Management, ADM-006 System Activity, ADM-007
/// System Settings are the four tabs now; ADM-004 Role Management and
/// ADM-008 Admin Profile both live in the drawer.
///
/// ADM-003 User Details and ADM-005 Category Management remain drill-downs
/// (not tabs), same as before.
enum AdminTab {
  dashboard(label: 'Home', icon: AppIcons.home, headerTitle: 'CivicVoice'),
  users(label: 'Users', icon: AppIcons.team, headerTitle: 'Users'),
  activity(
    label: 'Activity',
    icon: AppIcons.activityPulse,
    headerTitle: 'System Activity',
  ),
  maintenance(
    label: 'Teams',
    icon: AppIcons.maintenanceTeam,
    headerTitle: 'Maintenance Teams',
  ),
  settings(
    label: 'Settings',
    icon: AppIcons.settings,
    headerTitle: 'System Settings',
  );

  const AdminTab({
    required this.label,
    required this.icon,
    required this.headerTitle,
  });

  /// Short label under the bottom-nav icon.
  final String label;
  final IconData icon;

  /// Full screen title shown in the header. Unused for [dashboard], whose
  /// header is a centered logo mark instead of a text title.
  final String headerTitle;
}

/// Drawer-only destinations. [AdminDrawerDestination.maintenanceTeams]
/// deliberately covers the list, form, and detail route family.
enum AdminDrawerDestination {
  alerts,
  reportRouting,
  helpDesk,
  roleManagement,
  maintenanceTeams,
  adminProfile,
}

/// Shared shell (header + drawer + bottom navigation) for System
/// Administrator screens — the same "Header ↓ Primary Content ↓
/// Navigation" shell as [MinistryScaffold]/`MunicipalScaffold`, generic
/// over [AdminTab] instead, plus a real navigation [Drawer] neither of
/// those modules needed.
///
/// [AdminTab.dashboard] shows a centered CivicVoice logo mark in its
/// header instead of a text title — every other tab shows its own
/// [AdminTab.headerTitle], the same convention every other module uses.
/// The full wordmark lockup (logo + "CivicVoice" text) lives only in the
/// drawer's own header, so it's never shown twice at once when the drawer
/// opens over the dashboard.
///
/// The leading hamburger glyph is a real drawer trigger, not decoration —
/// confirmed against every one of the six approved ADM-00x exports beyond
/// the dashboard, all of which draw the same glyph in the same position
/// regardless of which screen it is (a plain per-screen logo wouldn't make
/// sense on, say, User Details). The drawer itself only lists destinations
/// with no tab slot — ADM-004 Role Management and ADM-008 Admin Profile,
/// and later ADM-005 Category Management once it exists — since the four
/// [AdminTab]s are already one tap away on the always-visible bottom nav;
/// repeating them in the drawer would just be a second, slower path to the
/// same place.
///
/// Header and bottom nav are [GlassBar]s floating in a [Stack] above [body]
/// — [body] is positioned edge-to-edge behind them, so its content actually
/// scrolls underneath and gets frosted. [body] is expected to reserve
/// `MediaQuery.paddingOf(context).top + AppDimensions.headerHeight` of top
/// padding and `MediaQuery.paddingOf(context).bottom +
/// AppDimensions.bottomNavHeight` of bottom padding in its own scrollable
/// content so nothing renders permanently hidden underneath the chrome.
class AdminScaffold extends StatelessWidget {
  const AdminScaffold({
    super.key,
    required this.body,
    required this.selectedTab,
    this.onNotificationsTap,
    this.onTabSelected,
    this.onOpenRoleManagement,
    this.onOpenAlerts,
    this.onOpenRouting,
    this.onOpenHelpDesk,
    this.onOpenMaintenanceTeams,
    this.onOpenProfile,
    this.onBack,
    this.headerTitle,
    this.headerParent,
    this.headerAction,
    this.hideBottomNav = false,
    this.activeDrawerDestination,
  });

  final Widget body;

  /// Which tab the bottom nav highlights — null shows none selected. Only
  /// a screen that's a tab's own root, or an exclusive drill-down from
  /// exactly one tab's own list (ADM-003 User Details, only ever reached
  /// by tapping a row in ADM-002 User Management), passes a real value.
  /// A screen reachable from the drawer only, with no tab slot of its own
  /// — ADM-004 Role Management and ADM-008 Admin Profile — passes null:
  /// highlighting a tab it doesn't actually belong to would just tell the
  /// user they're somewhere they're not. ADM-006 System Activity now has
  /// its own tab ([AdminTab.activity]) despite Dashboard's "Activity
  /// Monitoring" card being a second, shortcut path to the same place —
  /// same precedent as [AdminTab.users], also reachable from both its tab
  /// and Dashboard's own Management row.
  final AdminTab? selectedTab;

  /// Left unwired by every caller — there's no Notifications screen
  /// anywhere in the eight-screen ADM-00x spec, matching the Ministry
  /// Supervisor and Municipal Officer modules' own precedent of leaving
  /// this stub for now rather than inventing a destination.
  final VoidCallback? onNotificationsTap;
  final ValueChanged<AdminTab>? onTabSelected;

  /// Hides the floating bottom nav outright, either for a drill-down that
  /// should return through its header or for a screen mid-edit where the nav
  /// would conflict with the sticky Save bar.
  final bool hideBottomNav;

  /// The current destination when an Admin route belongs to the native drawer
  /// rather than a bottom-navigation tab. At most one drawer item can be
  /// selected at a time.
  final AdminDrawerDestination? activeDrawerDestination;

  /// Opens ADM-004 Role Management — the drawer is its only entry point
  /// now that it's no longer a bottom-nav tab (see [AdminTab]'s own doc
  /// comment for why).
  final VoidCallback? onOpenRoleManagement;
  final VoidCallback? onOpenAlerts;
  final VoidCallback? onOpenRouting;

  /// Super Admin only, like Report Routing.
  final VoidCallback? onOpenHelpDesk;
  final VoidCallback? onOpenMaintenanceTeams;

  /// Opens ADM-008 Admin Profile from Super Admin's drawer or regular Admin's
  /// header shortcut.
  final VoidCallback? onOpenProfile;

  /// Replaces the regular Admin's profile shortcut with a leading back
  /// button on drill-down screens such as the assembly Admin profile.
  final VoidCallback? onBack;

  /// Overrides [AdminTab.headerTitle] for drill-down screens that inherit
  /// a tab's bottom-nav selection but need their own distinct header title
  /// — e.g. ADM-003 User Details keeps [AdminTab.users] selected (it's a
  /// drill-down from that list) but shows "User Details", not "User
  /// Management", in the header. Null for every screen that's a tab's own
  /// root, which is every screen so far except User Details.
  final String? headerTitle;

  /// The page this one belongs to, shown small above the title beside the
  /// sidebar. Left null, a detail page names its tab.
  final String? headerParent;

  /// A detail page's own menu. It takes the bell's place on phones; beside
  /// the sidebar the page shows it next to the record's name.
  final Widget? headerAction;

  static final _unread = LiveCount(
    NotificationInboxDirectory.instance,
    () => NotificationInboxDirectory.instance.unreadCount,
  );

  static final _openAlertCount = LiveCount(
    AdminOverviewDirectory.instance,
    () => AdminOverviewDirectory.instance.data?.openAlerts ?? 0,
  );

  static final _waitingHelpCount = LiveCount(
    HelpDeskCount.instance,
    () => HelpDeskCount.instance.waiting,
  );

  /// The bar beside the sidebar. The sidebar already leads back from the
  /// drawer's own pages, so only a page under one of them shows Back.
  Widget _wideHeader(BuildContext context) {
    final tab = selectedTab;
    final underTab =
        activeDrawerDestination == null &&
        headerTitle != null &&
        headerTitle != tab?.headerTitle;
    final navigator = Navigator.of(context);
    final back = activeDrawerDestination == AdminDrawerDestination.adminProfile
        ? null
        : onBack ??
              (underTab && navigator.canPop() ? navigator.maybePop : null);
    return WideTopBar(
      title:
          headerTitle ??
          (tab == AdminTab.dashboard ? tab!.label : tab?.headerTitle ?? ''),
      parent: back == null ? null : headerParent ?? tab?.headerTitle,
      onBack: back,
      unread: _unread,
      onNotifications: onNotificationsTap,
      account: AccountName(
        AdminSession.instance.accountName,
        () => AdminSession.instance.accountName.value,
      ),
      onProfile: onOpenProfile,
    );
  }

  /// The top/bottom inset every [body] must reserve in its own scrollable
  /// content so nothing sits permanently hidden behind the glass header/nav
  /// — see the class doc comment. Reserves room for the keyboard instead of
  /// the (now-hidden) bottom nav while it's up, since [build] disables
  /// [Scaffold.resizeToAvoidBottomInset] — see that field's doc comment.
  static EdgeInsets contentPadding(BuildContext context) {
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

  /// Super Admin pages reached from the drawer that aren't bottom-bar tabs
  /// (Role Management, Maintenance Teams, Admin Profile). They show a back
  /// button instead of the menu and no bottom bar (Franz, Dec 22), like the
  /// Profile page for roles without a Profile tab.
  static bool isDrawerPage({
    required bool superAdmin,
    required AdminDrawerDestination? destination,
    required AdminTab? tab,
  }) =>
      superAdmin &&
      destination != null &&
      (tab == null || tab == AdminTab.maintenance);

  @override
  Widget build(BuildContext context) {
    final keyboardVisible = SteadyKeyboard.isOpen(context);
    final isSuperAdmin = AdminSession.instance.isSuperAdmin;
    final drawerPage = isDrawerPage(
      superAdmin: isSuperAdmin,
      destination: activeDrawerDestination,
      tab: selectedTab,
    );
    // Back to where they came from; home if the page was opened directly.
    final back =
        onBack ??
        (drawerPage
            ? () {
                final navigator = Navigator.of(context);
                if (navigator.canPop()) {
                  navigator.pop();
                } else {
                  onTabSelected?.call(AdminTab.dashboard);
                }
              }
            : null);
    final openAlerts =
        onOpenAlerts ??
        (Firebase.apps.isEmpty
            ? null
            : () => Navigator.of(context).pushNamed('/admin/alerts'));
    final openRouting =
        onOpenRouting ??
        (verifiedSuperAdmin
            ? () => Navigator.of(context).pushNamed('/admin/report-routing')
            : null);
    final openHelpDesk =
        onOpenHelpDesk ??
        (verifiedSuperAdmin
            ? () => Navigator.of(context).pushNamed('/admin/help-desk')
            : null);
    // Only the sidebar shows the number.
    if (RoleSidebar.showsFor(context)) HelpDeskCount.instance.ensure();
    return Scaffold(
      // The header/nav are Align-positioned in a Stack below, not real
      // Scaffold slots, so the default (true) resize made the *whole* Stack
      // — including the Align(bottom)-positioned nav — shrink and re-anchor
      // as the keyboard opened, one frame behind the keyboardVisible check
      // above during the transition. That mismatch was the "shadow"/flash
      // Francis saw. False keeps header/nav pinned to the true screen edges
      // always; [contentPadding] reserves the keyboard's own height instead
      // so scrollable content still clears it.
      resizeToAvoidBottomInset: false,
      drawer: isSuperAdmin
          ? _AdminDrawer(
              activeDestination: activeDrawerDestination,
              onOpenRoleManagement: onOpenRoleManagement,
              onOpenAlerts: openAlerts,
              onOpenMaintenanceTeams: onOpenMaintenanceTeams,
              onOpenRouting: openRouting,
              onOpenHelpDesk: openHelpDesk,
              onOpenProfile: onOpenProfile,
            )
          : null,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: RoleShellLayout(
          body: body,
          header: RoleSidebar.showsFor(context)
              ? _wideHeader(context)
              : _Header(
                  tab: selectedTab,
                  onNotificationsTap: onNotificationsTap,
                  onOpenProfile: onOpenProfile,
                  onBack: back,
                  // A page under a tab goes back instead, as on web.
                  showMenu: !drawerPage && back == null,
                  action: headerAction,
                  titleOverride: headerTitle,
                  showAccountMenu:
                      activeDrawerDestination !=
                      AdminDrawerDestination.adminProfile,
                ),
          bottomNav: !keyboardVisible && !hideBottomNav && !drawerPage
              ? _BottomNav(selected: selectedTab, onSelected: onTabSelected)
              : null,
          sidebarItems: _sidebarItems(
            isSuperAdmin: isSuperAdmin,
            openAlerts: openAlerts,
            openRouting: openRouting,
            openHelpDesk: openHelpDesk,
          ),
        ),
      ),
    );
  }

  /// The tablet sidebar: the bottom-nav tabs plus, for Super Admin, the
  /// drawer's destinations, grouped as on web (#20). Each entry keeps the
  /// same access check as the bar or drawer it comes from.
  List<RoleSidebarItem> _sidebarItems({
    required bool isSuperAdmin,
    required VoidCallback? openAlerts,
    required VoidCallback? openRouting,
    required VoidCallback? openHelpDesk,
  }) {
    RoleSidebarItem tab(AdminTab t, String group, {String? label}) =>
        RoleSidebarItem(
          icon: t.icon,
          label: label ?? t.label,
          group: group,
          selected: activeDrawerDestination == null && t == selectedTab,
          onTap: onTabSelected == null
              ? null
              : () {
                  AppHaptics.activate();
                  onTabSelected!(t);
                },
        );
    RoleSidebarItem drawer(
      IconData icon,
      String label,
      String group,
      VoidCallback? onTap, {
      required AdminDrawerDestination destination,
      LiveCount? count,
    }) => RoleSidebarItem(
      icon: icon,
      label: label,
      group: group,
      selected: destination == activeDrawerDestination,
      count: count,
      onTap: onTap == null
          ? null
          : () {
              AppHaptics.activate();
              onTap();
            },
    );
    return [
      tab(AdminTab.dashboard, 'Overview'),
      tab(AdminTab.activity, 'Overview'),
      if (openAlerts != null)
        drawer(
          AppIcons.warning,
          'Alerts',
          'Overview',
          openAlerts,
          destination: AdminDrawerDestination.alerts,
          count: _openAlertCount,
        ),
      if (isSuperAdmin && openRouting != null)
        drawer(
          AppIcons.location,
          'Report Routing',
          'Overview',
          openRouting,
          destination: AdminDrawerDestination.reportRouting,
        ),
      if (isSuperAdmin && openHelpDesk != null)
        drawer(
          AppIcons.help,
          'Help Desk',
          'Overview',
          openHelpDesk,
          destination: AdminDrawerDestination.helpDesk,
          count: _waitingHelpCount,
        ),
      tab(AdminTab.users, 'People'),
      if (isSuperAdmin)
        drawer(
          AppIcons.roleManagement,
          'Role Management',
          'People',
          onOpenRoleManagement,
          destination: AdminDrawerDestination.roleManagement,
        ),
      if (!isSuperAdmin)
        tab(AdminTab.maintenance, 'People', label: 'Maintenance Teams')
      else if (AdminSession.instance.canManageTeams)
        drawer(
          AppIcons.maintenanceTeam,
          'Maintenance Teams',
          'People',
          onOpenMaintenanceTeams,
          destination: AdminDrawerDestination.maintenanceTeams,
        ),
      if (isSuperAdmin) tab(AdminTab.settings, 'Account'),
      if (isSuperAdmin)
        drawer(
          AppIcons.systemAdministrator,
          'Admin Profile',
          'Account',
          onOpenProfile,
          destination: AdminDrawerDestination.adminProfile,
        ),
    ];
  }
}

/// An Admin page outside the bottom-bar tabs that keeps its own app bar on
/// phones: Alerts, Report Routing and their detail pages. Beside the sidebar
/// it sits in the same shell as the rest of Admin.
class AdminPage extends StatefulWidget {
  const AdminPage({
    super.key,
    required this.appBar,
    required this.title,
    required this.body,
    this.tab,
    this.destination,
    this.parent,
    this.onBack,
  });

  /// Phones only.
  final PreferredSizeWidget appBar;

  /// Wide screens only.
  final String title;
  final String? parent;
  final VoidCallback? onBack;
  final AdminTab? tab;
  final AdminDrawerDestination? destination;
  final Widget body;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  /// Keeps what was typed when the window crosses the phone width.
  final _bodyKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    final overview = AdminOverviewDirectory.instance;
    if (Firebase.apps.isNotEmpty &&
        overview.data == null &&
        !overview.loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) => overview.load());
    }
  }

  void _open(String route) {
    final navigator = Navigator.of(context);
    if (ModalRoute.of(context)?.settings.name == route) return;
    navigator.pushReplacementNamed(route);
  }

  void _push(String route) {
    if (ModalRoute.of(context)?.settings.name == route) return;
    Navigator.of(context).pushNamed(route);
  }

  @override
  Widget build(BuildContext context) {
    final body = KeyedSubtree(key: _bodyKey, child: widget.body);
    if (!RoleSidebar.showsFor(context)) {
      return Scaffold(appBar: widget.appBar, body: body);
    }
    return AdminScaffold(
      selectedTab: widget.tab,
      activeDrawerDestination: widget.destination,
      headerTitle: widget.title,
      headerParent: widget.parent,
      onBack: widget.onBack,
      hideBottomNav: true,
      onNotificationsTap: () => _push('/admin/notifications'),
      onTabSelected: (tab) => _open(switch (tab) {
        AdminTab.dashboard => '/admin/dashboard',
        AdminTab.users => '/admin/user-management',
        AdminTab.activity => '/admin/system-activity',
        AdminTab.maintenance => '/admin/maintenance-teams',
        AdminTab.settings => '/admin/system-settings',
      }),
      onOpenAlerts: () => _push('/admin/alerts'),
      onOpenRouting: () => _push('/admin/report-routing'),
      onOpenHelpDesk: () => _push('/admin/help-desk'),
      onOpenRoleManagement: () => _push('/admin/role-management'),
      onOpenMaintenanceTeams: () => _push('/admin/maintenance-teams'),
      onOpenProfile: () => _push('/admin/profile'),
      body: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.paddingOf(context).top + AppDimensions.headerHeight,
        ),
        child: KeyboardPadding(child: body),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.tab,
    this.onNotificationsTap,
    this.onOpenProfile,
    this.onBack,
    this.titleOverride,
    required this.showAccountMenu,
    this.showMenu = true,
    this.action,
  });

  final bool showMenu;
  final Widget? action;
  final AdminTab? tab;
  final VoidCallback? onNotificationsTap;
  final VoidCallback? onOpenProfile;
  final VoidCallback? onBack;
  final String? titleOverride;
  final bool showAccountMenu;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    final textTheme = Theme.of(context).textTheme;
    final isSuperAdmin = AdminSession.instance.isSuperAdmin;
    final showNormalAdminBrand =
        tab == AdminTab.dashboard && titleOverride == null;
    return GlassBar(
      border: Border(bottom: BorderSide(color: semantic.glassBorder)),
      child: SafeArea(
        bottom: false,
        child: SizedBox(
          height: AppDimensions.headerHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: isSuperAdmin
                ? Row(
                    children: [
                      if (showMenu) ...[
                        _IconButton(
                          icon: AppIcons.menu,
                          onPressed: () => Scaffold.of(context).openDrawer(),
                          semanticLabel: 'Open navigation menu',
                          semantic: semantic,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      if (onBack != null) ...[
                        _IconButton(
                          icon: AppIcons.back,
                          onPressed: onBack,
                          semanticLabel: 'Go back',
                          semantic: semantic,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Expanded(
                        child:
                            tab == AdminTab.dashboard && titleOverride == null
                            ? Center(
                                child: Image.asset(
                                  AppAssets.logoApp,
                                  width: AppIconSize.lg,
                                  height: AppIconSize.lg,
                                ),
                              )
                            : Text(
                                titleOverride ?? tab?.headerTitle ?? '',
                                style: textTheme.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                      if (action != null)
                        action!
                      else
                        AnimatedBuilder(
                          animation: NotificationInboxDirectory.instance,
                          builder: (context, child) => UnreadDotBadge.button(
                            show:
                                NotificationInboxDirectory
                                    .instance
                                    .unreadCount >
                                0,
                            child: child!,
                          ),
                          child: _IconButton(
                            icon: AppIcons.notifications,
                            onPressed: onNotificationsTap,
                            semanticLabel: 'Notifications',
                            semantic: semantic,
                          ),
                        ),
                    ],
                  )
                : Row(
                    children: [
                      if (onBack != null) ...[
                        _IconButton(
                          icon: AppIcons.back,
                          onPressed: onBack,
                          semanticLabel: 'Go back',
                          semantic: semantic,
                        ),
                        const SizedBox(width: AppSpacing.xs),
                      ],
                      Expanded(
                        child: showNormalAdminBrand
                            ? Row(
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
                            : Text(
                                titleOverride ?? tab?.headerTitle ?? '',
                                style: textTheme.titleMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                      ),
                      if (action != null)
                        action!
                      else if (showAccountMenu && onBack == null)
                        _ProfileButton(onTap: onOpenProfile),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Opens Admin Profile — a small circular avatar rather than a plain icon,
/// so it visually reads as "your account", matching Ministry/Municipal/
/// Maintenance's own header avatar.
class _ProfileButton extends StatelessWidget {
  const _ProfileButton({this.onTap});
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => AccountMenuButton(onProfile: onTap);
}

class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.semantic,
    required this.semanticLabel,
    this.onPressed,
  });

  final IconData icon;
  final AppSemanticColors semantic;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      onTap: onPressed,
      child: Tooltip(
        message: semanticLabel,
        excludeFromSemantics: true,
        child: ExcludeSemantics(
          child: SizedBox(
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
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Drawer
// ---------------------------------------------------------------------------

class _AdminDrawer extends StatelessWidget {
  const _AdminDrawer({
    this.activeDestination,
    this.onOpenRoleManagement,
    this.onOpenAlerts,
    this.onOpenRouting,
    this.onOpenHelpDesk,
    this.onOpenMaintenanceTeams,
    this.onOpenProfile,
  });

  final AdminDrawerDestination? activeDestination;
  final VoidCallback? onOpenRoleManagement;
  final VoidCallback? onOpenAlerts;
  final VoidCallback? onOpenRouting;
  final VoidCallback? onOpenHelpDesk;
  final VoidCallback? onOpenMaintenanceTeams;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Row(
                      children: [
                        Image.asset(
                          AppAssets.logoApp,
                          width: AppIconSize.xl,
                          height: AppIconSize.xl,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Text('CivicVoice', style: textTheme.titleLarge),
                      ],
                    ),
                  ),
                  const Divider(height: 1),
                  if (onOpenAlerts != null)
                    _DrawerItem(
                      icon: AppIcons.warning,
                      label: 'Open alerts',
                      selected: false,
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenAlerts!();
                      },
                    ),
                  if (onOpenRouting != null)
                    _DrawerItem(
                      icon: AppIcons.location,
                      label: 'Report Routing',
                      selected: false,
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenRouting!();
                      },
                    ),
                  if (AdminSession.instance.isSuperAdmin &&
                      onOpenHelpDesk != null)
                    _DrawerItem(
                      icon: AppIcons.help,
                      label: 'Help Desk',
                      selected:
                          activeDestination == AdminDrawerDestination.helpDesk,
                      onTap: () {
                        Navigator.of(context).pop();
                        onOpenHelpDesk!();
                      },
                    ),
                  // Role Management is a Super Admin-only concern — so the item is
                  // dropped entirely rather than shown disabled.
                  if (AdminSession.instance.isSuperAdmin)
                    _DrawerItem(
                      icon: AppIcons.roleManagement,
                      label: 'Role Management',
                      selected:
                          activeDestination ==
                          AdminDrawerDestination.roleManagement,
                      onTap: onOpenRoleManagement == null
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              onOpenRoleManagement!();
                            },
                    ),
                  if (AdminSession.instance.canManageTeams)
                    _DrawerItem(
                      icon: AppIcons.maintenanceTeam,
                      label: 'Maintenance Teams',
                      selected:
                          activeDestination ==
                          AdminDrawerDestination.maintenanceTeams,
                      onTap: onOpenMaintenanceTeams == null
                          ? null
                          : () {
                              Navigator.of(context).pop();
                              onOpenMaintenanceTeams!();
                            },
                    ),
                  _DrawerItem(
                    icon: AppIcons.profile,
                    label: 'Admin Profile',
                    selected:
                        activeDestination ==
                        AdminDrawerDestination.adminProfile,
                    onTap: onOpenProfile == null
                        ? null
                        : () {
                            Navigator.of(context).pop();
                            onOpenProfile!();
                          },
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            const AccountLogoutButton(),
          ],
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.label,
    required this.selected,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final selectedColor = AppSemanticColors.of(context).actionText;
    return Semantics(
      selected: selected,
      child: ListTile(
        selected: selected,
        selectedColor: selectedColor,
        selectedTileColor: AppSemanticColors.of(
          context,
        ).actionFill.withValues(alpha: 0.10),
        leading: Icon(
          icon,
          color: selected ? selectedColor : colorScheme.onSurfaceVariant,
        ),
        title: Text(label),
        onTap: onTap,
        // The current route can intentionally have no navigation callback;
        // keep it enabled for selected-color contrast rather than rendering
        // the active destination as a disabled grey item.
        enabled: onTap != null || selected,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Bottom nav
// ---------------------------------------------------------------------------

class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.selected, this.onSelected});

  final AdminTab? selected;
  final ValueChanged<AdminTab>? onSelected;

  @override
  Widget build(BuildContext context) {
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    // An assembly Admin has no System Settings to configure, so that tab
    // is dropped for them entirely rather than shown and then blocked.
    // Activity stays — see AdminSession.visibleActivity's own doc comment
    // — an assembly Admin gets their own region-scoped audit feed there,
    // just not the national health readout Super Admin also sees on it.
    final visibleTabs = AdminSession.instance.isSuperAdmin
        ? const [
            AdminTab.dashboard,
            AdminTab.users,
            AdminTab.activity,
            AdminTab.settings,
          ]
        : const [
            AdminTab.dashboard,
            AdminTab.users,
            AdminTab.activity,
            AdminTab.maintenance,
          ];
    return StillBottomNav(
      child: GlassBar(
        border: Border(top: BorderSide(color: semantic.glassBorder)),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: AppDimensions.bottomNavHeight,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              child: Row(
                children: [
                  for (final tab in visibleTabs) ...[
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
                    if (tab != visibleTabs.last)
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

  final AdminTab tab;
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
              child: Icon(
                tab.icon,
                size: AppIconSize.standard,
                color: foreground,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              tab.label,
              style: textTheme.labelMedium?.copyWith(
                color: foreground,
                fontWeight: isSelected
                    ? AppFontWeight.semiBold
                    : AppFontWeight.medium,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}
