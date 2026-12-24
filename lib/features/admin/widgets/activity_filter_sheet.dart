import 'package:flutter/material.dart';
import '../../../core/widgets/steady_keyboard.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../widgets/app_dropdown_field.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/glass_dialog_backdrop.dart';
import '../models/admin_audit.dart';
import '../models/admin_system_activity_data.dart';
import '../services/admin_activity_feed.dart';

/// "11 Dec 2026, 08:00" on this device's clock, as the picker shows it.
String _deviceMoment(DateTime value) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final date = value.toLocal();
  String two(int part) => part.toString().padLeft(2, '0');
  return '${date.day} ${months[date.month - 1]} ${date.year}, '
      '${two(date.hour)}:${two(date.minute)}';
}

/// The applied chip for custom dates.
String activityDatesLabel(DateTime? from, DateTime? until) => [
  if (from != null) 'From ${_deviceMoment(from)}',
  if (until != null)
    '${from == null ? 'Until' : 'until'} ${_deviceMoment(until)}',
].join(' ');

/// All of System Activity's filters in one place (Figma 5:191): a bottom sheet
/// on phones, a dialog on wider screens. Choices apply at once, so the button
/// shows the real number of matching events.
Future<void> showActivityFilterSheet(
  BuildContext context,
  AdminActivityFeed feed,
) {
  if (context.isTabletLayout) {
    return showDialog<void>(
      context: context,
      animationStyle: AppMotion.dialogAnimation(context),
      builder: (_) => GlassDialogBackdrop(
        child: Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: _ActivityFilters(feed: feed),
            ),
          ),
        ),
      ),
    );
  }
  return showCivicBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    form: true,
    builder: (_) => _ActivityFilters(feed: feed),
  );
}

class _ActivityFilters extends StatefulWidget {
  const _ActivityFilters({required this.feed});

  final AdminActivityFeed feed;

  @override
  State<_ActivityFilters> createState() => _ActivityFiltersState();
}

class _ActivityFiltersState extends State<_ActivityFilters> {
  late final _target = TextEditingController(text: _feed.value('subjectId'));
  final _targetFocus = FocusNode();

  AdminActivityFeed get _feed => widget.feed;

  @override
  void initState() {
    super.initState();
    _targetFocus.addListener(() {
      if (!_targetFocus.hasFocus) _applyTarget();
    });
  }

  @override
  void dispose() {
    _target.dispose();
    _targetFocus.dispose();
    super.dispose();
  }

  void _applyTarget() => _feed.setValue('subjectId', _target.text);

  void _reset() {
    _target.clear();
    _feed.resetSheet();
  }

  Future<DateTime?> _pick(DateTime? current) async {
    final now = DateTime.now();
    final start = (current ?? now).toLocal();
    final day = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now.add(const Duration(days: 1)),
      initialDate: start,
    );
    if (day == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: current == null
          ? const TimeOfDay(hour: 0, minute: 0)
          : TimeOfDay.fromDateTime(start),
    );
    if (time == null) return null;
    return DateTime(day.year, day.month, day.day, time.hour, time.minute);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _feed,
    builder: (context, _) {
      final theme = Theme.of(context);
      final total = _feed.page?.total;
      final label = theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      );
      const gap = SizedBox(height: AppSpacing.md);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: KeyboardPadding(child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Filter activity',
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ),
                PressScale(
                  child: TextButton(
                    onPressed: _feed.sheetFilterCount == 0 && !_feed.customDates
                        ? null
                        : _reset,
                    child: const Text('Reset'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              children: [
                Text('Time range', style: label),
                const CompactInfo(
                  title: 'Time range',
                  message:
                      "Custom dates use your device's time zone. The Until moment itself is not included.",
                ),
              ],
            ),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final range in ActivityTimeRange.values)
                  CivicFilterChip(
                    label: range.label,
                    showCheckmark: false,
                    selected: !_feed.customDates && _feed.range == range,
                    onTap: () => _feed.setRange(range),
                  ),
                CivicFilterChip(
                  label: 'Custom',
                  showCheckmark: false,
                  selected: _feed.customDates,
                  onTap: _feed.chooseCustom,
                ),
              ],
            ),
            if (_feed.customDates) ...[
              const SizedBox(height: AppSpacing.sm),
              _Pair(
                first: _MomentField(
                  label: 'From',
                  value: _feed.from,
                  onTap: () async {
                    final value = await _pick(_feed.from);
                    if (value != null) {
                      _feed.setDates(from: value, until: _feed.until);
                    }
                  },
                ),
                second: _MomentField(
                  label: 'Until',
                  value: _feed.until,
                  onTap: () async {
                    final value = await _pick(_feed.until);
                    if (value != null) {
                      _feed.setDates(from: _feed.from, until: value);
                    }
                  },
                ),
              ),
              if (_feed.datesInvalid)
                Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs),
                  child: Text(
                    'From must be before Until.',
                    style: label?.copyWith(
                      color: AppSemanticColors.of(context).errorText,
                    ),
                  ),
                ),
            ],
            gap,
            _Pair(
              first: _choice(
                'Outcome',
                'outcome',
                'Any outcome',
                auditOutcomes,
              ),
              second: _choice(
                'Severity',
                'severity',
                'Any severity',
                auditSeverities,
              ),
            ),
            gap,
            _choice('Actor', 'actorId', 'Anyone', _feed.actorChoices),
            gap,
            _choice('Event', 'action', 'Any event', _feed.actionChoices),
            gap,
            Text('Target reference', style: label),
            const SizedBox(height: AppSpacing.xs),
            TextField(
              controller: _target,
              focusNode: _targetFocus,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _applyTarget(),
              decoration: const InputDecoration(
                hintText: 'Exact record ID',
                isDense: true,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            PressScale(
              child: FilledButton(
                onPressed: _feed.datesInvalid
                    ? null
                    : () {
                        _applyTarget();
                        Navigator.of(context).pop();
                      },
                child: Text(
                  total == null
                      ? 'Show events'
                      : total == 1
                      ? 'Show 1 event'
                      : 'Show $total events',
                ),
              ),
            ),
          ],
        )),
      );
    },
  );

  Widget _choice(
    String label,
    String key,
    String any,
    Map<String, String> options,
  ) => AppDropdownField<String>(
    label: label,
    hint: any,
    value: _feed.value(key),
    items: [
      AppDropdownItem(value: '', label: any),
      for (final option in options.entries)
        AppDropdownItem(value: option.key, label: option.value),
    ],
    onChanged: (value) => _feed.setValue(key, value ?? ''),
  );
}

/// Two fields side by side, stacked when large text needs the width.
class _Pair extends StatelessWidget {
  const _Pair({required this.first, required this.second});

  final Widget first, second;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(1) > 1.4
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            first,
            const SizedBox(height: AppSpacing.md),
            second,
          ],
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: first),
            const SizedBox(width: AppSpacing.sm),
            Expanded(child: second),
          ],
        );
}

class _MomentField extends StatelessWidget {
  const _MomentField({
    required this.label,
    required this.value,
    required this.onTap,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = value == null ? 'Pick a date' : _deviceMoment(value!);
    return Semantics(
      button: true,
      label: '$label, $text',
      excludeSemantics: true,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
          Material(
            color: theme.colorScheme.surfaceContainer,
            borderRadius: AppComponentRadius.inputField,
            child: InkWell(
              borderRadius: AppComponentRadius.inputField,
              onTap: onTap,
              child: Container(
                width: double.infinity,
                constraints: const BoxConstraints(
                  minHeight: AppDimensions.controlHeightStandard,
                ),
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm + AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  text,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: value == null
                        ? theme.colorScheme.onSurfaceVariant
                        : theme.colorScheme.onSurface,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
