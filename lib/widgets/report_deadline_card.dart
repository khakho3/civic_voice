import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../utils/report_deadline.dart';
import 'civic_bottom_sheet.dart';
import 'compact_records.dart';
import 'deadline_field.dart';
import 'deadline_tag.dart';
import 'info_title.dart';

/// The deadline on a report's progress and task pages. Only the reviewing
/// officer gets [onChange], the button that changes it.
class ReportDeadlineCard extends StatelessWidget {
  const ReportDeadlineCard({super.key, required this.deadline, this.onChange});

  final ReportDeadline deadline;
  final VoidCallback? onChange;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final dueAt = deadline.dueAt;
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoTitle(
          title: 'Deadline',
          message: deadlineInfo,
          style: textTheme.titleSmall,
        ),
        Text(
          dueAt == null ? 'No deadline' : formatDeadline(dueAt),
          style: textTheme.bodyMedium,
        ),
        if (deadline.overdue) ...[
          const SizedBox(height: AppSpacing.xs),
          DeadlineTag(deadline: deadline),
        ],
      ],
    );
    if (onChange == null) return CompactCard(child: copy);
    final button = PressScale(
      child: OutlinedButton(
        onPressed: onChange,
        child: Text(dueAt == null ? 'Set deadline' : 'Change'),
      ),
    );
    return CompactCard(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final body = MediaQuery.textScalerOf(context).scale(AppFontSize.body);
          // Small phone or large text: the button goes under the date.
          if (constraints.maxWidth < 16 * body) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                copy,
                const SizedBox(height: AppSpacing.sm),
                button,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: copy),
              const SizedBox(width: AppSpacing.sm),
              button,
            ],
          );
        },
      ),
    );
  }
}

/// Asks for a new deadline for a job the team already has. Null when the
/// officer cancels; otherwise `dueAt` is the new deadline, or null to remove
/// the one that is set.
Future<({DateTime? dueAt})?> showChangeDeadlineSheet(
  BuildContext context, {
  required DateTime? current,
}) => showCivicBottomSheet<({DateTime? dueAt})>(
  context: context,
  isScrollControlled: true,
  form: true,
  builder: (_) => _ChangeDeadlineForm(current: current),
);

class _ChangeDeadlineForm extends StatefulWidget {
  const _ChangeDeadlineForm({required this.current});

  final DateTime? current;

  @override
  State<_ChangeDeadlineForm> createState() => _ChangeDeadlineFormState();
}

class _ChangeDeadlineFormState extends State<_ChangeDeadlineForm> {
  DeadlinePick _pick = DeadlinePick.nothing;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final current = widget.current;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md,
        AppSpacing.md,
        AppSpacing.md,
        MediaQuery.paddingOf(context).bottom + AppSpacing.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            current == null ? 'Set a deadline' : 'Change the deadline',
            style: textTheme.titleLarge,
          ),
          if (current != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Now ${formatDeadline(current)}.',
              style: textTheme.bodyMedium,
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          DeadlineField(
            label: 'Deadline',
            noneLabel: 'Remove deadline',
            allowNone: current != null,
            value: _pick,
            onChanged: (value) => setState(() => _pick = value),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              PressScale(
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              PressScale(
                child: FilledButton(
                  onPressed: _pick.ready()
                      ? () => Navigator.pop(context, (dueAt: _pick.dueAt()))
                      : null,
                  child: const Text('Save'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
