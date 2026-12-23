import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/press_scale.dart';
import '../services/app_haptics.dart';
import 'app_message.dart';
import 'count_badge.dart';

/// One destination in a [RoleSidebar].
class RoleSidebarItem {
  const RoleSidebarItem({
    required this.icon,
    required this.label,
    required this.selected,
    this.onTap,
    this.count,
    this.group,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  /// A red number at the end of the row (on the icon in the narrow rail),
  /// e.g. open alerts or unread notifications. Zero shows nothing.
  final LiveCount? count;

  /// Optional heading this item sits under, e.g. Admin's Overview, People
  /// and Account (web #20). Consecutive items with the same group share one
  /// heading; the compact rail shows a gap instead of the text.
  final String? group;
}

/// The one gold action above the destinations: Citizen's Create report.
class RoleSidebarAction {
  const RoleSidebarAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Tablet and desktop navigation shared by every role's scaffold
/// (Figma 4:136 and 16:38).
///
/// From 768 to 1023 it is a 72 px icon rail with the labels as tooltips; from
/// [extendedBreakpoint] it is a 240 px sidebar with the brand on top. The
/// selected row is a neutral pill with a gold icon and plain text.
class RoleSidebar extends StatelessWidget {
  const RoleSidebar({super.key, required this.items, this.action});

  final List<RoleSidebarItem> items;
  final RoleSidebarAction? action;

  static const double railWidth = 72;
  static const double extendedWidth = 240;
  static const double extendedBreakpoint = 1024;

  /// True when a role scaffold should show this sidebar instead of its
  /// bottom nav.
  static bool showsFor(BuildContext context) => context.isTabletLayout;

  /// What is left for a page beside the sidebar.
  static double pageWidth(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    if (!showsFor(context)) return width;
    final rest =
        width - (width >= extendedBreakpoint ? extendedWidth : railWidth);
    return (rest > WideContent.maxWidth ? WideContent.maxWidth : rest) -
        2 * WideContent.gutterOf(context);
  }

  @override
  Widget build(BuildContext context) {
    final extended = MediaQuery.sizeOf(context).width >= extendedBreakpoint;
    final semantic = AppSemanticColors.of(context);
    final action = this.action;
    final bar = Material(
      color: Theme.of(context).colorScheme.surface,
      shape: Border(right: BorderSide(color: semantic.glassBorder)),
      child: SafeArea(
        right: false,
        child: SizedBox(
          width: extended ? extendedWidth : railWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SidebarBrand(extended: extended),
              Expanded(
                child: ListView(
                  // The page's list keeps the primary scroll controller, so a
                  // status-bar tap scrolls the content, not the sidebar.
                  primary: false,
                  padding: EdgeInsets.fromLTRB(
                    extended ? AppSpacing.md : AppSpacing.sm,
                    AppSpacing.md,
                    extended ? AppSpacing.md : AppSpacing.sm,
                    AppSpacing.lg,
                  ),
                  children: [
                    if (action != null) ...[
                      _SidebarAction(action: action, extended: extended),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    for (var i = 0; i < items.length; i++) ...[
                      if (items[i].group != null &&
                          (i == 0 || items[i - 1].group != items[i].group))
                        _GroupHeading(
                          label: items[i].group!,
                          extended: extended,
                          first: i == 0,
                        ),
                      _SidebarItem(item: items[i], extended: extended),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    return AppMessageClearance.sidebar(child: bar);
  }
}

VoidCallback? _withHaptics(VoidCallback? onTap) => onTap == null
    ? null
    : () {
        AppHaptics.activate();
        onTap();
      };

class _SidebarBrand extends StatelessWidget {
  const _SidebarBrand({required this.extended});

  final bool extended;

  @override
  Widget build(BuildContext context) {
    final logo = Image.asset(
      AppAssets.logoApp,
      width: AppIconSize.lg,
      height: AppIconSize.lg,
      excludeFromSemantics: extended,
      semanticLabel: extended ? null : 'CivicVoice',
    );
    return SizedBox(
      height: AppDimensions.headerHeight,
      child: extended
          ? Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                children: [
                  logo,
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'CivicVoice',
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            )
          : Center(child: logo),
    );
  }
}

class _SidebarAction extends StatelessWidget {
  const _SidebarAction({required this.action, required this.extended});

  final RoleSidebarAction action;
  final bool extended;

  @override
  Widget build(BuildContext context) => PressScale(
    child: extended
        ? FilledButton.icon(
            onPressed: _withHaptics(action.onTap),
            icon: Icon(action.icon, size: AppIconSize.md),
            label: Text(action.label),
          )
        : FilledButton(
            onPressed: _withHaptics(action.onTap),
            style: FilledButton.styleFrom(padding: EdgeInsets.zero),
            child: Tooltip(
              message: action.label,
              child: Icon(
                action.icon,
                size: AppIconSize.md,
                semanticLabel: action.label,
              ),
            ),
          ),
  );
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
    final top = first ? 0.0 : AppSpacing.lg;
    if (!extended) return SizedBox(height: first ? 0 : AppSpacing.md);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.sm,
        top,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      child: Semantics(
        header: true,
        child: Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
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
    final colors = Theme.of(context).colorScheme;
    final onTap = _withHaptics(item.onTap);
    final icon = Icon(
      item.icon,
      size: AppIconSize.md,
      color: item.selected ? semantic.actionText : colors.onSurfaceVariant,
    );

    Widget row(int count) {
      final content = extended
          ? Row(
              children: [
                icon,
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Text(
                    item.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: item.selected
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                      fontWeight: item.selected
                          ? AppFontWeight.semiBold
                          : AppFontWeight.medium,
                    ),
                  ),
                ),
                if (count > 0) CountBadge(count: count),
              ],
            )
          : Center(
              child: CountBadge.on(count: count, child: icon),
            );
      final button = Semantics(
        button: true,
        container: true,
        selected: item.selected,
        enabled: item.onTap != null,
        label: count > 0 ? '${item.label}, $count' : item.label,
        excludeSemantics: true,
        onTap: onTap,
        child: SizedBox(
          height: AppDimensions.controlHeightStandard,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs / 2),
            child: Material(
              color: item.selected
                  ? semantic.iconBadgeSurface
                  : Colors.transparent,
              borderRadius: AppRadius.allSm,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: extended ? AppSpacing.sm : 0,
                  ),
                  child: content,
                ),
              ),
            ),
          ),
        ),
      );
      return extended
          ? button
          : Tooltip(
              message: item.label,
              excludeFromSemantics: true,
              child: button,
            );
    }

    final count = item.count;
    if (count == null) return row(0);
    return ListenableBuilder(
      listenable: count.changes,
      builder: (context, _) => row(count.read()),
    );
  }
}

/// Lines a page up with the wide top bar's title and stops it at 1200 px
/// (Figma 16:38). Pages keep their own 16 px side padding, so this adds the
/// rest of the 40. Phones get [child] untouched.
class WideContent extends StatelessWidget {
  const WideContent({super.key, required this.child});

  final Widget child;

  static const double maxWidth = 1200;

  /// Space between the top bar and the page's first row (Figma 9:415).
  static double topOf(BuildContext context) =>
      RoleSidebar.showsFor(context) ? AppSpacing.lg : AppSpacing.sm;

  /// What this adds on each side, less beside the narrow rail.
  static double gutterOf(BuildContext context) =>
      MediaQuery.sizeOf(context).width >= RoleSidebar.extendedBreakpoint
      ? AppSpacing.lg
      : AppSpacing.sm;

  @override
  Widget build(BuildContext context) {
    if (!RoleSidebar.showsFor(context)) return child;
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutterOf(context)),
          child: child,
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
        Positioned.fill(child: WideContent(child: body)),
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
