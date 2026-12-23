import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../utils/report_deadline.dart';

/// "Due 24 Dec" or, in red with the warning icon, "1 day overdue". Nothing
/// when the report has neither. Web's DeadlineTag does the same.
class DeadlineTag extends StatelessWidget {
  const DeadlineTag({super.key, required this.deadline, this.style});

  final ReportDeadline? deadline;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final label = deadline?.label();
    if (label == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final color = label.overdue
        ? AppSemanticColors.of(context).errorText
        : theme.colorScheme.onSurfaceVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          label.overdue ? AppIcons.warning : AppIcons.calendar,
          size: AppIconSize.sm,
          color: color,
        ),
        const SizedBox(width: AppSpacing.xs),
        Flexible(
          child: Text(
            label.text[0].toUpperCase() + label.text.substring(1),
            style: (style ?? theme.textTheme.bodySmall)?.copyWith(
              color: color,
              fontWeight: label.overdue ? AppFontWeight.semiBold : null,
            ),
          ),
        ),
      ],
    );
  }
}
