import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/api_client.dart';
import '../../../services/live_reads.dart';
import '../../../services/screen_hold.dart';

import '../../../utils/civic_date.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/role_sidebar.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/focused_search.dart';
import '../../../widgets/list_detail_layout.dart';
import '../../../widgets/search_filter_list.dart';
import '../../../widgets/wide_split_layout.dart';
import '../models/admin_alert_deletion.dart';
import '../models/admin_audit.dart';
import '../models/admin_overview.dart';
import '../widgets/admin_scaffold.dart';
import '../widgets/alert_deletion_card.dart';
import '../services/admin_overview_directory.dart';
import '../services/admin_resource.dart';
import '../services/admin_session.dart';
import 'admin_activity_detail_screen.dart';
import '../../../widgets/service_problem_view.dart';
import '../services/admin_read_failure.dart';

typedef AlertPageFactory =
    AdminResource<AdminAlertPage> Function(
      String state,
      String query,
      String? cursor,
    );

typedef AlertDetailFactory =
    AdminResource<AdminAlertDetail> Function(String id);

/// Alerts and their follow-up (Figma 7:74, 7:184, 7:252 and 9:415). Wide
/// screens show the list beside the picked alert.
class AdminAlertsScreen extends StatefulWidget {
  const AdminAlertsScreen({
    super.key,
    this.resourceFactory,
    this.detailFactory,
  });
  final AlertPageFactory? resourceFactory;
  final AlertDetailFactory? detailFactory;
  @override
  State<AdminAlertsScreen> createState() => _AdminAlertsScreenState();
}

class _AdminAlertsScreenState extends State<AdminAlertsScreen> with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'alerts'},
    busy: () => _source.loading || _more != null,
    read: _check,
  );

  String _state = 'ACTIVE', _query = '';
  bool _changingView = false;
  final List<AdminAlert> _appended = [];
  final Set<String> _seenCursors = {};
  String? _appendedOwner, _nextCursor;
  bool _moreFailed = false;
  AdminResource<AdminAlertPage>? _more;
  bool _continued = false;
  late AdminResource<AdminAlertPage> _source;
  AdminAlertPage? _lastPage;
  String? _lastOwner;
  final _resultsKey = GlobalKey();
  double _resultHeight = 0;

  /// The alert beside the list on wide screens, and notes typed there.
  String? _selected;
  final Map<String, String> _drafts = {};
  final _reviewBusy = ValueNotifier(false);
  @override
  void initState() {
    super.initState();
    _create();
  }

  AdminResource<AdminAlertPage> _page(String? cursor) {
    final state = _state, query = _query;
    return widget.resourceFactory?.call(state, query, cursor) ??
        AdminResource<AdminAlertPage>(
          fetch: (token) => ApiClient.instance.adminAlerts(
            idToken: token,
            state: state,
            query: query,
            cursor: cursor,
          ),
          parse: AdminAlertPage.parse,
        );
  }

  void _create() {
    _source = _page(null);
    unawaited(_source.load());
  }

  /// Reads as many pages as are open again, quietly, because an alert was
  /// added or followed up somewhere else.
  Future<void> _check() async {
    final source = _source, open = 1 + _seenCursors.length;
    if (source.data == null || open > livePagesMax) return;
    final pages = await readPagesAgain(open, _page, (page) => page.nextCursor);
    if (pages == null) return;
    if (!mounted || source != _source || _more != null || source.loading) {
      for (final page in pages) {
        page.dispose();
      }
      return;
    }
    setState(() {
      _source = pages.first;
      _changingView = false;
      _moreFailed = false;
      _appended.clear();
      _seenCursors.clear();
      _appendedOwner = _source.owner();
      final ids = {for (final alert in _source.data!.alerts) alert.id};
      var cursor = _source.data!.nextCursor;
      for (final page in pages.skip(1)) {
        _appended.addAll(page.data!.alerts.where((alert) => ids.add(alert.id)));
        _seenCursors.add(cursor!);
        cursor = page.data!.nextCursor;
        page.dispose();
      }
      _continued = pages.length > 1;
      _nextCursor = cursor;
    });
    source.dispose();
  }

  void _change(VoidCallback change) {
    final current = _source.data;
    if (current != null) {
      _lastPage = AdminAlertPage(
        [
          ...current.alerts,
          if (_appendedOwner == _source.owner()) ..._appended,
        ],
        current.total,
        null,
      );
      _lastOwner = _source.owner();
    }
    _resultHeight = _resultsKey.currentContext?.size?.height ?? 0;
    setState(() {
      _more?.dispose();
      _more = null;
      _appended.clear();
      _seenCursors.clear();
      _appendedOwner = null;
      _nextCursor = null;
      _moreFailed = false;
      _continued = false;
      _source.dispose();
      _changingView = true;
      change();
      _create();
    });
  }

  /// Reads the same view again and keeps the rows until the answer arrives.
  Future<void> _refresh() async {
    final source = _source;
    await source.load();
    if (!mounted || source != _source) return;
    setState(() {
      _more?.dispose();
      _more = null;
      _appended.clear();
      _seenCursors.clear();
      _nextCursor = null;
      _continued = false;
      _moreFailed = false;
    });
  }

  String? get _next => _continued ? _nextCursor : _source.data?.nextCursor;

  Future<void> _loadMore() async {
    final page = _source.data, owner = _source.owner();
    final cursor = _next;
    if (_source.loading ||
        _more != null ||
        page == null ||
        owner == null ||
        cursor == null) {
      return;
    }
    if (_seenCursors.contains(cursor)) {
      setState(() => _moreFailed = true);
      return;
    }
    final resource = _page(cursor);
    setState(() {
      _more = resource;
      _moreFailed = false;
    });
    await resource.load();
    if (!mounted || _more != resource) return;
    final next = resource.data;
    if (owner == _source.owner() &&
        owner == resource.owner() &&
        next != null &&
        next.nextCursor != cursor &&
        !_seenCursors.contains(next.nextCursor)) {
      setState(() {
        if (_appendedOwner != owner) _appended.clear();
        _appendedOwner = owner;
        final ids = {
          ...page.alerts.map((a) => a.id),
          ..._appended.map((a) => a.id),
        };
        for (final alert in next.alerts) {
          if (ids.add(alert.id)) _appended.add(alert);
        }
        _seenCursors.add(cursor);
        _nextCursor = next.nextCursor;
        _continued = true;
      });
    } else if (owner == _source.owner()) {
      setState(() => _moreFailed = true);
    }
    resource.dispose();
    if (mounted && _more == resource) setState(() => _more = null);
  }

  @override
  void dispose() {
    _more?.dispose();
    _source.dispose();
    _reviewBusy.dispose();
    super.dispose();
  }

  Future<void> _open(AdminAlert alert, {required bool wide}) async {
    if (_source.owner() == null) return;
    if (wide) {
      // Leaving mid-save would hide whether the save worked.
      if (!_reviewBusy.value) setState(() => _selected = alert.id);
      return;
    }
    if (_source.loading) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminAlertReviewScreen(
          id: alert.id,
          resourceFactory: widget.detailFactory,
        ),
      ),
    );
    if (mounted) {
      unawaited(_refresh());
      unawaited(AdminOverviewDirectory.instance.load());
    }
  }

  bool _matches(AdminAlert alert) {
    final state =
        _state == 'ALL' ||
        (_state == 'ACTIVE' && alert.state != 'RESOLVED') ||
        alert.state == _state;
    return state &&
        '${alert.title} ${alert.description} ${alert.actorName ?? ''} ${alert.actorPublicId ?? ''}'
            .toLowerCase()
            .contains(_query.toLowerCase());
  }

  @override
  Widget build(BuildContext context) => AdminPage(
    title: 'Alerts',
    destination: AdminDrawerDestination.alerts,
    appBar: AppBar(title: const Text('Alerts')),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= ListDetailLayout.breakpoint;
        return AnimatedBuilder(
          animation: _source,
          builder: (context, _) {
            if (!wide || _source.owner() == null) return _list(context, wide);
            // The first alert opens by itself, then stays put when a save or
            // a filter changes the rows.
            final id = _selected ??= _source.data?.alerts.firstOrNull?.id;
            return ListDetailLayout(
              listWidth: 440,
              list: _list(context, wide),
              detail: id == null
                  ? const SizedBox.shrink()
                  : AdminAlertReview(
                      key: ValueKey('alert-pane-$id'),
                      id: id,
                      resourceFactory: widget.detailFactory,
                      drafts: _drafts,
                      busy: _reviewBusy,
                      onSaved: () {
                        _refresh();
                        AdminOverviewDirectory.instance.load();
                      },
                    ),
            );
          },
        );
      },
    ),
  );

  Widget _list(BuildContext context, bool wide) {
    final page = _source.data;
    final updating = _changingView && _source.loading;
    // These are matches from a previously verified page for this same owner,
    // never a cached total or an authoritative empty result for the new query.
    final preview = updating && _lastOwner == _source.owner();
    final alerts =
        (page == null
            ? null
            : [
                ...page.alerts,
                if (_appendedOwner == _source.owner()) ..._appended,
              ]) ??
        (preview ? _lastPage?.alerts.where(_matches).toList() : null) ??
        <AdminAlert>[];
    final interactive =
        _source.owner() != null && (!_source.loading || _changingView);
    return GhanaRefreshIndicator(
      onRefresh: _refresh,
      child: SearchFilterList(
        header: SearchFilterHeader(
          screenKey: 'admin-alert-reviews',
          hintText: 'Search alerts',
          query: _query,
          enabled: interactive,
          onQueryChanged: (value) => _change(() {
            _query = value.trim().substring(
              0,
              value.trim().length.clamp(0, 200),
            );
          }),
          results: (term) => [
            for (final alert in alerts)
              if ('${alert.title} ${alert.description}'.toLowerCase().contains(
                term.toLowerCase(),
              ))
                FocusedSearchResult(
                  title: alert.title,
                  subtitle: _stateLabel(alert.state),
                  onSelected: updating ? null : () => _open(alert, wide: wide),
                ),
          ],
          filters: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in const {
                  'ACTIVE': 'Active',
                  'OPEN': 'Open',
                  'ACKNOWLEDGED': 'Acknowledged',
                  'RESOLVED': 'Resolved',
                  'ALL': 'All',
                }.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: CivicFilterChip(
                      label: filter.value,
                      showCheckmark: false,
                      selected: _state == filter.key,
                      trailing: _state == filter.key && page != null
                          ? Text('${page.total}')
                          : null,
                      onTap: !interactive
                          ? null
                          : () {
                              if (_state == filter.key) return;
                              _change(() => _state = filter.key);
                            },
                    ),
                  ),
              ],
            ),
          ),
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
            if (_source.loading && page == null && !preview)
              const GhanaLoadingIndicator(label: 'Loading alerts'),
            if (_source.owner() == null)
              const _AccessRequired()
            else if (_source.error != null && page == null)
              LoadFailedMessage(
                title: 'Unable to load alerts',
                message: 'Check your connection and try again.',
                problem: adminServiceProblem(_source.failure),
                known: true,
                onRetry: () {
                  setState(() => _changingView = false);
                  unawaited(_source.load());
                },
              ),
            if (page != null && alerts.isEmpty)
              AppStateMessage(
                icon: AppIcons.noFilterMatch,
                title: _query.isEmpty && _state == 'ACTIVE'
                    ? 'No active alerts'
                    : 'No matching alerts',
              ),
            ConstrainedBox(
              key: _resultsKey,
              constraints: BoxConstraints(
                minHeight: preview ? _resultHeight : 0,
              ),
              child: alerts.isEmpty
                  ? const SizedBox.shrink()
                  : Align(
                      alignment: Alignment.topCenter,
                      heightFactor: preview ? null : 1,
                      child: CompactGroup(
                        children: [
                          for (final alert in alerts)
                            CompactRecordRow(
                              key: ValueKey('alert-${alert.id}'),
                              tone: _severityTone(alert.severity),
                              bar: true,
                              title: alert.title,
                              time: formatCivicWhen(alert.createdAt),
                              meta: _place(alert),
                              tags: _tags(alert),
                              selected: wide && alert.id == _selected,
                              onTap: updating
                                  ? null
                                  : () => _open(alert, wide: wide),
                            ),
                        ],
                      ),
                    ),
            ),
            if (page != null && (_moreFailed || _next != null))
              CompactLoadMore(
                noun: 'alerts',
                loading: _more != null || _source.loading,
                failed: _moreFailed,
                onLoad: _loadMore,
              ),
          ],
        ),
      ),
    );
  }
}

/// The review as a page of its own, for phones and links.
class AdminAlertReviewScreen extends StatelessWidget {
  const AdminAlertReviewScreen({
    super.key,
    required this.id,
    this.resource,
    this.resourceFactory,
    this.save,
  });
  final String id;
  final AdminResource<AdminAlertDetail>? resource;
  final AlertDetailFactory? resourceFactory;
  final AlertReviewSave? save;

  @override
  Widget build(BuildContext context) => AdminPage(
    title: 'Alert review',
    parent: 'Alerts',
    destination: AdminDrawerDestination.alerts,
    onBack: Navigator.of(context).maybePop,
    appBar: AppBar(title: const Text('Alert review')),
    body: AdminAlertReview(
      id: id,
      resource: resource,
      resourceFactory: resourceFactory,
      save: save,
    ),
  );
}

typedef AlertReviewSave =
    Future<Map<String, dynamic>> Function(
      String token,
      String action,
      int revision,
      String note,
    );

typedef AlertDeletionSend = Future<Map<String, dynamic>> Function(String token);

/// One alert: what happened, the follow-up form and what was recorded before.
class AdminAlertReview extends StatefulWidget {
  const AdminAlertReview({
    super.key,
    required this.id,
    this.resource,
    this.resourceFactory,
    this.save,
    this.delete,
    this.drafts,
    this.busy,
    this.onSaved,
  });
  final String id;

  /// Stays with the caller. One from [resourceFactory] is disposed here.
  final AdminResource<AdminAlertDetail>? resource;
  final AlertDetailFactory? resourceFactory;
  final AlertReviewSave? save;
  final AlertDeletionSend? delete;

  /// Notes kept while the person looks at another alert in the same list.
  final Map<String, String>? drafts;

  /// True while a confirmation or save is open.
  final ValueNotifier<bool>? busy;
  final VoidCallback? onSaved;
  @override
  State<AdminAlertReview> createState() => _AdminAlertReviewState();
}

class _AdminAlertReviewState extends State<AdminAlertReview> with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'alerts'},
    busy: () => _source.loading || _source.writing,
    read: _source.check,
  );
  late final _release = ScreenHold.instance.holdWhile(
    () => _confirming || _note.text.trim().isNotEmpty,
  );

  late final AdminResource<AdminAlertDetail> _source =
      widget.resource ??
      widget.resourceFactory?.call(widget.id) ??
      AdminResource<AdminAlertDetail>(
        fetch: (token) async {
          if (!adminId(widget.id)) throw StateError('Invalid alert');
          return ApiClient.instance.adminAlert(widget.id, idToken: token);
        },
        parse: (raw) {
          final detail = AdminAlertDetail.parse(raw);
          if (detail.alert.id != widget.id) {
            throw const FormatException('Wrong alert');
          }
          return detail;
        },
      );
  late final _note = TextEditingController(text: widget.drafts?[widget.id]);
  bool _confirming = false;

  /// "Alert resolved", until the next change.
  String? _saved;
  @override
  void initState() {
    super.initState();
    _release;
    unawaited(_source.load());
  }

  @override
  void dispose() {
    _release();
    widget.drafts?[widget.id] = _note.text;
    _note.dispose();
    if (widget.resource == null) _source.dispose();
    super.dispose();
  }

  Future<void> _review(String action, String state) async {
    final alert = _source.data?.alert,
        note = _note.text.trim(),
        owner = _source.owner();
    if (alert == null ||
        _confirming ||
        _source.loading ||
        _source.writing ||
        _source.uncertain ||
        note.length < 10 ||
        note.length > 1000) {
      return;
    }
    setState(() {
      _confirming = true;
      _saved = null;
    });
    widget.busy?.value = true;
    try {
      final confirmed = await showConfirmDialog(
        context,
        title: _dialogs[action]!.$1,
        quote: note,
        message: _dialogs[action]!.$2,
        confirmLabel: _dialogs[action]!.$3,
      );
      if (!confirmed || !mounted || _source.owner() != owner) return;
      final saved = await _source.mutate(
        (token, previous) async {
          if (previous.alert.id != alert.id ||
              previous.alert.revision != alert.revision) {
            throw StateError('Alert changed');
          }
          final response =
              await (widget.save?.call(token, action, alert.revision, note) ??
                  ApiClient.instance.reviewAdminAlert(
                    alert.id,
                    idToken: token,
                    action: action,
                    revision: alert.revision,
                    note: note,
                  ));
          final review = response['review'];
          if (review is! Map ||
              review['state'] != state ||
              review['revision'] != alert.revision + 1) {
            throw const FormatException('Unconfirmed review');
          }
          adminInstant(review['updatedAt']);
        },
        verify: (detail) =>
            detail.alert.id == alert.id &&
            detail.alert.state == state &&
            detail.alert.revision == alert.revision + 1,
      );
      if (saved && mounted && _source.owner() == owner) {
        _note.clear();
        setState(() => _saved = _dialogs[action]!.$4);
        widget.onSaved?.call();
        unawaited(AdminOverviewDirectory.instance.load());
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
    builder: (context, _) => GhanaRefreshIndicator(
      onRefresh: _source.load,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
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
    final detail = _source.data;
    if (detail == null) {
      if (_source.loading) {
        return const GhanaLoadingIndicator(label: 'Loading alert');
      }
      if (_source.owner() == null) return const _AccessRequired();
      return LoadFailedMessage(
        title: 'Unable to load this alert',
        message: 'Check your connection and try again.',
        problem: adminServiceProblem(_source.failure),
        known: true,
        onRetry: _source.load,
      );
    }
    return WideSplitLayout(
      breakpoint: 640,
      even: true,
      gap: AppSpacing.lg,
      spacing: AppSpacing.md,
      primary: [
        _AlertSummary(
          alert: detail.alert,
          onOpenEvent: () => _openEvent(detail.alert),
        ),
      ],
      secondary: [
        if (detail.deletion case final deletion?) ...[
          _deletion(detail.alert, deletion),
          const SizedBox(height: AppSpacing.md),
        ],
        _form(
          context,
          detail.alert,
          resolves: detail.deletion?.unfinished != true,
        ),
      ],
      primaryAfter: [_History(detail: detail)],
    );
  }

  /// Super Admins open the full audit record. An assembly Admin may have
  /// Activity turned off, so they get the snapshot the alert came with.
  void _openEvent(AdminAlert alert) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminSession.instance.isSuperAdmin
            ? AdminActivityDetailScreen(id: alert.id, fromActivity: true)
            : _OriginalAlertEvent(alert: alert),
      ),
    ),
  );

  Widget _deletion(AdminAlert alert, AdminAlertDeletion deletion) =>
      AlertDeletionCard(
        deletion: deletion,
        enabled:
            !_source.loading &&
            !_source.writing &&
            !_source.uncertain &&
            !_confirming,
        delete: () async {
          final token = await _source.credential();
          if (token == null) throw StateError('Sign in required');
          return await (widget.delete?.call(token) ??
              ApiClient.instance.deleteAccountFromAlert(
                alert.id,
                idToken: token,
              ));
        },
        reload: _source.load,
        onBusy: (busy) {
          widget.busy?.value = busy;
          setState(() => _confirming = busy);
        },
        onDeleted: () {
          widget.onSaved?.call();
          unawaited(AdminOverviewDirectory.instance.load());
        },
      );

  /// [resolves] is false while only finishing the deletion can close it.
  Widget _form(
    BuildContext context,
    AdminAlert alert, {
    required bool resolves,
  }) {
    final theme = Theme.of(context);
    final locked = _source.loading || _source.writing || _confirming;
    final actions = [
      if (alert.state == 'OPEN') ('Acknowledge', 'ACKNOWLEDGE', 'ACKNOWLEDGED'),
      if (alert.state != 'OPEN') ('Reopen', 'REOPEN', 'OPEN'),
      if (alert.state != 'RESOLVED' && resolves)
        ('Resolve', 'RESOLVE', 'RESOLVED'),
    ];
    // Replaces the editor: nothing can be saved until this is read again. The
    // note comes back with it.
    if (_source.uncertain) {
      return CompactAlertCard(
        title: _source.conflict
            ? 'Someone else updated this alert'
            : 'The change could not be confirmed',
        message: _source.conflict
            ? 'Your note was not saved. Reload to see the latest state before you try again.'
            : 'Reload before trying again.',
        action: 'Reload alert',
        onAction: _source.load,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_saved != null) ...[
          CompactAlertCard(tone: CompactTone.success, title: _saved!),
          const SizedBox(height: AppSpacing.md),
        ],
        CompactCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Semantics(
                      header: true,
                      child: Text(
                        'Alert follow-up',
                        style: theme.textTheme.titleLarge,
                      ),
                    ),
                  ),
                  const CompactInfo(
                    title: 'Alert follow-up',
                    message:
                        "Other admins see this note in the history. Resolving an alert doesn't change the original event or report.",
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              TextField(
                controller: _note,
                enabled: !locked,
                minLines: 3,
                maxLines: 5,
                maxLength: 1000,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(
                  labelText: 'Follow-up note',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  hintText: 'Describe what you checked and what happens next',
                  hintMaxLines: 2,
                  helperText: "10 to 1000 characters. Don't include passwords.",
                  helperMaxLines: 3,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              CompactActions(
                children: [
                  for (final item in actions)
                    _action(item.$1, item.$2, item.$3, locked),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _action(String label, String action, String state, bool locked) {
    final note = _note.text.trim().length;
    final enabled = !locked && note >= 10 && note <= 1000;
    final child = BusyLabel(
      busy: _source.writing,
      busyLabel: 'Saving alert review',
      child: Text(label),
    );
    final onPressed = enabled ? () => _review(action, state) : null;
    return PressScale(
      child: action == 'RESOLVE'
          ? FilledButton(onPressed: onPressed, child: child)
          : OutlinedButton(onPressed: onPressed, child: child),
    );
  }
}

/// Title, what happens next, confirm label, what the page says once saved.
const _dialogs = {
  'ACKNOWLEDGE': (
    'Acknowledge this alert?',
    'The alert stays active until it is resolved.',
    'Acknowledge alert',
    'Alert acknowledged',
  ),
  'RESOLVE': (
    'Resolve this alert?',
    'The alert moves to Resolved. An admin can reopen it later.',
    'Resolve alert',
    'Alert resolved',
  ),
  'REOPEN': (
    'Reopen this alert?',
    'The alert moves back to Open.',
    'Reopen alert',
    'Alert reopened',
  ),
};

String _stateLabel(String state) =>
    const {
      'OPEN': 'Open',
      'ACKNOWLEDGED': 'Acknowledged',
      'RESOLVED': 'Resolved',
    }[state] ??
    state;

CompactTone _severityTone(String severity) =>
    severity == 'CRITICAL' ? CompactTone.error : CompactTone.warning;

List<CompactTag> _tags(AdminAlert alert) => [
  CompactTag(
    alert.severity == 'CRITICAL' ? 'Critical' : 'Needs attention',
    tone: _severityTone(alert.severity),
  ),
  CompactTag(
    _stateLabel(alert.state),
    tone: alert.state == 'OPEN' ? CompactTone.strong : CompactTone.neutral,
  ),
];

/// "Ashanti · Kumasi Metropolitan", or nothing when no place was recorded.
String _place(AdminAlert alert) => [
  ?auditRegion(alert.region),
  ?auditAssembly(alert.assembly, region: alert.region),
].join(' · ');

class _AccessRequired extends StatelessWidget {
  const _AccessRequired();

  @override
  Widget build(BuildContext context) => const AppStateMessage(
    icon: AppIcons.permissionDenied,
    badgeColor: AppColors.error,
    title: 'Administrative access required',
    message: 'Sign in with an active administrator account to view alerts.',
  );
}

class _AlertSummary extends StatelessWidget {
  const _AlertSummary({required this.alert, required this.onOpenEvent});

  final AdminAlert alert;
  final VoidCallback onOpenEvent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final place = _place(alert);
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs + 2,
            runSpacing: AppSpacing.xs,
            children: _tags(alert),
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            header: true,
            child: Text(alert.title, style: theme.textTheme.headlineSmall),
          ),
          if (alert.description.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              alert.description,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          CompactIconLine(
            icon: AppIcons.eta,
            text: formatCivicFullMoment(alert.createdAt),
          ),
          if (place.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs + 2),
            CompactIconLine(icon: AppIcons.location, text: place),
          ],
          const SizedBox(height: AppSpacing.md),
          Material(
            color: AppSemanticColors.of(context).iconBadgeSurface,
            borderRadius: AppRadius.allMd,
            clipBehavior: Clip.antiAlias,
            child: Semantics(
              button: true,
              child: InkWell(
                onTap: onOpenEvent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppDimensions.controlHeightStandard,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm + AppSpacing.xs,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          AppIcons.activityPulse,
                          size: AppIconSize.md,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'View original audit event',
                            style: theme.textTheme.labelLarge,
                          ),
                        ),
                        Icon(
                          AppIcons.chevronRight,
                          size: AppIconSize.md,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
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

class _History extends StatelessWidget {
  const _History({required this.detail});

  final AdminAlertDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    Widget padded(Widget child) => Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + AppSpacing.xs,
      ),
      child: child,
    );
    return CompactGroup(
      children: [
        padded(
          Row(
            children: [
              Icon(
                AppIcons.activityLog,
                size: AppIconSize.md,
                color: theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Recorded follow-up',
                    style: theme.textTheme.labelLarge,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (detail.actions.isEmpty)
          padded(Text('No follow-up yet', style: muted)),
        for (final item in detail.actions)
          padded(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        '${_reviewed(item['state'])} · ${item['actorName']}',
                        style: theme.textTheme.labelLarge,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Text(
                      formatCivicMoment(adminInstant(item['createdAt'])),
                      style: muted,
                    ),
                  ],
                ),
                // The public ID settles which of two people with one name.
                Text(item['actorPublicId'], style: muted),
                const SizedBox(height: AppSpacing.xs),
                Text(item['note'], style: theme.textTheme.bodySmall),
              ],
            ),
          ),
        if (detail.actionCount > detail.actions.length)
          padded(
            Text(
              'Latest ${detail.actions.length} of ${detail.actionCount}',
              style: muted,
            ),
          ),
      ],
    );
  }

  /// A recorded move back to Open is always a reopening.
  static String _reviewed(String state) =>
      state == 'OPEN' ? 'Reopened' : _stateLabel(state);
}

/// The event as the alert API returned it.
class _OriginalAlertEvent extends StatelessWidget {
  const _OriginalAlertEvent({required this.alert});
  final AdminAlert alert;
  @override
  Widget build(BuildContext context) => AdminPage(
    title: 'Audit event',
    parent: 'Alerts',
    destination: AdminDrawerDestination.alerts,
    onBack: Navigator.of(context).maybePop,
    appBar: AppBar(title: const Text('Audit event')),
    body: ListView(
      padding: const EdgeInsets.all(AppSpacing.md),
      children: [
        CompactFacts(
          title: 'Record',
          facts: [
            CompactFact('Event ID', alert.id, copyable: true),
            CompactFact('Action', alert.action, copyable: true),
            CompactFact(
              'Outcome',
              auditOutcomes[alert.outcome] ?? alert.outcome,
            ),
            CompactFact('Recorded at', formatCivicFullMoment(alert.createdAt)),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        CompactFacts(
          title: 'Actor',
          facts: [
            CompactFact('Name', alert.actorName),
            CompactFact('Actor ID', alert.actorPublicId, copyable: true),
          ],
        ),
      ],
    ),
  );
}
