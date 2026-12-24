import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

/// One (value, label) entry for [AppDropdownField].
class AppDropdownItem<T> {
  const AppDropdownItem({required this.value, required this.label});

  final T value;
  final String label;
}

/// The shared dropdown trigger + menu used everywhere a field needs a
/// picklist — replaces the raw `DropdownButton`, whose built-in menu
/// anchors to the *selected item's* position rather than to the button
/// itself (the "doesn't appear under the button" bug). This one opens
/// directly below the trigger, as wide as it, and always stays in the space
/// the keyboard leaves free (see [_MenuLayout]).
///
/// Lists longer than [searchThreshold] entries automatically grow a search
/// field at the top of the menu that filters by label — no per-call-site
/// opt-in needed, so a long list (e.g. Ghana's assemblies) gets one for
/// free while short lists (e.g. a 3-option time range) stay plain.
class AppDropdownField<T> extends StatefulWidget {
  const AppDropdownField({
    super.key,
    this.label,
    required this.hint,
    required this.value,
    required this.items,
    required this.onChanged,
    this.errorText,
    this.searchThreshold = 10,
    this.leadingIcon,
    this.expanded = true,
    this.glass = false,
  });

  /// Field caption shown above the trigger — null/omitted renders no label
  /// row at all (e.g. a compact inline filter control that's already
  /// self-explanatory from context), rather than reserving empty space.
  final String? label;
  final String hint;
  final T? value;
  final List<AppDropdownItem<T>> items;

  /// Null disables the field entirely — matches `DropdownButton`'s own
  /// null-onChanged-means-disabled convention, so existing call sites that
  /// conditionally disable (e.g. "no region chosen yet") port over as-is.
  final ValueChanged<T?>? onChanged;
  final String? errorText;
  final int searchThreshold;

  /// Optional glyph shown before the trigger's value/hint text — e.g. a
  /// calendar icon on a date-range picker. Menu rows stay text-only.
  final IconData? leadingIcon;

  /// True (default) fills the available width — the normal form-field
  /// look. False hugs the selected value's own natural width instead
  /// (e.g. a compact inline control next to a settings row's label) —
  /// stretching a short value like "Daily" to fill a full-width row turns
  /// it into an oversized pill with dead space before the chevron.
  final bool expanded;

  /// True tints the trigger with the glass surface token instead of the
  /// opaque `surfaceContainer` fill — for filter-context instances only
  /// (e.g. a time-range/date-range filter), where §19.10 explicitly
  /// permits glass. Defaults false because this same widget also backs
  /// plain form fields (Region/Assembly, Role, Status) — glass is
  /// prohibited there, so it's opt-in per call site, not a theme default.
  final bool glass;

  @override
  State<AppDropdownField<T>> createState() => _AppDropdownFieldState<T>();
}

class _AppDropdownFieldState<T> extends State<AppDropdownField<T>>
    with AutomaticKeepAliveClientMixin {
  final _menuController = MenuController();
  final _searchController = TextEditingController();
  String _query = '';
  var _spot = _MenuSpot();

  // A list drops the rows that the keyboard pushes far out of view, and the
  // open menu would go with its field.
  @override
  bool get wantKeepAlive => _menuController.isOpen;

  void _opened() {
    _spot = _MenuSpot();
    updateKeepAlive();
  }

  void _closed() {
    _resetSearch();
    updateKeepAlive();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String? _labelFor(T? value) {
    if (value == null) return null;
    for (final item in widget.items) {
      if (item.value == value) return item.label;
    }
    return null;
  }

  List<AppDropdownItem<T>> get _filteredItems {
    if (_query.isEmpty) return widget.items;
    final query = _query.toLowerCase();
    return widget.items
        .where((item) => item.label.toLowerCase().contains(query))
        .toList();
  }

  void _resetSearch() {
    if (_query.isNotEmpty) setState(() => _query = '');
    _searchController.clear();
  }

  void _select(AppDropdownItem<T>? item) {
    widget.onChanged?.call(item?.value);
    _menuController.close();
    _resetSearch();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = Theme.of(context).extension<AppSemanticColors>()!;
    final fillColor = widget.glass
        ? semantic.glassSurface
        : colorScheme.surfaceContainer;
    final hasError = widget.errorText != null;
    final enabled = widget.onChanged != null;
    final selectedLabel = _labelFor(widget.value);
    final showSearch = widget.items.length > widget.searchThreshold;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label != null) ...[
          Text(widget.label!, style: textTheme.bodySmall),
          const SizedBox(height: AppSpacing.xs),
        ],
        LayoutBuilder(
          builder: (context, constraints) {
            return RawMenuAnchor(
              controller: _menuController,
              consumeOutsideTaps: true,
              onOpen: _opened,
              onClose: _closed,
              overlayBuilder: (context, info) {
                final items = _filteredItems;
                return _MenuOverlay(
                  info: info,
                  spot: _spot,
                  controller: _menuController,
                  hiddenHeight:
                      _DropdownMenuContent.listHeight(widget.items.length) -
                      _DropdownMenuContent.listHeight(items.length),
                  child: _DropdownMenuContent<T>(
                    width: widget.expanded ? constraints.maxWidth : null,
                    items: items,
                    selectedValue: widget.value,
                    showSearch: showSearch,
                    searchController: _searchController,
                    onQueryChanged: (query) => setState(() => _query = query),
                    onSelected: _select,
                  ),
                );
              },
              builder: (context, controller, _) {
                return Material(
                  color: enabled
                      ? fillColor
                      : fillColor.withValues(alpha: fillColor.a * 0.5),
                  borderRadius: AppComponentRadius.inputField,
                  child: InkWell(
                    borderRadius: AppComponentRadius.inputField,
                    onTap: enabled
                        ? () => controller.isOpen
                              ? controller.close()
                              : controller.open()
                        : null,
                    child: Container(
                      height: AppDimensions.controlHeightStandard,
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.md,
                      ),
                      decoration: hasError
                          ? BoxDecoration(
                              borderRadius: AppComponentRadius.inputField,
                              border: Border.all(color: AppColors.error),
                            )
                          : null,
                      child: Row(
                        mainAxisSize: widget.expanded
                            ? MainAxisSize.max
                            : MainAxisSize.min,
                        children: [
                          if (widget.leadingIcon != null) ...[
                            Icon(
                              widget.leadingIcon,
                              size: AppIconSize.sm,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                          ],
                          if (widget.expanded)
                            Expanded(
                              child: Text(
                                selectedLabel ?? widget.hint,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: textTheme.bodyLarge?.copyWith(
                                  color: selectedLabel == null
                                      ? colorScheme.onSurfaceVariant
                                      : (enabled
                                            ? colorScheme.onSurface
                                            : colorScheme.onSurfaceVariant),
                                ),
                              ),
                            )
                          else
                            Text(
                              selectedLabel ?? widget.hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodyLarge?.copyWith(
                                color: selectedLabel == null
                                    ? colorScheme.onSurfaceVariant
                                    : (enabled
                                          ? colorScheme.onSurface
                                          : colorScheme.onSurfaceVariant),
                              ),
                            ),
                          const SizedBox(width: AppSpacing.sm),
                          Icon(
                            AppIcons.chevronDown,
                            size: AppIconSize.sm,
                            color: colorScheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            );
          },
        ),
        if (hasError) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(
            widget.errorText!,
            style: textTheme.labelSmall?.copyWith(
              color: AppSemanticColors.of(context).errorText,
            ),
          ),
        ],
      ],
    );
  }
}

/// What an open menu remembers about its place.
class _MenuSpot {
  /// The side of the trigger it opened on. Kept, so the menu never jumps to
  /// the other side while the keyboard moves or the list gets shorter.
  bool? above;

  /// Where the trigger was last seen. A list row that is only kept alive has
  /// no place on the screen.
  Rect anchor = Rect.zero;
}

/// The menu's surface, placed by [_MenuLayout].
class _MenuOverlay extends StatefulWidget {
  const _MenuOverlay({
    required this.info,
    required this.spot,
    required this.controller,
    required this.hiddenHeight,
    required this.child,
  });

  final RawMenuOverlayInfo info;
  final _MenuSpot spot;
  final MenuController controller;
  final double hiddenHeight;
  final Widget child;

  @override
  State<_MenuOverlay> createState() => _MenuOverlayState();
}

class _MenuOverlayState extends State<_MenuOverlay>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The keyboard's height comes from the view, not from MediaQuery: a Scaffold
  // that makes room for the keyboard hides it from everything in its body,
  // and a menu opened from there would not know it is covered.
  @override
  void didChangeMetrics() => setState(() {});

  /// The part of the overlay that nothing covers.
  Rect _freeArea(BuildContext context) {
    final view = View.of(context);
    final ratio = view.devicePixelRatio;
    final free = EdgeInsets.fromViewPadding(view.padding, ratio).deflateRect(
      EdgeInsets.fromViewPadding(
        view.viewInsets,
        ratio,
      ).deflateRect(Offset.zero & view.physicalSize / ratio),
    );
    // A banner above the pages moves the overlay down.
    final overlay = Overlay.of(context).context.findRenderObject();
    final origin = overlay is RenderBox && overlay.attached
        ? overlay.localToGlobal(Offset.zero)
        : Offset.zero;
    return free.shift(-origin).intersect(Offset.zero & widget.info.overlaySize);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.info.anchorRect.isEmpty) {
      widget.spot.anchor = widget.info.anchorRect;
    }
    final style = MenuTheme.of(context).style!;
    T? resolve<T>(WidgetStateProperty<T?>? property) => property?.resolve({});

    return CustomSingleChildLayout(
      delegate: _MenuLayout(
        anchor: widget.spot.anchor,
        free: _freeArea(context),
        spot: widget.spot,
        hiddenHeight: widget.hiddenHeight,
      ),
      child: TapRegion(
        groupId: widget.info.tapRegionGroupId,
        consumeOutsideTaps: true,
        onTapOutside: (_) => widget.controller.close(),
        child: FocusScope(
          skipTraversal: true,
          child: Actions(
            actions: {
              DismissIntent: DismissMenuAction(controller: widget.controller),
            },
            child: Material(
              color: resolve(style.backgroundColor),
              surfaceTintColor: resolve(style.surfaceTintColor),
              shadowColor: resolve(style.shadowColor),
              elevation: resolve(style.elevation) ?? 0,
              shape: resolve(style.shape),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Places the menu under its trigger, or above it when there is more room
/// there, and never outside [free]. When the keyboard opens, it pushes the
/// menu up in front of it, and the list gets shorter if the whole menu no
/// longer fits.
class _MenuLayout extends SingleChildLayoutDelegate {
  const _MenuLayout({
    required this.anchor,
    required this.free,
    required this.spot,
    required this.hiddenHeight,
  });

  final Rect anchor;
  final Rect free;
  final _MenuSpot spot;

  /// How much shorter the search has made the list. The menu keeps the place
  /// it has with the full list, so the search field stays still while typing.
  final double hiddenHeight;

  static const _gap = AppSpacing.xs;

  /// Room for the search field and one row, whatever else is on the screen.
  static const _minHeight = AppDimensions.controlHeightStandard * 2.5;

  double get _top => free.top + AppSpacing.sm;
  double get _bottom => math.max(free.bottom - AppSpacing.sm, _top);
  double get _maxHeight => math.max(_bottom - _top, _minHeight);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: constraints.maxWidth,
        maxHeight: math.min(_maxHeight, constraints.maxHeight),
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final height = math.min(childSize.height + hiddenHeight, _maxHeight);
    final below = _bottom - anchor.bottom - _gap;
    final above = anchor.top - _gap - _top;
    final opensAbove = spot.above ??= height > below && above > below;
    final wanted = opensAbove
        ? anchor.top - _gap - height
        : anchor.bottom + _gap;
    return Offset(
      math.max(0, math.min(anchor.left, size.width - childSize.width)),
      math.max(_top, math.min(wanted, _bottom - height)),
    );
  }

  @override
  bool shouldRelayout(_MenuLayout old) =>
      anchor != old.anchor ||
      free != old.free ||
      spot != old.spot ||
      hiddenHeight != old.hiddenHeight;
}

class _DropdownMenuContent<T> extends StatelessWidget {
  const _DropdownMenuContent({
    required this.width,
    required this.items,
    required this.selectedValue,
    required this.showSearch,
    required this.searchController,
    required this.onQueryChanged,
    required this.onSelected,
  });

  /// Null for a non-expanded [AppDropdownField] — the menu then hugs its
  /// own content width instead of matching the trigger (whose own width
  /// is itself just hugging its content in that mode, so there's nothing
  /// meaningful to match). Compact dropdowns are always short lists, so
  /// this path also skips the scrolling ListView machinery entirely.
  final double? width;
  final List<AppDropdownItem<T>> items;
  final T? selectedValue;
  final bool showSearch;
  final TextEditingController searchController;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<AppDropdownItem<T>?> onSelected;

  /// At most 6 rows visible before scrolling — enough to see a handful of
  /// options at a glance without letting a long list (Ghana has dozens of
  /// assemblies) push the menu off-screen.
  static const _maxVisibleRows = 6;

  /// "No matches" takes one row.
  static double listHeight(int itemCount) {
    final visibleRows = itemCount.clamp(1, _maxVisibleRows);
    return visibleRows * AppDimensions.controlHeightStandard +
        AppSpacing.xs * 2;
  }

  Widget _row(
    BuildContext context,
    AppDropdownItem<T> item,
    TextTheme textTheme,
    ColorScheme colorScheme,
  ) {
    final selected = item.value == selectedValue;
    return InkWell(
      onTap: () => onSelected(item),
      child: Container(
        alignment: Alignment.centerLeft,
        height: width == null ? AppDimensions.controlHeightStandard : null,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        color: selected ? AppMenuTheme.selectedFill : null,
        child: Row(
          children: [
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyLarge?.copyWith(
                  color: selected
                      ? AppSemanticColors.of(context).actionText
                      : colorScheme.onSurface,
                  fontWeight: selected ? AppFontWeight.semiBold : null,
                ),
              ),
            ),
            if (selected) ...[
              const SizedBox(width: AppSpacing.sm),
              Icon(
                AppIcons.check,
                size: AppIconSize.md,
                color: AppSemanticColors.of(context).actionText,
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;

    final Widget itemsRegion;
    if (items.isEmpty) {
      itemsRegion = Container(
        height: listHeight(0),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        child: Text(
          'No matches',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    } else if (width != null) {
      // As tall as its rows; the Flexible below shortens it when the menu has
      // less room than that.
      itemsRegion = SizedBox(
        height: listHeight(items.length),
        child: ListView.builder(
          // Not primary — this nested list must not fight the ambient
          // PrimaryScrollController the host screen's own scroll view is
          // attached to ("PrimaryScrollController is attached to more
          // than one ScrollPosition").
          primary: false,
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          itemExtent: AppDimensions.controlHeightStandard,
          itemCount: items.length,
          itemBuilder: (context, index) =>
              _row(context, items[index], textTheme, colorScheme),
        ),
      );
    } else {
      // Non-expanded (compact/hug-content) mode: always a short list by
      // design, so a plain Column instead of a scrolling ListView — a
      // ListView's viewport can't report a sensible intrinsic width, which
      // this mode relies on (see AppDropdownField's own width handling).
      itemsRegion = SingleChildScrollView(
        primary: false,
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final item in items)
              _row(context, item, textTheme, colorScheme),
          ],
        ),
      );
    }

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSearch)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: TextField(
              controller: searchController,
              autofocus: true,
              onChanged: onQueryChanged,
              style: textTheme.bodyMedium,
              decoration: InputDecoration(
                isDense: true,
                hintText: 'Search…',
                prefixIcon: const Icon(AppIcons.search, size: AppIconSize.sm),
                filled: true,
                fillColor: colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: AppComponentRadius.inputField,
                  borderSide: BorderSide.none,
                ),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.sm,
                ),
              ),
            ),
          ),
        Flexible(child: itemsRegion),
      ],
    );

    // _MenuOverlay draws the fill, border and shadow (AppMenuTheme).
    return Material(
      type: MaterialType.transparency,
      borderRadius: AppComponentRadius.inputField,
      clipBehavior: Clip.antiAlias,
      child: width != null
          ? SizedBox(width: width, child: content)
          : IntrinsicWidth(child: content),
    );
  }
}
