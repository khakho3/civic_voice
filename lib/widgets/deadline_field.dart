import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/app_haptics.dart';
import '../utils/report_deadline.dart';
import 'civic_filter_chip.dart';
import 'info_title.dart';

/// Optional deadline for a maintenance job: assigning, sending back, changing.
///
/// [noneLabel] names the "leave it" chip, and [note] is what stays true while
/// that chip is on. [allowNone] false leaves the chip out. Web's DeadlineField
/// has the same chips, wording and order.
class DeadlineField extends StatelessWidget {
  const DeadlineField({
    super.key,
    required this.value,
    required this.onChanged,
    this.label = 'Deadline (optional)',
    this.noneLabel,
    this.note,
    this.allowNone = true,
    this.enabled = true,
  });

  final DeadlinePick value;
  final ValueChanged<DeadlinePick> onChanged;
  final String label;
  final String? noneLabel, note;
  final bool allowNone, enabled;

  Future<void> _pickDay(BuildContext context) async {
    final now = DateTime.now().toUtc();
    final range = pickableDays(now);
    final day = value.day;
    final inRange =
        day != null && !day.isBefore(range.min) && !day.isAfter(range.max);
    final picked = await showDatePicker(
      context: context,
      helpText: 'Due by 17:00 on',
      firstDate: range.min,
      lastDate: range.max,
      initialDate: inRange ? day : range.min,
      currentDate: now,
    );
    if (picked == null) return;
    // The picker answers in the phone's own zone; keep only the day.
    onChanged(
      DeadlinePick(
        DeadlineChoice.date,
        DateTime.utc(picked.year, picked.month, picked.day),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final dueAt = value.dueAt(now);
    final day = value.day;
    final range = pickableDays(now);
    final message = dueAt != null
        ? 'Due ${formatDeadline(dueAt)}'
        : value.choice == DeadlineChoice.none
        ? note
        : value.choice == DeadlineChoice.date && day != null
        ? 'Pick a day from ${formatDeadlineDay(range.min)} to '
              '${formatDeadlineDay(range.max)}'
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InfoTitle(
          title: label,
          message: deadlineInfo,
          style: theme.textTheme.titleSmall,
        ),
        Wrap(
          spacing: AppSpacing.xs,
          children: [
            for (final choice in DeadlineChoice.values)
              if (choice != DeadlineChoice.none || allowNone)
                CivicFilterChip(
                  label: choice == DeadlineChoice.none
                      ? noneLabel ?? choice.label
                      : choice.label,
                  selected: value.choice == choice,
                  onTap: !enabled
                      ? null
                      : () {
                          AppHaptics.activate();
                          onChanged(DeadlinePick(choice, day));
                          if (choice == DeadlineChoice.date) _pickDay(context);
                        },
                ),
          ],
        ),
        if (value.choice == DeadlineChoice.date) ...[
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            button: true,
            child: InkWell(
              key: const ValueKey('deadline-day'),
              borderRadius: AppComponentRadius.inputField,
              onTap: enabled ? () => _pickDay(context) : null,
              child: InputDecorator(
                isEmpty: day == null,
                decoration: InputDecoration(
                  labelText: 'Due by 17:00 on',
                  enabled: enabled,
                  suffixIcon: const Icon(AppIcons.calendar),
                ),
                child: day == null ? null : Text(formatDeadlineDay(day, now)),
              ),
            ),
          ),
        ],
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.xs),
            child: Semantics(
              liveRegion: true,
              child: Text(
                message,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
