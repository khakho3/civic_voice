import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/report_category.dart';
import '../../../services/maintenance_status_service.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../models/report_draft.dart';
import 'create_report_frame.dart';
import 'reports_paused_notice.dart';

/// Limits the API enforces on report text (POST and PATCH /api/reports).
/// A title is counted after trimming.
abstract final class ReportTextLimits {
  static const minTitle = 3;
  static const maxTitle = 120;
  static const maxDescription = 2000;
}

/// Create Report step 3 (Figma 52:264 and 55:931). The page keeps the words
/// and the category; this only shows them.
class ReportDetailsStep extends StatelessWidget {
  const ReportDetailsStep({
    super.key,
    required this.title,
    required this.description,
    required this.category,
    required this.onCategory,
    required this.onChanged,
    required this.showErrors,
    required this.checking,
    required this.onContinue,
    required this.onBack,
    required this.onMyReports,
  });

  final TextEditingController title;
  final TextEditingController description;
  final ReportCategory category;
  final ValueChanged<ReportCategory> onCategory;
  final VoidCallback onChanged;
  final bool showErrors;

  /// Looking for similar reports.
  final bool checking;
  final VoidCallback onContinue;
  final VoidCallback onBack;
  final VoidCallback onMyReports;

  String? get _titleError {
    final length = title.text.trim().length;
    if (!showErrors || length >= ReportTextLimits.minTitle) return null;
    return length == 0
        ? 'Add a title'
        : 'Use at least ${ReportTextLimits.minTitle} characters';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<ReportIntakeStatus>(
      valueListenable: MaintenanceStatusService.instance.intake,
      builder: (context, intake, _) => CreateReportFrame(
        step: ReportDraftStep.details,
        heading: 'What is it?',
        line: 'Give it a title and check the category.',
        onBack: onBack,
        actionLabel: intake.reportsPaused
            ? 'Check for an existing report'
            : 'Continue',
        busy: checking,
        busyLabel: 'Checking similar reports',
        onAction: onContinue,
        children: [
          if (intake.reportsPaused) ...[
            ReportsPausedNotice(
              status: intake,
              onMyReports: checking ? null : onMyReports,
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          Text('Title', style: theme.textTheme.titleSmall),
          const SizedBox(height: AppSpacing.sm),
          _Field(
            controller: title,
            hint: 'e.g. Broken streetlight',
            maxLength: ReportTextLimits.maxTitle,
            error: _titleError,
            onChanged: onChanged,
          ),
          const SizedBox(height: AppSpacing.md),
          Text('Category', style: theme.textTheme.titleSmall),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final value in const [
                ReportCategory.infrastructure,
                ReportCategory.sanitation,
                ReportCategory.safety,
                ReportCategory.other,
              ])
                CivicFilterChip(
                  label: value.label,
                  selected: value == category,
                  showCheckmark: false,
                  onTap: () => onCategory(value),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text.rich(
            TextSpan(
              text: 'What is wrong? ',
              style: theme.textTheme.titleSmall,
              children: [
                TextSpan(
                  text: '(optional)',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          _Field(
            controller: description,
            hint: 'What you see, and anything that helps find it',
            maxLength: ReportTextLimits.maxDescription,
            lines: 5,
            onChanged: onChanged,
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '${description.text.characters.length} / '
            '${ReportTextLimits.maxDescription}',
            textAlign: TextAlign.end,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.maxLength,
    required this.onChanged,
    this.lines = 1,
    this.error,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final int lines;
  final String? error;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: AppRadius.allMd,
          borderSide: BorderSide(color: color, width: width),
        );
    return TextField(
      controller: controller,
      minLines: lines,
      maxLines: lines == 1 ? 1 : 8,
      onChanged: (_) => onChanged(),
      inputFormatters: [LengthLimitingTextInputFormatter(maxLength)],
      textCapitalization: TextCapitalization.sentences,
      textInputAction: lines == 1
          ? TextInputAction.next
          : TextInputAction.newline,
      style: Theme.of(context).textTheme.bodyLarge,
      decoration: InputDecoration(
        hintText: hint,
        errorText: error,
        filled: true,
        fillColor: colors.surface,
        contentPadding: const EdgeInsets.all(AppSpacing.md),
        enabledBorder: border(colors.outline),
        focusedBorder: border(AppSemanticColors.of(context).focus, 1.6),
        errorBorder: border(colors.error),
        focusedErrorBorder: border(colors.error, 1.6),
      ),
    );
  }
}
