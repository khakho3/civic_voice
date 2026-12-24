import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/report_category.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/gideon.dart';
import '../models/report_draft.dart';

/// Who chose the category, in small print under it.
class CategoryOriginLine extends StatelessWidget {
  const CategoryOriginLine(this.origin, {super.key});

  final CategoryOrigin origin;

  @override
  Widget build(BuildContext context) => IconLine(origin.icon, origin.label);
}

/// The Change button and the short list it opens.
class ChangeCategoryButton extends StatelessWidget {
  const ChangeCategoryButton({
    super.key,
    required this.current,
    required this.onPick,
  });

  final ReportCategory? current;
  final ValueChanged<ReportCategory>? onPick;

  Future<void> _open(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final picked = await showCivicBottomSheet<ReportCategory>(
      context: context,
      isScrollControlled: true,
      form: true,
      builder: (_) => _CategorySheet(current: current),
    );
    // Tapping the suggested one makes it the person's own.
    if (picked != null) onPick?.call(picked);
  }

  @override
  Widget build(BuildContext context) => PressScale(
    child: TextButton(
      onPressed: onPick == null ? null : () => _open(context),
      child: const Text('Change', semanticsLabel: 'Change category'),
    ),
  );
}

class _CategorySheet extends StatelessWidget {
  const _CategorySheet({required this.current});

  final ReportCategory? current;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Semantics(
              header: true,
              child: Text('Choose a category', style: text.titleLarge),
            ),
          ),
          for (final value in const [
            ReportCategory.infrastructure,
            ReportCategory.sanitation,
            ReportCategory.safety,
            ReportCategory.other,
          ])
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
              ),
              selected: value == current,
              selectedColor: Theme.of(context).colorScheme.onSurface,
              title: Text(
                value.label,
                style: text.bodyLarge?.copyWith(
                  fontWeight: value == current ? AppFontWeight.semiBold : null,
                ),
              ),
              trailing: value == current
                  ? Icon(
                      AppIcons.check,
                      size: AppIconSize.md,
                      color: AppSemanticColors.of(context).actionText,
                    )
                  : null,
              onTap: () => Navigator.of(context).pop(value),
            ),
        ],
      ),
    );
  }
}

/// The category on the details step. It fills itself in from the words.
class ReportCategoryRow extends StatelessWidget {
  const ReportCategoryRow({
    super.key,
    required this.category,
    required this.origin,
    required this.onPick,
  });

  /// Null until there are words to go by.
  final ReportCategory? category;
  final CategoryOrigin origin;
  final ValueChanged<ReportCategory>? onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final category = this.category;
    return Material(
      color: theme.colorScheme.surface,
      borderRadius: AppRadius.allMd,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          12,
          AppSpacing.sm,
          12,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      'Category',
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    if (category == null)
                      Text(
                        'Fills in as you type',
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: muted,
                        ),
                      )
                    else ...[
                      Text(category.label, style: theme.textTheme.titleSmall),
                      CategoryOriginLine(origin),
                    ],
                  ],
                ),
              ),
              ChangeCategoryButton(current: category, onPick: onPick),
            ],
          ),
        ),
      ),
    );
  }
}
