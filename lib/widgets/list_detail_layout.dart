import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// A list beside the record picked from it, once there is room (Figma 9:208
/// and 9:415). Narrower screens show [list] alone and open records as pages.
class ListDetailLayout extends StatelessWidget {
  const ListDetailLayout({
    super.key,
    required this.list,
    required this.detail,
    this.listWidth = 420,
  });

  final Widget list;
  final Widget detail;
  final double listWidth;

  /// Content at least this wide shows both.
  static const double breakpoint = 960;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: listWidth, child: list),
      VerticalDivider(
        width: 1,
        thickness: 1,
        color: AppSemanticColors.of(context).glassBorder,
      ),
      Expanded(child: detail),
    ],
  );
}

/// What the detail side says before a record is picked.
class ListDetailPlaceholder extends StatelessWidget {
  const ListDetailPlaceholder(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.lg),
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    ),
  );
}
