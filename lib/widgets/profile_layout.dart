import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// Shared page layout for every role's Profile.
///
/// Phones get one scrolling column: the identity [header], then [children].
/// From [wideBreakpoint] up, the identity sits in its own card on the left
/// and stays put while the groups on the right scroll, the same list +
/// detail rhythm as System Settings. The groups keep a readable width
/// instead of stretching across a desktop window.
class ProfileLayout extends StatelessWidget {
  const ProfileLayout({
    super.key,
    required this.padding,
    required this.header,
    required this.children,
    this.wideKey,
    this.physics,
  });

  /// Outer padding, including the top bar and bottom nav insets.
  final EdgeInsets padding;

  /// Usually a ProfileHeaderCard.
  final Widget header;

  /// Banners, callouts and groups, in reading order.
  final List<Widget> children;

  /// Key for the side-by-side row, so a screen's tests can tell which
  /// layout is showing.
  final Key? wideKey;

  /// Scroll physics for the scrolling column(s), e.g. so pull-to-refresh
  /// works on a short page.
  final ScrollPhysics? physics;

  static const double wideBreakpoint = 880;
  static const double identityWidth = 320;
  static const double groupsMaxWidth = 720;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < wideBreakpoint) {
          return ListView(
            physics: physics,
            padding: padding,
            children: [header, ...children],
          );
        }
        final colorScheme = Theme.of(context).colorScheme;
        return Row(
          key: wideKey,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: identityWidth + padding.left + AppSpacing.lg,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  padding.left,
                  padding.top,
                  AppSpacing.lg,
                  padding.bottom,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: AppSemanticColors.of(context).profileRowSurface,
                    borderRadius: AppRadius.allLg,
                    border: Border.all(color: colorScheme.outlineVariant),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.only(top: AppSpacing.md),
                    child: header,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                physics: physics,
                padding: EdgeInsets.fromLTRB(
                  0,
                  padding.top,
                  padding.right,
                  padding.bottom,
                ),
                children: [
                  Align(
                    alignment: Alignment.topLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: groupsMaxWidth,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: children,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
