import '../../../widgets/civic_filter_chip.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../models/region.dart';
import '../../../widgets/civic_bottom_sheet.dart';

/// An explicit region-picker choice. A `null` [region] means the user chose
/// "All regions"; a `null` result from [pickRegion] means the sheet was
/// dismissed without changing the current selection.
class RegionPickerSelection {
  const RegionPickerSelection(this.region);

  final Region? region;
}

/// The regions with something to show, by name, and the one picked now.
List<Region> regionsIn(Iterable<Region?> found, {Region? current}) =>
    {...found.nonNulls, ?current}.toList()
      ..sort((a, b) => a.label.compareTo(b.label));

/// Opens the "All regions" + all 16 regions picker sheet — shared by
/// Municipal Performance and Reports Overview rather than each screen
/// duplicating the same `showModalBottomSheet` call.
///
/// `isScrollControlled: true` + a height-capped `ListView` (not a plain
/// `Column`, which is what this replaced) — 17 rows is taller than a
/// phone screen has room for below the status bar, and a bare `Column`
/// inside `SafeArea` has nothing forcing it to respect that limit, so it
/// silently overflowed rather than scrolling.
Future<RegionPickerSelection?> pickRegion(
  BuildContext context, {
  required Region? current,
  Iterable<Region> regions = Region.values,
}) {
  return showCivicBottomSheet<RegionPickerSelection>(
    context: context,
    isScrollControlled: true,
    builder: (context) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('All regions'),
              trailing: current == null
                  ? Icon(
                      AppIcons.success,
                      color: AppSemanticColors.of(context).actionText,
                    )
                  : null,
              onTap: () =>
                  Navigator.of(context).pop(const RegionPickerSelection(null)),
            ),
            for (final region in regions)
              ListTile(
                title: Text(region.label),
                trailing: region == current
                    ? Icon(
                        AppIcons.success,
                        color: AppSemanticColors.of(context).actionText,
                      )
                    : null,
                onTap: () =>
                    Navigator.of(context).pop(RegionPickerSelection(region)),
              ),
          ],
        ),
      ),
    ),
  );
}

/// A chip that opens a region picker rather than toggling a mutually-
/// exclusive selection in place — a chevron distinguishes it from an
/// ordinary filter/scope chip at a glance, the same "chip as picker
/// trigger" shape already used for date range/category/status pickers on
/// MIN-002/MIN-005. Shared by MIN-003 Municipal Performance and MIN-004
/// Reports Overview, the two screens whose lists are large enough at
/// national scale to need narrowing by region, rather than each
/// reimplementing the same chip.
class RegionPickerChip extends StatelessWidget {
  const RegionPickerChip({
    super.key,
    required this.label,
    required this.active,
    this.onTap,
  });

  final String label;

  /// True once a specific region (not "All regions") is selected — tints
  /// the chip the same way an actively-selected scope/status chip would.
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return CivicFilterChip(
      label: label,
      selected: active,
      picker: true,
      onTap: onTap,
      leading: const Icon(AppIcons.municipality, size: AppIconSize.sm),
      trailing: const Icon(AppIcons.chevronDown, size: AppIconSize.sm),
    );
  }
}
