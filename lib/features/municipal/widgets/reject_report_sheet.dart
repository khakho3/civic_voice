import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/app_haptics.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../models/verification_data.dart';

typedef RejectDecision = ({String reason, QuickRejectionReason category});

/// The one way to reject a report, on Review and on Verify. The reason and the
/// category are both needed: the reporter reads the reason, and the server
/// uses the category to weigh their next reports. Null when the officer
/// cancels.
Future<RejectDecision?> showRejectReportSheet(
  BuildContext context, {
  RejectDecision? initial,
}) => showCivicBottomSheet<RejectDecision>(
  context: context,
  isScrollControlled: true,
  form: true,
  builder: (_) => _RejectForm(initial: initial),
);

class _RejectForm extends StatefulWidget {
  const _RejectForm({this.initial});

  final RejectDecision? initial;

  @override
  State<_RejectForm> createState() => _RejectFormState();
}

class _RejectFormState extends State<_RejectForm> {
  late final _reason = TextEditingController(text: widget.initial?.reason);
  late QuickRejectionReason? _category = widget.initial?.category;

  @override
  void initState() {
    super.initState();
    _reason.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final reason = _reason.text.trim();
    final category = _category;
    return KeyboardPadding(child: SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Reject this report?',
                style: theme.textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              "The reporter is told, and sees your reason. This can't be "
              'undone.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            TextField(
              controller: _reason,
              minLines: 3,
              maxLines: 5,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Reason for rejection',
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Text('Category', style: theme.textTheme.labelLarge),
                const CompactInfo(
                  title: 'Rejection categories',
                  message:
                      'The reporter sees only what you write. The category '
                      'changes how much their next reports count.',
                  items: [
                    'Duplicate report: already open under another reference. '
                        'Smallest effect.',
                    'Insufficient evidence: may be real, but there is not '
                        'enough to act on. Moderate effect.',
                    'False report: made up, or the issue does not exist. '
                        'Largest effect, so use it only when you are sure.',
                  ],
                ),
              ],
            ),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final option in QuickRejectionReason.values)
                  CivicFilterChip(
                    label: option.label,
                    selected: option == category,
                    onTap: () {
                      AppHaptics.activate();
                      setState(() => _category = option);
                    },
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              overflowAlignment: OverflowBarAlignment.end,
              spacing: AppSpacing.sm,
              overflowSpacing: AppSpacing.sm,
              children: [
                PressScale(
                  child: TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Cancel'),
                  ),
                ),
                PressScale(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: semantic.error,
                      foregroundColor: semantic.onError,
                    ),
                    onPressed: reason.isEmpty || category == null
                        ? null
                        : () => Navigator.of(
                            context,
                          ).pop((reason: reason, category: category)),
                    child: const Text('Reject report'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ));
  }
}
