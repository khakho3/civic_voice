import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The one selected state for every role's bottom bar: a neutral pill behind
/// the selected tab (its icon and label turn gold separately).
///
/// Matches web's nav indicator (FranzAfun/civic-voice-web#20): the same
/// iconBadgeSurface colour, full radius and 240 ms emphasized ease. Web slides
/// one pill between tabs; here each tab fades its own pill, which reads the
/// same at this size and needs no measuring. No motion when the platform asks
/// for reduced motion.
class NavSelectedPill extends StatelessWidget {
  const NavSelectedPill({
    super.key,
    required this.selected,
    required this.child,
  });

  final bool selected;
  final Widget child;

  static const duration = Duration(milliseconds: 240);

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return AnimatedContainer(
      duration: reduce ? Duration.zero : duration,
      curve: Curves.easeInOutCubicEmphasized,
      decoration: BoxDecoration(
        color: selected
            ? AppSemanticColors.of(context).iconBadgeSurface
            : AppSemanticColors.of(
                context,
              ).iconBadgeSurface.withValues(alpha: 0),
        borderRadius: BorderRadius.circular(999),
      ),
      child: child,
    );
  }
}
