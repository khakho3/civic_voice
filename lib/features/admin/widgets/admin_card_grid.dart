import 'package:flutter/material.dart';

import '../../../core/theme/app_spacing.dart';

/// Content width at which Admin list cards move from one column to a grid.
const double adminCardGridWidth = 880;

/// Lays Admin list cards out in one column on phones, two columns from
/// [adminCardGridWidth] and three from 1280px of content width. Each child
/// keeps its own bottom padding, so the grid only adds the column gap.
class AdminCardGrid extends StatelessWidget {
  const AdminCardGrid({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        if (width < adminCardGridWidth) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          );
        }
        final columns = width >= 1280 ? 3 : 2;
        const gap = AppSpacing.sm;
        final itemWidth = (width - gap * (columns - 1)) / columns;
        return Wrap(
          key: const ValueKey('admin-card-grid'),
          spacing: gap,
          children: [
            for (final child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}
