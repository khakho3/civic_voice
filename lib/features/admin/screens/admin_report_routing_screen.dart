import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/ghana_assemblies_data.dart';
import '../../../models/region.dart';
import '../../../models/report_status.dart';
import '../../../services/api_client.dart';
import '../../../services/live_reads.dart';
import '../../../services/screen_hold.dart';

import '../../../utils/civic_date.dart';
import '../../../widgets/app_dropdown_field.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/role_sidebar.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/evidence_image_viewer.dart';
import '../../../widgets/focused_search.dart';
import '../../../widgets/list_detail_layout.dart';
import '../../../widgets/report_location_map_screen.dart';
import '../../../widgets/search_filter_list.dart';
import '../../../widgets/wide_split_layout.dart';
import '../models/admin_audit.dart';
import '../models/admin_report_routing.dart';
import '../widgets/admin_scaffold.dart';
import '../services/admin_resource.dart';
import '../services/admin_routing_repository.dart';
import '../../../widgets/service_problem_view.dart';
import '../services/admin_read_failure.dart';

/// Reports no officer can see yet because their region or assembly is missing
/// (Figma 6:45, 6:130, 6:215 and 9:208). Wide screens show the queue beside
/// the picked report.
class AdminReportRoutingScreen extends StatefulWidget {
  const AdminReportRoutingScreen({super.key, this.repository});
  final AdminRoutingRepository? repository;
  @override
  State<AdminReportRoutingScreen> createState() =>
      _AdminReportRoutingScreenState();
}

class _AdminReportRoutingScreenState extends State<AdminReportRoutingScreen>
    with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'routing'},
    busy: () => _source.loading || _more != null,
    read: _check,
  );

  late final _repo = widget.repository ?? AdminRoutingRepository();
  late AdminResource<RoutingPage> _source;
  String _query = '';

  /// Pages after the first. They belong to [_moreOwner] and are dropped when
  /// the queue is read again.
  final List<RoutingReport> _appended = [];
  final Set<String> _seenCursors = {};
  String? _moreOwner, _nextCursor;
  bool _continued = false, _moreFailed = false;
  AdminResource<RoutingPage>? _more;

  /// The report beside the queue on wide screens, and choices made there.
  String? _selected;
  final Map<String, RoutingDraft> _drafts = {};
  final _reviewBusy = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _create();
  }

  void _create() {
    _source = _repo.queue(_query, null);
    unawaited(_source.load());
  }

  /// Reads as many pages as are open again, quietly, because a report came in
  /// or was routed somewhere else.
  Future<void> _check() async {
    final source = _source, query = _query, open = 1 + _seenCursors.length;
    if (source.data == null || open > livePagesMax) return;
    final pages = await readPagesAgain(
      open,
      (cursor) => _repo.queue(query, cursor),
      (page) => page.nextCursor,
    );
    if (pages == null) return;
    if (!mounted || source != _source || _more != null || source.loading) {
      for (final page in pages) {
        page.dispose();
      }
      return;
    }
    setState(() {
      _source = pages.first;
      _dropMore();
      _moreOwner = _repo.owner();
      final ids = {for (final report in _source.data!.reports) report.id};
      var cursor = _source.data!.nextCursor;
      for (final page in pages.skip(1)) {
        _appended.addAll(
          page.data!.reports.where((report) => ids.add(report.id)),
        );
        _seenCursors.add(cursor!);
        cursor = page.data!.nextCursor;
        page.dispose();
      }
      _continued = pages.length > 1;
      _nextCursor = cursor;
    });
    source.dispose();
  }

  void _dropMore() {
    _more?.dispose();
    _more = null;
    _appended.clear();
    _seenCursors.clear();
    _moreOwner = null;
    _nextCursor = null;
    _continued = false;
    _moreFailed = false;
  }

  void _search(String value) => setState(() {
    final query = value.trim();
    _source.dispose();
    _dropMore();
    _query = query.substring(0, query.length.clamp(0, 100));
    _create();
  });

  /// Reads the queue again and keeps the rows until the answer arrives.
  Future<void> _refresh() async {
    final source = _source;
    await source.load();
    if (mounted && source == _source) setState(_dropMore);
  }

  String? get _next => _continued ? _nextCursor : _source.data?.nextCursor;

  Future<void> _loadMore() async {
    final page = _source.data, owner = _repo.owner(), cursor = _next;
    if (page == null ||
        owner == null ||
        cursor == null ||
        _source.loading ||
        _more != null) {
      return;
    }
    final resource = _repo.queue(_query, cursor);
    setState(() {
      _more = resource;
      _moreFailed = false;
    });
    await resource.load();
    // Disposed or replaced by a search, a refresh or leaving the page.
    if (!mounted || _more != resource) return;
    final next = resource.data;
    setState(() {
      _more = null;
      if (next == null ||
          owner != _repo.owner() ||
          next.nextCursor == cursor ||
          _seenCursors.contains(next.nextCursor)) {
        _moreFailed = true;
        return;
      }
      final ids = {
        for (final report in [...page.reports, ..._appended]) report.id,
      };
      _appended.addAll(next.reports.where((report) => ids.add(report.id)));
      _seenCursors.add(cursor);
      _moreOwner = owner;
      _nextCursor = next.nextCursor;
      _continued = true;
    });
    resource.dispose();
  }

  @override
  void dispose() {
    _more?.dispose();
    _source.dispose();
    _reviewBusy.dispose();
    super.dispose();
  }

  Future<void> _open(RoutingReport report, {required bool wide}) async {
    if (_repo.owner() == null) return;
    if (wide) {
      // Leaving mid-save would hide whether the save worked.
      if (!_reviewBusy.value) setState(() => _selected = report.id);
      return;
    }
    if (_source.loading) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            AdminReportRoutingDetailScreen(id: report.id, repository: _repo),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) => AdminPage(
    title: 'Report Routing',
    destination: AdminDrawerDestination.reportRouting,
    appBar: AppBar(title: const Text('Report Routing')),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= ListDetailLayout.breakpoint;
        return AnimatedBuilder(
          animation: _source,
          builder: (context, _) {
            if (_repo.owner() == null) return const _AccessRequired();
            if (!wide) return _list(context, wide);
            // The first report opens by itself, then stays put when a save or
            // a search changes the rows.
            final id = _selected ??= _source.data?.reports.firstOrNull?.id;
            return ListDetailLayout(
              list: _list(context, wide),
              detail: id == null
                  ? const SizedBox.shrink()
                  : AdminRoutingReview(
                      key: ValueKey('routing-pane-$id'),
                      id: id,
                      repository: _repo,
                      drafts: _drafts,
                      busy: _reviewBusy,
                      onSaved: _refresh,
                    ),
            );
          },
        );
      },
    ),
  );

  Widget _list(BuildContext context, bool wide) {
    final page = _source.data;
    final reports = [
      ...?page?.reports,
      if (page != null && _moreOwner == _repo.owner()) ..._appended,
    ];
    return GhanaRefreshIndicator(
      onRefresh: _refresh,
      child: SearchFilterList(
        header: SearchFilterHeader(
          screenKey: 'admin-report-routing',
          hintText: 'Search reference or title',
          query: _query,
          enabled: !_source.loading,
          onQueryChanged: _search,
          results: (term) => [
            for (final report in reports)
              if ('${report.title} ${report.reference}'.toLowerCase().contains(
                term.toLowerCase(),
              ))
                FocusedSearchResult(
                  title: report.title,
                  subtitle: report.reference,
                  onSelected: () => _open(report, wide: wide),
                ),
          ],
        ),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.md,
            AppSpacing.xl,
          ),
          children: [
            if (_source.loading && page == null)
              const GhanaLoadingIndicator(label: 'Loading report routing'),
            if (_source.error != null && page == null)
              LoadFailedMessage(
                title: 'Unable to load reports',
                message: 'Check your connection and try again.',
                problem: adminServiceProblem(_source.failure),
                known: true,
                onRetry: _source.load,
              ),
            if (page != null) ...[
              if (page.reports.isEmpty)
                AppStateMessage(
                  icon: _query.isEmpty
                      ? AppIcons.success
                      : AppIcons.noFilterMatch,
                  title: _query.isEmpty
                      ? 'All reports have a locality'
                      : 'No matching reports',
                )
              else ...[
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        '${page.total} unresolved',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                    ),
                    const CompactInfo(
                      title: 'Unresolved reports',
                      message:
                          'These reports have no confirmed region or assembly, so no officer can see them yet.',
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                CompactGroup(
                  children: [
                    for (final report in reports)
                      CompactRecordRow(
                        key: ValueKey('routing-${report.id}'),
                        eyebrow: report.reference,
                        time: formatCivicAge(report.createdAt),
                        title: report.title,
                        meta: report.location,
                        metaIcon: AppIcons.location,
                        tags: [
                          CompactTag(
                            _savedRouting(report),
                            tone: CompactTone.warning,
                          ),
                          if (!report.canRoute)
                            const CompactTag('Routing locked'),
                        ],
                        selected: wide && report.id == _selected,
                        onTap: () => _open(report, wide: wide),
                      ),
                  ],
                ),
                if (_moreFailed || _next != null)
                  CompactLoadMore(
                    noun: 'reports',
                    loading: _more != null || _source.loading,
                    failed: _moreFailed,
                    onLoad: _loadMore,
                  ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// "Ashanti · no assembly", "No region saved", or the full place once routed.
String _savedRouting(RoutingReport report) {
  final region = auditRegion(report.region);
  if (region == null) return 'No region saved';
  final assembly = auditAssembly(report.assembly, region: report.region);
  return '$region · ${assembly ?? 'no assembly'}';
}

/// One report as a page of its own, for phones and links.
class AdminReportRoutingDetailScreen extends StatefulWidget {
  const AdminReportRoutingDetailScreen({
    super.key,
    required this.id,
    this.repository,
  });
  final String id;
  final AdminRoutingRepository? repository;
  @override
  State<AdminReportRoutingDetailScreen> createState() =>
      _AdminReportRoutingDetailScreenState();
}

class _AdminReportRoutingDetailScreenState
    extends State<AdminReportRoutingDetailScreen> {
  final _reference = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: _reference,
    builder: (context, reference, review) => AdminPage(
      title: reference == null ? 'Route report' : 'Route report · $reference',
      parent: 'Report Routing',
      destination: AdminDrawerDestination.reportRouting,
      onBack: Navigator.of(context).maybePop,
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Route report'),
            if (reference != null)
              Text(
                reference,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      body: review!,
    ),
    child: AdminRoutingReview(
      id: widget.id,
      repository: widget.repository,
      reference: _reference,
    ),
  );
}

/// What was chosen for a report before it was saved.
typedef RoutingDraft = ({Region? region, String? assembly, String reason});

/// The report, its evidence and the form that gives it a region and assembly.
class AdminRoutingReview extends StatefulWidget {
  const AdminRoutingReview({
    super.key,
    required this.id,
    this.repository,
    this.drafts,
    this.busy,
    this.reference,
    this.onSaved,
  });
  final String id;
  final AdminRoutingRepository? repository;

  /// Choices kept while the person looks at another report in the same queue.
  final Map<String, RoutingDraft>? drafts;

  /// True while a confirmation or save is open.
  final ValueNotifier<bool>? busy;

  /// Where a page shows the reference in its bar. Without one it is a tag.
  final ValueNotifier<String?>? reference;
  final VoidCallback? onSaved;
  @override
  State<AdminRoutingReview> createState() => _AdminRoutingReviewState();
}

class _AdminRoutingReviewState extends State<AdminRoutingReview>
    with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'routing'},
    busy: () => _source.loading || _source.writing,
    read: _source.check,
  );

  /// A place picked or a reason typed, and not saved yet.
  bool get _started {
    final report = _source.data;
    return _reason.text.trim().isNotEmpty ||
        report != null &&
            _seeded &&
            (_region != routingRegion(report.region) ||
                _assembly != null && _assembly != report.assembly);
  }

  late final VoidCallback _release;

  late final _repo = widget.repository ?? AdminRoutingRepository();
  late final _source = _repo.report(widget.id);
  final _reason = TextEditingController();
  Region? _region;
  String? _assembly, _viewOwner;
  RoutingReport? _last;
  RoutingAcknowledgment? _saved;
  bool _seeded = false, _confirming = false;

  @override
  void initState() {
    super.initState();
    _release = ScreenHold.instance.holdWhile(
      () => _confirming || _saved == null && _started,
    );
    _viewOwner = _repo.owner();
    final draft = widget.drafts?[widget.id];
    if (draft != null) {
      _region = draft.region;
      _assembly = draft.assembly;
      _reason.text = draft.reason;
      _seeded = true;
    }
    _source.addListener(_showReference);
    unawaited(_source.load());
  }

  void _showReference() {
    final reference = _repo.owner() == _viewOwner
        ? (_source.data ?? _last)?.reference
        : null;
    widget.reference?.value = reference;
  }

  @override
  void dispose() {
    _release();
    final drafts = widget.drafts;
    if (_saved != null || _viewOwner != _repo.owner()) {
      drafts?.remove(widget.id);
    } else if (_seeded) {
      drafts?[widget.id] = (
        region: _region,
        assembly: _assembly,
        reason: _reason.text,
      );
    }
    _source
      ..removeListener(_showReference)
      ..dispose();
    _reason.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (_source.writing || _confirming) return;
    if (_viewOwner != _repo.owner()) {
      _last = null;
      _seeded = false;
      _region = null;
      _assembly = null;
      _reason.clear();
      _viewOwner = _repo.owner();
    }
    _saved = null;
    await _source.load();
  }

  RoutingChange? get _change => _region == null || _assembly == null
      ? null
      : RoutingChange(_region!, _assembly!, _reason.text);

  Future<void> _save() async {
    final previous = _source.data, change = _change, owner = _repo.owner();
    if (previous == null ||
        !previous.canRoute ||
        change?.valid != true ||
        owner == null ||
        owner != _viewOwner ||
        _confirming ||
        _source.loading ||
        _source.writing ||
        _source.uncertain) {
      return;
    }
    setState(() => _confirming = true);
    widget.busy?.value = true;
    try {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Confirm report routing?',
        changes: {
          'From': _savedRouting(previous),
          'To':
              '${change!.region.label} · ${auditAssembly(change.assembly, region: change.region.name)}',
        },
        quote: change.reason.trim(),
        message:
            'Officers in the chosen assembly will be able to see ${previous.reference}.',
        confirmLabel: 'Confirm routing',
      );
      if (!confirmed ||
          !mounted ||
          _repo.owner() != owner ||
          _source.data?.updatedAt != previous.updatedAt) {
        return;
      }
      RoutingAcknowledgment? acknowledgment;
      final saved = await _source.mutate((token, current) async {
        if (current.updatedAt != previous.updatedAt || !current.canRoute) {
          throw StateError('Report changed');
        }
        acknowledgment = await _repo.save(token, current, change);
      }, verify: (fresh) => acknowledgment?.matchesFresh(fresh) ?? false);
      if (saved && mounted && _repo.owner() == owner) {
        setState(() {
          _saved = acknowledgment;
          _reason.clear();
        });
        widget.onSaved?.call();
      }
    } finally {
      if (mounted) {
        widget.busy?.value = false;
        setState(() => _confirming = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _source,
    builder: (context, _) => PopScope(
      canPop: !_source.writing && !_confirming,
      child: _repo.owner() == null
          ? const _AccessRequired()
          : GhanaRefreshIndicator(
              onRefresh: _reload,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  WideContent.topOf(context),
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                child: _content(context),
              ),
            ),
    ),
  );

  Widget _content(BuildContext context) {
    if (_repo.owner() != _viewOwner) {
      return AppStateMessage(
        icon: AppIcons.permissionDenied,
        badgeColor: AppColors.error,
        title: 'Your session changed',
        message: 'Reload to check your access to this report.',
        primaryActionLabel: 'Reload report',
        onPrimaryAction: _reload,
      );
    }
    final fresh = _source.data;
    if (fresh != null) {
      _last = fresh;
      if (!_seeded) {
        _region = routingRegion(fresh.region);
        _assembly =
            _region != null &&
                routingJurisdiction(_region!, fresh.assembly ?? '')
            ? fresh.assembly
            : null;
        _seeded = true;
      }
    }
    final report = fresh ?? _last;
    if (report == null) {
      return _source.loading
          ? const GhanaLoadingIndicator(label: 'Loading report')
          : LoadFailedMessage(
              title: 'Unable to load this report',
              message: 'Check your connection and try again.',
              problem: adminServiceProblem(_source.failure),
              known: true,
              onRetry: _reload,
            );
    }
    return WideSplitLayout(
      breakpoint: 640,
      even: true,
      gap: AppSpacing.lg,
      spacing: AppSpacing.md,
      primary: [
        _ReportSummary(report: report, showReference: widget.reference == null),
      ],
      secondary: [
        // Replaces the editor: nothing can be saved until the report is read
        // again. The choices come back with it.
        if (_source.uncertain || _source.error != null)
          _problem()
        else if (_saved != null)
          _RoutingSaved(saved: _saved!)
        else if (!report.canRoute)
          CompactAlertCard(
            tone: CompactTone.neutral,
            title: report.unresolved ? 'Routing is locked' : 'Already routed',
            message: report.unresolved
                ? 'This report is already in review or assigned.'
                : 'This list only fixes reports with no region or assembly.',
          )
        else
          _form(context),
      ],
    );
  }

  Widget _problem() {
    final (title, message) = _source.conflict
        ? (
            'Someone else updated this report',
            'Your choice was not saved. Reload to see the latest routing before you try again.',
          )
        : _source.uncertain
        ? ('The change could not be confirmed', 'Reload before trying again.')
        : (
            'Could not refresh this report',
            'Reload before you change its routing.',
          );
    return CompactAlertCard(
      title: title,
      message: message,
      action: 'Reload report',
      onAction: _reload,
    );
  }

  Widget _form(BuildContext context) {
    final locked = _source.loading || _source.writing || _confirming;
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Confirm the issue locality',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
              const CompactInfo(
                title: 'Issue locality',
                message:
                    "Use the pin, address and photos to decide where the issue is. Don't pick an assembly because it has officers.",
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          AppDropdownField<Region>(
            label: 'Region',
            hint: 'Select region',
            value: _region,
            items: [
              for (final region in Region.values)
                AppDropdownItem(value: region, label: region.label),
            ],
            onChanged: locked
                ? null
                : (value) => setState(() {
                    _region = value;
                    _assembly = null;
                  }),
          ),
          const SizedBox(height: AppSpacing.md),
          AppDropdownField<String>(
            label: 'Assembly',
            hint: _region == null ? 'Select region first' : 'Select assembly',
            value: _assembly,
            items: [
              for (final assembly in ghanaAssemblies[_region] ?? [])
                AppDropdownItem(value: assembly.name, label: assembly.fullName),
            ],
            onChanged: locked || _region == null
                ? null
                : (value) => setState(() => _assembly = value),
          ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            controller: _reason,
            enabled: !locked,
            minLines: 3,
            maxLines: 5,
            maxLength: 200,
            decoration: InputDecoration(
              labelText: 'Reason for the change',
              floatingLabelBehavior: FloatingLabelBehavior.always,
              helperText:
                  '${_reason.text.length} / 200 · at least 10 characters',
              helperMaxLines: 2,
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: AppSpacing.md),
          PressScale(
            child: FilledButton(
              onPressed: locked || _change?.valid != true ? null : _save,
              child: BusyLabel(
                busy: _source.writing,
                busyLabel: 'Saving routing',
                child: const Text('Confirm routing area'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ReportSummary extends StatelessWidget {
  const _ReportSummary({required this.report, required this.showReference});

  final RoutingReport report;
  final bool showReference;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = ReportStatus.fromApi(report.status);
    final pinned = ReportLocationMapScreen.valid(
      report.latitude,
      report.longitude,
    );
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs + 2,
            runSpacing: AppSpacing.xs,
            children: [
              if (showReference) CompactTag(report.reference),
              CompactTag(
                status.label,
                tone: status == ReportStatus.submitted
                    ? CompactTone.info
                    : CompactTone.neutral,
              ),
              if (report.unresolved)
                const CompactTag(
                  'Locality unresolved',
                  tone: CompactTone.warning,
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            header: true,
            child: Text(report.title, style: theme.textTheme.headlineSmall),
          ),
          if (report.description?.trim().isNotEmpty ?? false) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              report.description!,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          if (report.photos.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.md),
            _RoutingEvidence(photos: report.photos),
          ],
          CompactFactRows(
            facts: [
              CompactFact('Location', report.location),
              CompactFact('Community', report.community),
              CompactFact(
                'Pin',
                pinned ? '${report.latitude}, ${report.longitude}' : null,
                copyable: true,
              ),
              CompactFact(
                'Saved routing',
                _savedRouting(report),
                tone: report.unresolved ? CompactTone.warning : null,
              ),
              CompactFact(
                'Updated',
                formatCivicFullMoment(DateTime.parse(report.updatedAt)),
              ),
            ],
          ),
          if (pinned) ...[
            const SizedBox(height: AppSpacing.md),
            PressScale(
              child: OutlinedButton.icon(
                onPressed: () => ReportLocationMapScreen.open(
                  context,
                  latitude: report.latitude,
                  longitude: report.longitude,
                  label: report.location ?? report.title,
                ),
                icon: const Icon(AppIcons.map),
                label: const Text('View pin on map'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// What the server confirmed, including whether anyone can act on it yet.
class _RoutingSaved extends StatelessWidget {
  const _RoutingSaved({required this.saved});

  final RoutingAcknowledgment saved;

  @override
  Widget build(BuildContext context) {
    final officers = saved.municipalOfficers;
    return CompactAlertCard(
      tone: CompactTone.success,
      title: 'Routing area saved',
      message: [
        _savedRouting(saved.report),
        switch (officers) {
          0 =>
            'No active Municipal officer covers this assembly yet. The report waits here until one is added.',
          1 => '1 active Municipal officer covers this assembly.',
          _ => '$officers active Municipal officers cover this assembly.',
        },
        if (!saved.auditRecorded)
          'Audit collection is off, so this change was not recorded.',
      ].join('\n'),
    );
  }
}

class _AccessRequired extends StatelessWidget {
  const _AccessRequired();
  @override
  Widget build(BuildContext context) => const AppStateMessage(
    icon: AppIcons.permissionDenied,
    badgeColor: AppColors.error,
    title: 'Super Admin access required',
    message: 'Sign in with a verified Super Admin account.',
  );
}

class _RoutingEvidence extends StatelessWidget {
  const _RoutingEvidence({required this.photos});
  final List<String> photos;

  static const double _size = 72;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: _size,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: photos.length,
      separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.sm),
      itemBuilder: (context, index) => Semantics(
        button: true,
        label: 'Open evidence ${index + 1}',
        child: Material(
          color: AppSemanticColors.of(context).iconBadgeSurface,
          borderRadius: AppRadius.allSm,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => EvidenceImageViewer.openGallery(
              context,
              photos.map(ApiClient.assetUrl).toList(),
              initialIndex: index,
            ),
            child: SizedBox(
              width: _size,
              child: Image.network(
                ApiClient.assetUrl(photos[index]),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    const Icon(AppIcons.imageUnavailable),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
