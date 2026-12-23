import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import 'info_title.dart';

/// Quiet form grouping with controls inside the same opaque card as its title.
class FormSectionCard extends StatelessWidget {
  const FormSectionCard({
    super.key,
    required this.title,
    this.info,
    required this.child,
  });
  final String title;

  /// Optional explanation, behind the shared info icon beside [title].
  final String? info;
  final Widget child;
  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    elevation: 0,
    color: Theme.of(context).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: AppSemanticColors.of(context).glassBorder),
    ),
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (info == null)
            Text(title, style: Theme.of(context).textTheme.titleMedium)
          else
            InfoTitle(
              title: title,
              message: info!,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          const SizedBox(height: AppSpacing.sm),
          child,
        ],
      ),
    ),
  );
}
