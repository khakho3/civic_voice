import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/focused_search.dart';
import '../../../widgets/search_filter_list.dart';
import '../models/admin_audit.dart';
import '../models/admin_system_activity_data.dart';
import '../services/admin_activity_feed.dart';
import '../services/admin_activity_repository.dart';
import '../services/admin_read_failure.dart';
import '../services/admin_session.dart';
import '../services/admin_system_activity_directory.dart';
import '../widgets/activity_filter_sheet.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/audit_event_tags.dart';
import 'admin_activity_detail_screen.dart';

/// ADM-006 System Activity: the audit history (Figma 5:3 and 8:137).
///
/// One event is one row. The recorded sentence, IDs and context live on
/// [AdminActivityDetailScreen]; longer explanations sit under the info icon.
/// Filters, counts and pages all come from the server through
/// [AdminActivityFeed]. An assembly Admin sees only their own jurisdiction,
/// which the server enforces, and never the national health strip.
///
/// Web's AdminSystemActivityPage uses the same wording and order.
class AdminSystemActivityScreen extends StatefulWidget {
  const AdminSystemActivityScreen({
    super.key,
    this.onNavigateToDashboard,
    this.onNavigateToUsers,
    this.onNavigateToRoles,
    this.onNavigateToSettings,
    this.onNavigateToMaintenanceTeams,
    this.onOpenProfile,
    this.onNotificationsTap,
    this.repository,
    this.healthDirectory,
  });

  /// Wired by the app shell so the bottom nav can switch tabs.
  final VoidCallback? onNavigateToDashboard;
  final VoidCallback? onNavigateToUsers;

  /// Opens ADM-004 Role Management via [AdminScaffold]'s drawer.
  final VoidCallback? onNavigateToRoles;
  final VoidCallback? onNavigateToSettings;
  final VoidCallback? onNavigateToMaintenanceTeams;

  /// Forwarded to [AdminScaffold]'s drawer.
  final VoidCallback? onOpenProfile;
  final VoidCallback? onNotificationsTap;
  final AdminActivityRepository? repository;
  final AdminSystemActivityDirectory? healthDirectory;

  /// Content at least this wide shows the desktop toolbar and table.
  static const double tableWidth = 760;

  @override
  State<AdminSystemActivityScreen> createState() =>
      _AdminSystemActivityScreenState();
}

class _AdminSystemActivityScreenState extends State<AdminSystemActivityScreen> {
  late final AdminActivityRepository _repo =
      widget.repository ?? AdminActivityRepository();
  late final AdminActivityFeed _feed = AdminActivityFeed(_repo);
  late final AdminSystemActivityDirectory _health =
      widget.healthDirectory ?? AdminSystemActivityDirectory.instance;
  final _scroll = ScrollController();
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    if (_repo.owner() != null) unawaited(_health.refreshHealth());
  }

  @override
  void dispose() {
    _feed.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _refresh() =>
      Future.wait([_feed.refresh(), _health.refreshHealth()]);

  Future<void> _open(AuditEvent event) async {
    if (_opening || _repo.owner() == null) return;
    _opening = true;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: RouteSettings(
          name: AdminActivityDetailScreen.routeName,
          arguments: AuditDetailArguments(event.id),
        ),
        builder: (_) => AdminActivityDetailScreen(
          id: event.id,
          repository: _repo,
          fromActivity: true,
        ),
      ),
    );
    _opening = false;
  }

  void _openFilters() => unawaited(showActivityFilterSheet(context, _feed));

  @override
  Widget build(BuildContext context) => AdminScaffold(
    selectedTab: AdminTab.activity,
    onNotificationsTap: widget.onNotificationsTap,
    onTabSelected: (tab) {
      if (tab == AdminTab.dashboard) widget.onNavigateToDashboard?.call();
      if (tab == AdminTab.users) widget.onNavigateToUsers?.call();
      if (tab == AdminTab.maintenance) {
        widget.onNavigateToMaintenanceTeams?.call();
      }
      if (tab == AdminTab.settings) widget.onNavigateToSettings?.call();
    },
    onOpenRoleManagement: widget.onNavigateToRoles,
    onOpenMaintenanceTeams: widget.onNavigateToMaintenanceTeams,
    onOpenProfile: widget.onOpenProfile,
    body: ListenableBuilder(
      listenable: _feed,
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) => _body(
          context,
          constraints.maxWidth >= AdminSystemActivityScreen.tableWidth,
        ),
      ),
    ),
  );

  Widget _body(BuildContext context, bool wide) {
    final inset = AdminScaffold.contentPadding(context);
    if (_feed.denied) {
      return ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          inset.top + AppSpacing.md,
          AppSpacing.md,
          inset.bottom,
        ),
        children: const [
          AppStateMessage(
            icon: AppIcons.permissionDenied,
            badgeColor: AppColors.error,
            title: 'Administrative access required',
            message:
                'Sign in with an active administrator account to view audit activity.',
          ),
        ],
      );
    }
    // The shared pull to refresh owns the whole body, including the search
    // and filters, and shows its feedback just below the app bar.
    return GhanaRefreshIndicator(
      topOffset: inset.top,
      onRefresh: _refresh,
      child: Column(
        children: [
          SizedBox(height: inset.top),
          Expanded(
            child: SearchFilterList.builder(
              headerBuilder: (compact) => _header(context, wide, compact),
              child: ListView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  0,
                  AppSpacing.md,
                  inset.bottom + AppSpacing.xl,
                ),
                children: _content(context, wide),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header(BuildContext context, bool wide, bool compact) =>
      SearchFilterHeader(
        screenKey: 'admin-activity',
        hintText: 'Search title or actor',
        query: _feed.search,
        compact: compact,
        onQueryChanged: _feed.setSearch,
        results: (term) => [
          for (final event in _feed.events)
            if ('${event.item.title} ${event.item.description} '
                    '${event.actor ?? ''} ${event.item.tag}'
                .toLowerCase()
                .contains(term.toLowerCase()))
              FocusedSearchResult(
                title: event.item.title,
                subtitle: [
                  formatCivicMoment(event.item.timestamp),
                  ?event.actor,
                ].join(' · '),
                onSelected: () => _open(event),
              ),
        ],
        intro: AdminSession.instance.isSuperAdmin
            ? _HealthStrip(directory: _health, wide: wide)
            : null,
        trailing: wide && !compact
            ? _toolbar()
            : FilterCountButton(
                count: _feed.sheetFilterCount,
                compact: compact,
                onPressed: _openFilters,
              ),
        filters: wide
            ? Row(
                children: [
                  Expanded(
                    child: UnderlineTabs<String>(
                      options: auditCategories,
                      selected: _feed.value('category'),
                      onSelected: (value) => _feed.setValue('category', value),
                    ),
                  ),
                  if (!compact && _feed.page != null)
                    IntrinsicWidth(child: _Counts(feed: _feed)),
                ],
              )
            : SizedBox(
                height: AppDimensions.controlHeightStandard,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: auditCategories.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(width: AppSpacing.xs),
                  itemBuilder: (context, index) {
                    final category = auditCategories.entries.elementAt(index);
                    return CivicFilterChip(
                      label: category.value,
                      showCheckmark: false,
                      selected: _feed.value('category') == category.key,
                      onTap: () => _feed.setValue('category', category.key),
                    );
                  },
                ),
              ),
      );

  Widget _toolbar() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ToolbarMenu<Object>(
        key: const ValueKey('activity-time-menu'),
        label: 'Time',
        value: _feed.customDates ? 'custom' : _feed.range,
        options: {
          for (final range in ActivityTimeRange.values)
            range: range.appliedLabel,
          'custom': 'Custom',
        },
        onSelected: (value) {
          if (value is ActivityTimeRange) {
            _feed.setRange(value);
          } else {
            _feed.chooseCustom();
            _openFilters();
          }
        },
      ),
      const SizedBox(width: AppSpacing.sm),
      ToolbarMenu<String>(
        label: 'Outcome',
        value: _feed.value('outcome'),
        options: const {'': 'Any', ...auditOutcomes},
        onSelected: (value) => _feed.setValue('outcome', value),
      ),
      const SizedBox(width: AppSpacing.sm),
      ToolbarMenu<String>(
        label: 'Severity',
        value: _feed.value('severity'),
        options: const {'': 'Any', ...auditSeverities},
        onSelected: (value) => _feed.setValue('severity', value),
      ),
      const SizedBox(width: AppSpacing.sm),
      FilterCountButton(
        label: 'More filters',
        count: [
          for (final key in ['actorId', 'action', 'subjectId'])
            if (_feed.value(key).isNotEmpty) key,
        ].length,
        onPressed: _openFilters,
      ),
    ],
  );

  List<Widget> _content(BuildContext context, bool wide) {
    final page = _feed.page;
    final events = _feed.events;
    // Optional lines above the rows keep their place in the list when absent,
    // so a failed refresh never rebuilds the rows below them.
    const none = SizedBox.shrink();
    return [
      _feed.inputError == null
          ? none
          : Text(
              _feed.inputError!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: AppSemanticColors.of(context).errorText,
              ),
            ),
      !wide || _hasSheetOnlyFilter ? _AppliedFilters(feed: _feed) : none,
      if (_feed.loading && page == null)
        const GhanaLoadingIndicator(label: 'Loading activity'),
      if (_feed.failed && page == null)
        AppStateMessage(
          icon: AppIcons.warning,
          badgeColor: AppColors.error,
          title: adminServiceOffline(_feed.failure)
              ? 'Cannot reach CivicVoice'
              : 'Unable to load activity',
          message: 'Check your connection and try again.',
          primaryActionLabel: 'Retry',
          onPrimaryAction: _feed.retry,
        ),
      if (page != null) ...[
        _feed.failed
            ? _Notice(
                text: 'Could not refresh. Showing the last loaded events.',
                action: 'Retry',
                onAction: _feed.retry,
              )
            : none,
        page.collectionEnabled
            ? none
            : const _Notice(
                text: 'Audit collection is off',
                info:
                    'Existing history stays. Ordinary new events are not being recorded.',
              ),
        if (!wide) _Counts(feed: _feed),
        if (events.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: AppStateMessage(
              icon: AppIcons.noFilterMatch,
              title: _feed.anyFilter
                  ? 'No matching activity'
                  : 'No activity yet',
              message: _feed.anyFilter
                  ? 'Try another search or clear the filters.'
                  : 'New events show here.',
              primaryActionLabel: _feed.anyFilter ? 'Clear all' : null,
              onPrimaryAction: _feed.anyFilter ? _feed.clearAll : null,
            ),
          )
        else if (wide)
          _EventTable(events: events, onOpen: _open)
        else
          for (final day in _byDay(events).entries) ...[
            CompactGroupHeading(day.key),
            CompactGroup(
              children: [
                for (final event in day.value)
                  CompactRecordRow(
                    key: ValueKey('audit-event-${event.id}'),
                    tone: auditTone(event.item.severity),
                    title: event.item.title,
                    time: formatCivicClock(event.item.timestamp),
                    meta: [
                      ?event.actor,
                      ?(event.assemblyLabel ?? event.regionLabel),
                    ].join(' · '),
                    tags: auditEventTags(event),
                    onTap: () => _open(event),
                  ),
              ],
            ),
          ],
        if (_feed.moreFailed)
          _Notice(
            text: 'Could not load more events.',
            action: 'Retry',
            onAction: _feed.loadMore,
          )
        else if (_feed.hasMore)
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.md),
            child: Center(
              child: PressScale(
                child: OutlinedButton(
                  onPressed: _feed.loadingMore || _feed.loading
                      ? null
                      : _feed.loadMore,
                  child: Text(
                    _feed.loadingMore ? 'Loading…' : 'Load more events',
                  ),
                ),
              ),
            ),
          ),
      ],
    ];
  }

  /// Desktop shows Time, Outcome and Severity in the toolbar, so chips there
  /// are only for what the toolbar can't show.
  bool get _hasSheetOnlyFilter =>
      _feed.customDates ||
      [
        'actorId',
        'action',
        'subjectId',
      ].any((key) => _feed.value(key).isNotEmpty);

  static Map<String, List<AuditEvent>> _byDay(List<AuditEvent> events) {
    final days = <String, List<AuditEvent>>{};
    for (final event in events) {
      (days[formatCivicDay(event.item.timestamp)] ??= []).add(event);
    }
    return days;
  }
}

/// API, database and uptime on one line. Super Admin only.
class _HealthStrip extends StatelessWidget {
  const _HealthStrip({required this.directory, required this.wide});

  final AdminSystemActivityDirectory directory;
  final bool wide;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([directory.health, directory.healthFailure]),
    builder: (context, _) {
      final stats = directory.health.value;
      if (stats == null && directory.healthFailure.value != null) {
        return _Notice(
          text: 'Health check failed',
          action: 'Retry',
          onAction: directory.refreshHealth,
        );
      }
      final healthy = stats?.apiOnline ?? false;
      final items = [
        _HealthItem(
          label: 'API',
          value: stats == null
              ? '…'
              : healthy
              ? 'Healthy'
              : 'Down',
          tone: stats == null
              ? null
              : healthy
              ? CompactTone.success
              : CompactTone.error,
          inline: wide,
        ),
        _HealthItem(
          label: 'DB latency',
          value: stats == null
              ? '…'
              : stats.databaseOnline
              ? '${stats.dbLatencyMs} ms'
              : 'Down',
          tone: stats == null || stats.databaseOnline
              ? null
              : CompactTone.error,
          inline: wide,
        ),
        _HealthItem(
          label: 'Uptime',
          value: stats?.uptimeLabel ?? '…',
          inline: wide,
        ),
      ];
      return Align(
        alignment: wide ? Alignment.centerRight : Alignment.center,
        child: CompactCard(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm + AppSpacing.xs,
          ),
          child: Semantics(
            container: true,
            label: 'System health',
            child: wide
                ? Wrap(spacing: AppSpacing.lg, children: items)
                : Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: AppSpacing.md,
                    runSpacing: AppSpacing.sm,
                    children: [
                      for (final item in items) item,
                      // Fills the first line, so the three spread across it.
                      const SizedBox(width: double.infinity),
                    ],
                  ),
          ),
        ),
      );
    },
  );
}

class _HealthItem extends StatelessWidget {
  const _HealthItem({
    required this.label,
    required this.value,
    required this.inline,
    this.tone,
  });

  final String label, value;
  final bool inline;
  final CompactTone? tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = Text(
      label,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
    final reading = Text(
      value,
      style: theme.textTheme.labelLarge?.copyWith(color: tone?.ink(context)),
    );
    return inline
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              name,
              const SizedBox(width: AppSpacing.sm),
              reading,
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [name, reading],
          );
  }
}

class _AppliedFilters extends StatelessWidget {
  const _AppliedFilters({required this.feed});

  final AdminActivityFeed feed;

  @override
  Widget build(BuildContext context) {
    final chips = {
      if (feed.timeApplied)
        feed.customDates
                ? activityDatesLabel(feed.from, feed.until)
                : feed.range.appliedLabel:
            feed.clearTime,
      if (feed.value('outcome').isNotEmpty)
        'Outcome: ${auditOutcomes[feed.value('outcome')]}': () =>
            feed.setValue('outcome', ''),
      if (feed.value('severity').isNotEmpty)
        'Severity: ${auditSeverities[feed.value('severity')]}': () =>
            feed.setValue('severity', ''),
      if (feed.value('actorId').isNotEmpty)
        'Actor: ${feed.actorChoices[feed.value('actorId')]}': () =>
            feed.setValue('actorId', ''),
      if (feed.value('action').isNotEmpty)
        'Event: ${feed.actionChoices[feed.value('action')]}': () =>
            feed.setValue('action', ''),
      if (feed.value('subjectId').isNotEmpty)
        'Target: ${feed.value('subjectId')}': () =>
            feed.setValue('subjectId', ''),
    };
    if (chips.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final chip in chips.entries)
          AppliedFilterChip(label: chip.key, onRemove: chip.value),
        PressScale(
          child: TextButton(
            onPressed: feed.clearAll,
            child: const Text('Clear all'),
          ),
        ),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.feed});

  final AdminActivityFeed feed;

  @override
  Widget build(BuildContext context) {
    final page = feed.page!;
    final theme = Theme.of(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(
          child: Text(
            page.total == 1 ? '1 event' : '${page.total} events',
            style: theme.textTheme.labelLarge,
          ),
        ),
        if (page.alertCount > 0) ...[
          const SizedBox(width: AppSpacing.md),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    page.alertCount == 1
                        ? '1 alert'
                        : '${page.alertCount} alerts',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppSemanticColors.of(context).warningText,
                    ),
                  ),
                ),
                const CompactInfo(
                  title: 'alerts',
                  message:
                      "Alerts are events recorded as Alert or Critical. The number doesn't say whether someone has already dealt with them.",
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// One line about the page's state, with an optional explanation or action.
class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.info, this.action, this.onAction});

  final String text;
  final String? info;
  final String? action;
  final Future<void> Function()? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(
        AppIcons.warning,
        size: AppIconSize.sm,
        color: AppSemanticColors.of(context).warningText,
      ),
      const SizedBox(width: AppSpacing.sm),
      Flexible(child: Text(text, style: Theme.of(context).textTheme.bodySmall)),
      if (info != null) CompactInfo(title: text, message: info!),
      if (action != null)
        PressScale(
          child: TextButton(onPressed: onAction, child: Text(action!)),
        ),
    ],
  );
}

/// Desktop: one table instead of day groups (Figma 8:137).
class _EventTable extends StatelessWidget {
  const _EventTable({required this.events, required this.onOpen});

  final List<AuditEvent> events;
  final ValueChanged<AuditEvent> onOpen;

  static Widget _columns(List<Widget> cells, Widget end) => Row(
    children: [
      Expanded(flex: 9, child: cells[0]),
      const SizedBox(width: AppSpacing.md),
      Expanded(flex: 4, child: cells[1]),
      const SizedBox(width: AppSpacing.md),
      Expanded(flex: 5, child: cells[2]),
      const SizedBox(width: AppSpacing.md),
      Expanded(flex: 3, child: cells[3]),
      SizedBox(width: AppSpacing.lg, child: end),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget text(String? value) => Text(
      value ?? '',
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: muted,
    );
    return CompactGroup(
      children: [
        ColoredBox(
          color: theme.colorScheme.surfaceContainer,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.sm,
            ),
            child: _columns([
              for (final name in ['Event', 'Actor', 'Jurisdiction', 'Time'])
                Text(
                  name.toUpperCase(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: AppFontWeight.semiBold,
                  ),
                ),
            ], const SizedBox.shrink()),
          ),
        ),
        for (final event in events)
          Semantics(
            button: true,
            child: InkWell(
              key: ValueKey('audit-event-${event.id}'),
              onTap: () => onOpen(event),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm + AppSpacing.xs,
                ),
                child: _columns(
                  [
                    Row(
                      children: [
                        CompactDot(tone: auditTone(event.item.severity)),
                        const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelLarge,
                              ),
                              const SizedBox(height: AppSpacing.xs),
                              Wrap(
                                spacing: AppSpacing.xs + 2,
                                runSpacing: AppSpacing.xs,
                                children: auditEventTags(event),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    text(event.actor),
                    text(
                      [?event.regionLabel, ?event.assemblyLabel].join(' · '),
                    ),
                    text(formatCivicMoment(event.item.timestamp)),
                  ],
                  Icon(
                    AppIcons.chevronRight,
                    size: AppIconSize.md,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
