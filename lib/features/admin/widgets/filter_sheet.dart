import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../core/widgets/steady_keyboard.dart';
import '../../../models/assembly.dart';
import '../../../models/ghana_assemblies_data.dart';
import '../../../models/region.dart';
import '../../../widgets/app_dropdown_field.dart';
import '../../../widgets/civic_bottom_sheet.dart';
import '../../../widgets/glass_dialog_backdrop.dart';

/// Where an admin list's filters open: a bottom sheet on phones, a dialog on
/// wider screens.
Future<void> showFilterSheet(BuildContext context, WidgetBuilder builder) {
  if (context.isTabletLayout) {
    return showDialog<void>(
      context: context,
      animationStyle: AppMotion.dialogAnimation(context),
      builder: (context) => GlassDialogBackdrop(
        child: Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.only(top: AppSpacing.lg),
              child: builder(context),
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
    builder: builder,
  );
}

/// A list's filters inside [showFilterSheet]: the title with Reset beside it,
/// the fields, then the button that names how many rows are left. Choices
/// apply at once, so that number is always real.
class FilterSheetBody extends StatelessWidget {
  const FilterSheetBody({
    super.key,
    required this.title,
    required this.onReset,
    required this.showLabel,
    required this.children,
  });

  final String title;

  /// Null while nothing is filtered.
  final VoidCallback? onReset;

  /// "Show 12 users".
  final String showLabel;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(
      AppSpacing.md,
      0,
      AppSpacing.md,
      AppSpacing.lg,
    ),
    child: KeyboardPadding(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              PressScale(
                child: TextButton(
                  onPressed: onReset,
                  child: const Text('Reset'),
                ),
              ),
            ],
          ),
          for (final child in children) ...[
            const SizedBox(height: AppSpacing.md),
            child,
          ],
          const SizedBox(height: AppSpacing.lg),
          PressScale(
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(showLabel),
            ),
          ),
        ],
      ),
    ),
  );
}

/// One dropdown whose first choice, [any], filters nothing.
class FilterDropdown<T extends Object> extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.label,
    required this.any,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String any;
  final T? value;
  final Map<T, String> options;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) => AppDropdownField<T?>(
    label: label,
    hint: any,
    value: value,
    items: [
      AppDropdownItem(value: null, label: any),
      for (final option in options.entries)
        AppDropdownItem(value: option.key, label: option.value),
    ],
    onChanged: onChanged,
  );
}

/// Region, then the assembly inside it once a region is picked. Only a Super
/// Admin sees more than one region, so only a Super Admin gets these.
class PlaceFilterFields extends StatelessWidget {
  const PlaceFilterFields({
    super.key,
    required this.region,
    required this.assembly,
    required this.onChanged,
  });

  final Region? region;
  final Assembly? assembly;
  final void Function(Region? region, Assembly? assembly) onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      FilterDropdown<Region>(
        label: 'Region',
        any: 'Any region',
        value: region,
        options: {for (final option in Region.values) option: option.label},
        onChanged: (value) =>
            onChanged(value, value == region ? assembly : null),
      ),
      if (region case final region?) ...[
        const SizedBox(height: AppSpacing.md),
        FilterDropdown<Assembly>(
          label: 'Assembly',
          any: 'Any assembly',
          value: assembly,
          options: {
            for (final option in ghanaAssemblies[region] ?? const <Assembly>[])
              option: option.fullName,
          },
          onChanged: (value) => onChanged(region, value),
        ),
      ],
    ],
  );
}
