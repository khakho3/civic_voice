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
    this.topInset = 0,
  });

  final Widget list;
  final Widget detail;
  final double listWidth;

  /// Where the line starts, when the page runs under its header.
  final double topInset;

  /// Content at least this wide shows both.
  static const double breakpoint = 880;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(width: listWidth, child: list),
      Padding(
        padding: EdgeInsets.only(top: topInset),
        child: VerticalDivider(
          width: 1,
          thickness: 1,
          color: AppSemanticColors.of(context).glassBorder,
        ),
      ),
      Expanded(child: detail),
    ],
  );
}
