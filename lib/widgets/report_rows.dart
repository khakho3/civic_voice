import 'dart:io';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../core/widgets/ghana_refresh_indicator.dart';
import '../models/report_status.dart';
import '../services/app_haptics.dart';
import 'app_state_message.dart';
import 'civic_filter_chip.dart';
import 'compact_records.dart';
import 'contact_actions.dart';
import 'evidence_image_viewer.dart';
import 'focused_search.dart';
import 'list_detail_layout.dart';
import 'role_sidebar.dart';
import 'search_filter_list.dart';
import 'status_badge.dart';

/// One report as a list row, the same for every role (Figma 58:606, 49:123,
/// 59:1438, 63:580). What isn't recorded is left out.
@immutable
class ReportRowData {
  const ReportRowData({
    required this.id,
    required this.title,
    required this.statusLabel,
    required this.statusColor,
    this.place,
    this.when,
    this.photo,
    this.overdue = false,
    this.icon = AppIcons.report,
    this.progress,
    this.reference,
  });

  ReportRowData.of(
    ReportStatus status, {
    required String id,
    required String title,
    String? place,
    String? when,
    String? photo,
    bool overdue = false,
  }) : this(
         id: id,
         title: title,
         statusLabel: status.label,
         statusColor: status.color,
         place: place,
         when: when,
         photo: photo,
         overdue: overdue,
         icon: status.icon,
       );

  final String id;
  final String title;
  final String statusLabel;
  final Color statusColor;
  final String? place;

  /// The one time that matters on this list, e.g. "10:42" or "due 24 Dec".
  final String? when;

  /// A web address or a file on this phone.
  final String? photo;
  final bool overdue;

  /// The stage, drawn when there is no photo.
  final IconData icon;

  /// How far the report has come, in percent, and its number: a second line
  /// on My Reports only. On the other lists the reference stays on the report
  /// itself, and search finds it.
  final int? progress;
  final String? reference;

  String get line => [?place, ?when].join(' · ');
}

/// Tile, title over place and time, status. Tapping opens the report.
class ReportRow extends StatelessWidget {
  const ReportRow({
    super.key,
    required this.row,
    required this.onTap,
    this.selected,
  });

  final ReportRowData row;
  final VoidCallback? onTap;

  /// Null where rows can't stay picked, as on a phone.
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // Large text leaves no room for a status beside the title.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    final status = ReportStatusPill(
      label: row.statusLabel,
      color: row.statusColor,
      maxLines: 2,
    );
    final when = row.when == null
        ? null
        : Text(
            row.when!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: row.overdue
                ? muted?.copyWith(
                    color: AppSemanticColors.of(context).errorText,
                    fontWeight: AppFontWeight.semiBold,
                  )
                : muted,
          );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: theme.colorScheme.surface,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.allMd,
          side: selected ?? false
              ? BorderSide(color: theme.colorScheme.primary, width: 2)
              : BorderSide(color: theme.colorScheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.sm + AppSpacing.xs),
            child: LayoutBuilder(
              builder: (context, constraints) => _withProgress(
                context,
                Row(
                  children: [
                    _ReportTile(photo: row.photo, icon: row.icon),
                    const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            row.title,
                            maxLines: large ? 3 : 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                          if (large) ...[
                            if (row.place != null)
                              Text(row.place!, maxLines: 2, style: muted),
                            ?when,
                            const SizedBox(height: AppSpacing.xs),
                            status,
                          ] else if (row.line.isNotEmpty)
                            // The place gives way first, so the time stays
                            // readable on a narrow phone.
                            CustomMultiChildLayout(
                              delegate: _PlaceAndTime(
                                height:
                                    MediaQuery.textScalerOf(
                                      context,
                                    ).scale(muted?.fontSize ?? 12) *
                                    (muted?.height ?? 1.5),
                                minPlace: AppSpacing.xl,
                              ),
                              children: [
                                if (row.place != null)
                                  LayoutId(
                                    id: _PlaceAndTimeSlot.place,
                                    child: Text(
                                      row.place!,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: muted,
                                    ),
                                  ),
                                if (row.place != null && when != null)
                                  LayoutId(
                                    id: _PlaceAndTimeSlot.dot,
                                    child: Text(
                                      '·',
                                      maxLines: 1,
                                      overflow: TextOverflow.clip,
                                      textAlign: TextAlign.center,
                                      style: muted,
                                    ),
                                  ),
                                if (when != null)
                                  LayoutId(
                                    id: _PlaceAndTimeSlot.when,
                                    child: when,
                                  ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    if (!large) ...[
                      const SizedBox(width: AppSpacing.sm),
                      // A long status wraps before it pushes the title out.
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: constraints.maxWidth * 0.45,
                        ),
                        child: status,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _withProgress(BuildContext context, Widget child) {
    if (row.progress == null && row.reference == null) return child;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        if (row.progress != null) ...[
          const SizedBox(height: AppSpacing.sm + AppSpacing.xs),
          LinearProgressIndicator(
            value: row.progress! / 100,
            minHeight: 5,
            borderRadius: AppRadius.allXs,
            color: AppColors.primary,
            backgroundColor: theme.colorScheme.outlineVariant.withValues(
              alpha: 0.32,
            ),
            semanticsLabel: '${row.statusLabel} progress',
          ),
        ],
        if (row.reference != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            row.reference!,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

enum _PlaceAndTimeSlot { place, dot, when }

class _PlaceAndTime extends MultiChildLayoutDelegate {
  _PlaceAndTime({required this.height, required this.minPlace});

  final double height;
  final double minPlace;

  static const double dotWidth = AppSpacing.sm + AppSpacing.xs;

  @override
  Size getSize(BoxConstraints constraints) =>
      Size(constraints.maxWidth, height.ceilToDouble());

  @override
  void performLayout(Size size) {
    var when = Size.zero;
    if (hasChild(_PlaceAndTimeSlot.when)) {
      when = layoutChild(
        _PlaceAndTimeSlot.when,
        BoxConstraints(maxWidth: size.width),
      );
    }
    var x = 0.0;
    if (hasChild(_PlaceAndTimeSlot.place)) {
      final hasDot = hasChild(_PlaceAndTimeSlot.dot);
      var room = size.width - when.width - (hasDot ? dotWidth : 0);
      final shown = room >= minPlace;
      if (!shown) room = 0;
      final place = layoutChild(
        _PlaceAndTimeSlot.place,
        BoxConstraints(maxWidth: room),
      );
      positionChild(_PlaceAndTimeSlot.place, Offset.zero);
      x = place.width;
      if (hasDot) {
        layoutChild(
          _PlaceAndTimeSlot.dot,
          BoxConstraints.tightFor(width: shown ? dotWidth : 0),
        );
        positionChild(_PlaceAndTimeSlot.dot, Offset(x, 0));
        if (shown) x += dotWidth;
      }
    }
    if (hasChild(_PlaceAndTimeSlot.when)) {
      positionChild(_PlaceAndTimeSlot.when, Offset(x, 0));
    }
  }

  @override
  bool shouldRelayout(_PlaceAndTime oldDelegate) =>
      height != oldDelegate.height || minPlace != oldDelegate.minPlace;
}

/// The quiet gold behind initials, sample photos and notices.
Color paleGold(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  return Color.alphaBlend(
    scheme.primary.withValues(alpha: 0.18),
    scheme.surface,
  );
}

/// The first photo, or the icon of the report's stage on pale gold.
class _ReportTile extends StatelessWidget {
  const _ReportTile({required this.icon, this.photo});

  final IconData icon;
  final String? photo;

  static const double _size = 44;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final empty = ColoredBox(
      color: paleGold(context),
      child: Center(
        child: Icon(icon, size: AppIconSize.md, color: semantic.actionText),
      ),
    );
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: AppRadius.allSm,
        child: SizedBox.square(
          dimension: _size,
          child: photo == null
              ? empty
              : ReportPhoto(photo!, size: _size, missing: empty),
        ),
      ),
    );
  }
}

/// A photo from the web or this phone, decoded near the size it is drawn at.
class ReportPhoto extends StatelessWidget {
  const ReportPhoto(
    this.path, {
    super.key,
    required this.size,
    this.missing,
    this.frame,
  });

  final String path;
  final double size;

  /// Drawn when the photo can't be read.
  final Widget? missing;

  /// Wraps the photo, but not [missing].
  final Widget Function(Widget image)? frame;

  @override
  Widget build(BuildContext context) {
    Widget framed(BuildContext _, Widget image, int? _, bool _) =>
        frame?.call(image) ?? image;
    final width = (size * MediaQuery.devicePixelRatioOf(context) * 2).round();
    Widget error(BuildContext context, Object _, StackTrace? _) =>
        missing ??
        Center(
          child: Icon(
            AppIcons.imageUnavailable,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        );
    return path.startsWith('http')
        ? Image.network(
            path,
            fit: BoxFit.cover,
            cacheWidth: width,
            frameBuilder: framed,
            errorBuilder: error,
          )
        : Image.file(
            File(path),
            fit: BoxFit.cover,
            cacheWidth: width,
            frameBuilder: framed,
            errorBuilder: error,
          );
  }
}

/// A chip over a list. [count] sits in the chip, so no tiles repeat it.
@immutable
class ReportFilter<T> {
  const ReportFilter(this.value, this.label, [this.count]);

  final T value;
  final String label;
  final int? count;
}

/// A list of reports with its search and chips. Phones open a report as its
/// own page. Wide screens keep the list on the left and read the picked
/// report, or the first one, on the right.
class ReportBrowser<T> extends StatefulWidget {
  const ReportBrowser({
    super.key,
    required this.screenKey,
    required this.searchLabel,
    required this.query,
    required this.onQueryChanged,
    required this.filters,
    required this.filter,
    required this.onFilterChanged,
    required this.rows,
    required this.noMatches,
    required this.onClear,
    required this.onOpen,
    required this.detailBuilder,
    required this.rowKey,
    required this.paneKey,
    required this.chrome,
    this.onRefresh,
    this.extra = const [],
    this.summary,
    this.notice,
    this.footer,
    this.enabled = true,
  });

  final String screenKey;
  final String searchLabel;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final List<ReportFilter<T>> filters;
  final T filter;
  final ValueChanged<T> onFilterChanged;

  /// The rows for a search, under the chosen filter.
  final List<ReportRowData> Function(String query) rows;

  /// Said when a search or a chip has no hits, e.g. "No matching tasks".
  final String noMatches;
  final VoidCallback onClear;

  /// Opens a report as its own page, on phones.
  final ValueChanged<String>? onOpen;

  /// The pane for a report. It scrolls itself inside the given padding.
  final Widget Function(String id, EdgeInsets padding) detailBuilder;

  /// Prefixes for the row and pane keys, followed by the report's id.
  final String rowKey;
  final String paneKey;

  /// Room taken by the page's header and bottom bar, which this runs under.
  final EdgeInsets chrome;
  final Future<void> Function()? onRefresh;

  /// More chips after the filters, such as sorting or a region.
  final List<Widget> extra;

  /// Above the search, such as totals.
  final Widget? summary;
  final Widget? notice;
  final Widget? footer;
  final bool enabled;

  static const double splitWidth = ListDetailLayout.breakpoint;

  @override
  State<ReportBrowser<T>> createState() => _ReportBrowserState<T>();
}

class _ReportBrowserState<T> extends State<ReportBrowser<T>> {
  String? _picked;

  void _pick(String id) {
    // A search result can be outside the search the list still shows.
    if (!widget.rows(widget.query).any((row) => row.id == id)) {
      widget.onQueryChanged('');
    }
    setState(() => _picked = id);
  }

  Widget _chips({required bool wrap}) {
    final chips = [
      for (final filter in widget.filters)
        CivicFilterChip(
          label: filter.count == null
              ? filter.label
              : '${filter.label} ${filter.count}',
          selected: filter.value == widget.filter,
          onTap: !widget.enabled
              ? null
              : () {
                  if (filter.value == widget.filter) return;
                  AppHaptics.activate();
                  widget.onFilterChanged(filter.value);
                },
        ),
      ...widget.extra,
    ];
    if (wrap) {
      return Wrap(spacing: AppSpacing.sm, children: chips);
    }
    return SizedBox(
      height: AppDimensions.controlHeightStandard,
      child: ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: chips.length,
          separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
          itemBuilder: (_, index) => Center(child: chips[index]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _build(context, constraints.maxWidth >= ReportBrowser.splitWidth),
  );

  Widget _build(BuildContext context, bool wide) {
    final chrome = widget.chrome;
    final rows = widget.rows(widget.query);
    final shown = !wide || rows.isEmpty
        ? null
        : rows.where((row) => row.id == _picked).firstOrNull ?? rows.first;
    final open = !widget.enabled
        ? null
        : wide
        ? _pick
        : widget.onOpen;
    Widget list = Padding(
      padding: EdgeInsets.only(top: chrome.top),
      child: SearchFilterList.builder(
        headerBuilder: (compact) => SearchFilterHeader(
          screenKey: widget.screenKey,
          hintText: widget.searchLabel,
          query: widget.query,
          onQueryChanged: widget.onQueryChanged,
          enabled: widget.enabled,
          compact: compact,
          intro: widget.summary,
          results: (term) => [
            for (final row in widget.rows(term))
              FocusedSearchResult(
                title: row.title,
                subtitle: [row.line, row.statusLabel].join(' · '),
                onSelected: open == null ? null : () => open(row.id),
              ),
          ],
          filters: _chips(wrap: wide && !compact),
        ),
        child: CustomScrollView(
          // Stays draggable when a short list fits the screen, or the pull to
          // refresh and the hidden search could not be reached.
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                chrome.bottom + AppSpacing.xl,
              ),
              sliver: SliverMainAxisGroup(
                slivers: [
                  if (widget.notice != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: widget.notice,
                      ),
                    ),
                  if (rows.isEmpty)
                    SliverToBoxAdapter(
                      child: AppStateMessage(
                        icon: AppIcons.noFilterMatch,
                        title: widget.noMatches,
                        primaryActionLabel: 'Clear filters',
                        onPrimaryAction: widget.onClear,
                      ),
                    )
                  else
                    SliverList.separated(
                      itemCount: rows.length,
                      separatorBuilder: (_, _) =>
                          const SizedBox(height: AppSpacing.sm),
                      itemBuilder: (_, index) => ReportRow(
                        key: ValueKey('${widget.rowKey}${rows[index].id}'),
                        row: rows[index],
                        selected: shown == null
                            ? null
                            : rows[index].id == shown.id,
                        onTap: open == null ? null : () => open(rows[index].id),
                      ),
                    ),
                  if (widget.footer != null)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.md),
                        child: widget.footer,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (widget.onRefresh != null) {
      list = GhanaRefreshIndicator(
        onRefresh: widget.onRefresh!,
        // The page's header paints on top of this content.
        topOffset: chrome.top,
        child: list,
      );
    }
    if (!wide) return list;
    return ListDetailLayout(
      topInset: chrome.top,
      list: list,
      detail: shown == null
          ? const SizedBox.shrink()
          : KeyedSubtree(
              key: ValueKey('${widget.paneKey}${shown.id}'),
              child: widget.detailBuilder(
                shown.id,
                EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  chrome.top + WideContent.topOf(context),
                  AppSpacing.md,
                  chrome.bottom + AppSpacing.xl,
                ),
              ),
            ),
    );
  }
}

/// A list with nothing in it yet. Pulling still refreshes it.
class ReportListMessage extends StatelessWidget {
  const ReportListMessage({
    super.key,
    required this.message,
    required this.chrome,
    this.onRefresh,
  });

  final Widget message;
  final EdgeInsets chrome;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final page = LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: chrome,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (constraints.maxHeight - chrome.vertical).clamp(
              0,
              double.infinity,
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: message,
            ),
          ),
        ),
      ),
    );
    return onRefresh == null
        ? page
        : GhanaRefreshIndicator(
            onRefresh: onRefresh!,
            topOffset: chrome.top,
            child: page,
          );
  }
}

class ReportOfflineNotice extends StatelessWidget {
  const ReportOfflineNotice({super.key});

  @override
  Widget build(BuildContext context) => const CompactNotice(
    text: 'No internet connection. Showing saved reports.',
    icon: AppIcons.offline,
  );
}

/// The cards beside a list: what the report says, who sent it, what to do.
class ReportPane extends StatelessWidget {
  const ReportPane({
    super.key,
    required this.padding,
    required this.children,
    this.actions = const [],
  });

  final EdgeInsets padding;
  final List<Widget> children;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const SizedBox(height: AppSpacing.md),
          child,
        ],
        if (actions.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: AppSpacing.sm + AppSpacing.xs,
            runSpacing: AppSpacing.sm,
            children: actions,
          ),
        ],
      ],
    ),
  );
}

/// A card with a small icon heading (Figma 58:820).
class PaneCard extends StatelessWidget {
  const PaneCard({
    super.key,
    required this.icon,
    required this.title,
    required this.children,
    this.trailing,
    this.info,
    this.infoItems = const [],
  });

  final IconData icon;
  final String title;
  final List<Widget> children;
  final Widget? trailing;

  /// Longer explanation, one tap away beside the heading.
  final String? info;
  final List<String> infoItems;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: AppIconSize.md,
                color: AppSemanticColors.of(context).actionText,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    if (info != null)
                      CompactInfo(
                        title: title,
                        message: info!,
                        items: infoItems,
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.sm),
                trailing!,
              ],
            ],
          ),
          for (final child in children) ...[
            const SizedBox(height: AppSpacing.sm),
            child,
          ],
        ],
      ),
    );
  }
}

/// The strong first line of a [PaneCard].
class PaneLead extends StatelessWidget {
  const PaneLead(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: Theme.of(context).textTheme.labelLarge?.copyWith(color: color),
  );
}

/// A quiet line of facts, joined with dots. Gaps are left out.
class PaneFacts extends StatelessWidget {
  const PaneFacts(this.facts, {super.key});

  final List<String?> facts;

  @override
  Widget build(BuildContext context) => Text(
    facts.nonNulls.where((fact) => fact.isNotEmpty).join(' · '),
    style: Theme.of(context).textTheme.bodySmall?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    ),
  );
}

/// Title, status and what the reporter wrote.
class ReportSummaryCard extends StatelessWidget {
  const ReportSummaryCard({
    super.key,
    required this.title,
    required this.description,
    required this.statusLabel,
    required this.statusColor,
    required this.facts,
  });

  final String title;
  final String? description;
  final String statusLabel;
  final Color statusColor;
  final List<String?> facts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PaneCard(
      icon: AppIcons.report,
      title: 'Report details',
      trailing: ReportStatusPill(label: statusLabel, color: statusColor),
      children: [
        Semantics(
          header: true,
          child: Text(title, style: theme.textTheme.headlineSmall),
        ),
        if (description?.trim().isNotEmpty ?? false)
          Text(description!.trim(), style: theme.textTheme.bodyMedium),
        if (facts.any((fact) => fact?.isNotEmpty ?? false)) PaneFacts(facts),
      ],
    );
  }
}

/// Small photos in one line. Tapping one opens it full screen.
class PanePhotos extends StatelessWidget {
  const PanePhotos({super.key, required this.photos});

  final List<String> photos;

  static const double _size = 88;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _size,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: photos.length,
      separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
      itemBuilder: (context, index) => Semantics(
        button: true,
        label: 'Photo ${index + 1} of ${photos.length}',
        child: Material(
          clipBehavior: Clip.antiAlias,
          color: Theme.of(context).colorScheme.surfaceContainer,
          borderRadius: AppRadius.allSm,
          child: InkWell(
            onTap: () => EvidenceImageViewer.openGallery(
              context,
              photos,
              initialIndex: index,
            ),
            child: SizedBox.square(
              dimension: _size,
              child: ReportPhoto(photos[index], size: _size),
            ),
          ),
        ),
      ),
    ),
  );
}

/// A person with their initials (Figma 58:820).
class PanePerson extends StatelessWidget {
  const PanePerson({
    super.key,
    required this.name,
    this.lines = const [],
    this.phone,
  });

  final String name;
  final List<String?> lines;

  /// Adds message and call buttons when there is a number.
  final String? phone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final initials = name
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    return Row(
      children: [
        ExcludeSemantics(
          child: CircleAvatar(
            radius: 22,
            backgroundColor: paleGold(context),
            child: Text(
              initials,
              textScaler: TextScaler.noScaling,
              style: theme.textTheme.labelLarge?.copyWith(
                color: semantic.actionText,
              ),
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name, style: theme.textTheme.titleMedium),
              for (final line in lines.nonNulls)
                Text(
                  line,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        ContactActions(name: name, phone: phone),
      ],
    );
  }
}
