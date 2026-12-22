import 'package:flutter/material.dart';

import 'profile_info_button.dart';

/// A heading with the shared info button beside it, so a screen keeps its
/// heading and the longer explanation sits one tap away (info sweep, Dec 22).
/// Web's InfoLabel does the same.
class InfoTitle extends StatelessWidget {
  const InfoTitle({
    super.key,
    required this.title,
    required this.message,
    this.infoTitle,
    this.style,
  });

  final String title, message;

  /// Names the help when the heading itself reads badly after "About".
  final String? infoTitle;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: style ?? Theme.of(context).textTheme.titleLarge,
            ),
          ),
        ),
        ProfileInfoButton(title: infoTitle ?? title, message: message),
      ],
    );
  }
}
