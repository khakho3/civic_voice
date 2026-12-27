import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../widgets/profile_action_row.dart';

/// Profile's way to Help, the same for every role that asks rather than
/// answers.
class HelpProfileRow extends StatelessWidget {
  const HelpProfileRow({super.key});

  @override
  Widget build(BuildContext context) => ProfileActionRow(
    icon: AppIcons.help,
    label: 'Help',
    caption: 'Ask a question or tell us what isn’t working',
    onTap: () => Navigator.of(context).pushNamed('/help'),
  );
}
