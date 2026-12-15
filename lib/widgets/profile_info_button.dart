import 'package:flutter/material.dart';

import 'info_button.dart';

/// Kept for existing callers; the shared [InfoButton] owns the behaviour
/// (bottom sheet on phones, anchored popover on tablets and wider).
class ProfileInfoButton extends StatelessWidget {
  const ProfileInfoButton({
    super.key,
    required this.title,
    required this.message,
    this.items = const <String>[],
  });

  final String title;
  final String message;
  final List<String> items;

  @override
  Widget build(BuildContext context) =>
      InfoButton(title: title, message: message, items: items);
}
