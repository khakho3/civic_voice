import 'package:flutter/material.dart';

import '../core/theme/app_breakpoints.dart';
import '../core/theme/app_theme.dart';
import 'app_message.dart';
import 'glass_bar.dart';
import 'nav_selected_pill.dart';

/// One destination in a [RoleSidebar].
class RoleSidebarItem {
  const RoleSidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    this.onTap,
    this.decorateIcon,
    this.group,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// Wraps the icon, e.g. in an unread dot badge, the same way the role's
  /// bottom nav does.
  final Widget Function(Widget icon)? decorateIcon;

  /// Optional heading this item sits under, e.g. Admin's Overview, People
  /// and Account (web #20). Consecutive items with the same group share one
  /// heading; the compact rail shows a gap instead of the text.
  final String? group;
}

/// Tablet and desktop navigation shared by every role's scaffold.
///
/// Design System §19.10 puts Sidebar Navigation at [AppBreakpoints.tablet]
/// and up, and web #20 uses a sidebar on desktop. From 768 to 1023 it is a
/// compact rail (icon over label); from [extendedBreakpoint] it widens to
/// icon-and-label rows. The selected item uses the same [NavSelectedPill]
/// as the bottom nav, so both bars read as one pattern.
class RoleSidebar extends StatelessWidget {
  const RoleSidebar({super.key, required this.items});

  final List<RoleSidebarItem> items;

  static const double railWidth = 88;
  static const double extendedWidth = 232;
  static const double extendedBreakpoint = 1024;

  /// True when a role scaffold should show this sidebar instead of its
  /// bottom nav.
  static bool showsFor(BuildContext context) => context.isTabletLayout;

  @override
  Widget build(BuildContext context) {
    final extended = MediaQuery.sizeOf(context).width >= extendedBreakpoint;
    final semantic = AppSemanticColors.of(context);
    final bar = GlassBar(
      border: Border(right: BorderSide(color: semantic.glassBorder)),
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: extended ? extendedWidth : railWidth,
          child: ListView(
            // The page's list keeps the primary scroll controller, so a
            // status-bar tap scrolls the content, not the sidebar.
            primary: false,
            padding: EdgeInsets.fromLTRB(
              AppSpacing.sm,
              AppDimensions.headerHeight + AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.lg,
            ),
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (items[i].group != null &&
                    (i == 0 || items[i - 1].group != items[i].group))
                  _GroupHeading(
                    label: items[i].group!,
                    extended: extended,
                    first: i == 0,
                  ),
                _SidebarItem(item: items[i], extended: extended),
                const SizedBox(height: AppSpacing.xs),
              ],
            ],
          ),
        ),
      ),
    );
    return AppMessageClearance.sidebar(child: bar);
  }
}

class _GroupHeading extends StatelessWidget {
  const _GroupHeading({
    required this.label,
    required this.extended,
    required this.first,
  });

  final String label;
  final bool extended;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final top = first ? 0.0 : AppSpacing.md;
    if (!extended) return SizedBox(height: top);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        top,
        AppSpacing.md,
        AppSpacing.xs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: isDark
                ? AppColorsDark.secondaryText
                : AppColorsLight.secondaryText,
            fontWeight: AppFontWeight.semiBold,
          ),
        ),
      ),
    );
  }
}

class _SidebarItem extends StatelessWidget {
  const _SidebarItem({required this.item, required this.extended});

  final RoleSidebarItem item;
  final bool extended;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final foreground = item.selected
        ? semantic.actionText
        : (isDark ? AppColorsDark.secondaryText : AppColorsLight.secondaryText);
    final icon = Icon(item.icon, size: AppIconSize.md, color: foreground);
    final decorated = item.decorateIcon?.call(icon) ?? icon;
    final label = Text(
      item.label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: extended ? TextAlign.start : TextAlign.center,
      style: Theme.of(context).textTheme.labelMedium?.copyWith(
        color: foreground,
        fontWeight: item.selected
            ? AppFontWeight.semiBold
            : AppFontWeight.medium,
      ),
    );
    return Semantics(
      button: true,
      selected: item.selected,
      child: NavSelectedPill(
        selected: item.selected,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: item.onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: extended ? AppSpacing.md : AppSpacing.xs,
              vertical: AppSpacing.sm,
            ),
            child: extended
                ? Row(
                    children: [
                      decorated,
                      const SizedBox(width: AppSpacing.md),
                      Expanded(child: label),
                    ],
                  )
                : Column(
                    children: [
                      decorated,
                      const SizedBox(height: AppSpacing.xs),
                      label,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Shared body layout for every role scaffold: [body] edge to edge with the
/// glass [header] floating over it, and either [bottomNav] (phones) or a
/// [RoleSidebar] built from [sidebarItems] (tablet and up). Pass a null
/// [bottomNav] to hide it, e.g. while the keyboard is up.
class RoleShellLayout extends StatelessWidget {
  const RoleShellLayout({
    super.key,
    required this.body,
    required this.header,
    required this.bottomNav,
    required this.sidebarItems,
  });

  final Widget body;
  final Widget header;
  final Widget? bottomNav;
  final List<RoleSidebarItem> sidebarItems;

  /// Bottom space a role's content must reserve for its nav: the bottom nav
  /// height on phones, a small margin beside the sidebar.
  static double navReserve(BuildContext context, double bottomNavHeight) =>
      RoleSidebar.showsFor(context) ? AppSpacing.lg : bottomNavHeight;

  @override
  Widget build(BuildContext context) {
    final sidebar = RoleSidebar.showsFor(context);
    final content = Stack(
      children: [
        Positioned.fill(child: body),
        Align(alignment: Alignment.topCenter, child: header),
        if (!sidebar && bottomNav != null)
          Align(alignment: Alignment.bottomCenter, child: bottomNav),
      ],
    );
    if (!sidebar) return content;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RoleSidebar(items: sidebarItems),
        Expanded(child: content),
      ],
    );
  }
}
