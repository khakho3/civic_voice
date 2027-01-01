import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/live_reads.dart';
import '../../../services/screen_hold.dart';
import '../../../utils/civic_date.dart';
import '../../../utils/time_ago.dart';
import '../../../widgets/app_state_message.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/focused_search.dart';
import '../../../widgets/list_detail_layout.dart';
import '../../../widgets/role_sidebar.dart';
import '../../../widgets/search_filter_list.dart';
import '../../../widgets/service_problem_view.dart';
import '../../../widgets/wide_split_layout.dart';
import '../../help/models/help.dart';
import '../../help/services/help_api.dart';
import '../../help/widgets/help_conversation.dart';
import '../models/admin_audit.dart';
import '../services/admin_read_failure.dart';
import '../services/admin_resource.dart';
import '../widgets/admin_scaffold.dart';

const _searchLabel = 'Search name, reference or message';
const _emptyTitles = {
  'WAITING': 'Nothing is waiting',
  'ANSWERED': 'No answered requests',
  'CLOSED': 'No closed requests',
};

/// Every help request and website message, for Super Admins. Built like
/// Alerts: wide screens show the list beside the picked request.
class AdminHelpDeskScreen extends StatefulWidget {
  const AdminHelpDeskScreen({super.key, this.api = const HelpDeskApi()});

  static const routeName = '/admin/help-desk';

  final HelpDeskApi api;

  @override
  State<AdminHelpDeskScreen> createState() => _AdminHelpDeskScreenState();
}

class _AdminHelpDeskScreenState extends State<AdminHelpDeskScreen>
    with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'help'},
    busy: () => _source.loading || _loadingMore,
    read: () async {
      // A list opened further is left as it is until it is pulled.
      if (_more.isEmpty) await _source.check();
    },
  );

  String _state = 'WAITING', _query = '';
  late AdminResource<HelpPage> _source;
  final List<HelpRequest> _more = [];
  String? _moreCursor;
  bool _loadingMore = false, _moreFailed = false;

  /// The request beside the list on wide screens, and replies typed there.
  String? _selected;
  final Map<String, String> _drafts = {};

  @override
  void initState() {
    super.initState();
    _create();
  }

  void _create() {
    _source = widget.api.page(_state, _query, null);
    _more.clear();
    _moreCursor = null;
    _moreFailed = false;
    unawaited(_source.load());
  }

  void _change(VoidCallback change) => setState(() {
    _source.dispose();
    _selected = null;
    change();
    _create();
  });

  Future<void> _refresh() async {
    await _source.load();
    if (!mounted) return;
    setState(() {
      _more.clear();
      _moreCursor = null;
      _moreFailed = false;
    });
  }

  String? get _next => _more.isEmpty ? _source.data?.nextCursor : _moreCursor;

  Future<void> _loadMore() async {
    final source = _source, cursor = _next;
    if (cursor == null || _loadingMore) return;
    setState(() {
      _loadingMore = true;
      _moreFailed = false;
    });
    final page = widget.api.page(_state, _query, cursor);
    await page.load();
    if (mounted) {
      setState(() {
        _loadingMore = false;
        final next = page.data;
        if (source != _source) return;
        if (next == null || next.nextCursor == cursor) {
          _moreFailed = true;
          return;
        }
        final seen = {
          for (final row in [...?_source.data?.requests, ..._more]) row.id,
        };
        _more.addAll(next.requests.where((row) => !seen.contains(row.id)));
        _moreCursor = next.nextCursor;
      });
    }
    page.dispose();
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  Future<void> _open(HelpRequest request, {required bool wide}) async {
    if (wide) {
      setState(() => _selected = request.id);
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: AdminHelpRequestScreen.routeName),
        builder: (_) => AdminHelpRequestScreen(id: request.id, api: widget.api),
      ),
    );
    if (mounted) unawaited(_refresh());
  }

  @override
  Widget build(BuildContext context) => AdminPage(
    title: 'Help Desk',
    destination: AdminDrawerDestination.helpDesk,
    appBar: AppBar(title: const Text('Help Desk')),
    body: LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= ListDetailLayout.breakpoint;
        return AnimatedBuilder(
          animation: _source,
          builder: (context, _) {
            if (!wide || _source.owner() == null) return _list(context, wide);
            // The first request opens by itself, then stays put when a reply
            // moves it out of this list.
            final id = _selected ??= _source.data?.requests.firstOrNull?.id;
            return ListDetailLayout(
              listWidth: 440,
              list: _list(context, wide),
              detail: id == null
                  ? const SizedBox.shrink()
                  : AdminHelpDetail(
                      key: ValueKey('help-pane-$id'),
                      id: id,
                      api: widget.api,
                      drafts: _drafts,
                      onChanged: _refresh,
                    ),
            );
          },
        );
      },
    ),
  );

  Widget _list(BuildContext context, bool wide) {
    final page = _source.data;
    final requests = [...?page?.requests, ..._more];
    final interactive = _source.owner() != null;
    return GhanaRefreshIndicator(
      onRefresh: _refresh,
      child: SearchFilterList(
        header: SearchFilterHeader(
          screenKey: 'admin-help-desk',
          hintText: _searchLabel,
          query: _query,
          enabled: interactive,
          onQueryChanged: (value) => _change(() {
            final text = value.trim();
            _query = text.substring(0, text.length.clamp(0, 100));
          }),
          results: (term) => [
            for (final request in requests)
              if ('${request.reference} ${request.title}'
                  .toLowerCase()
                  .contains(term.toLowerCase()))
                FocusedSearchResult(
                  title: request.title,
                  subtitle: request.reference,
                  onSelected: () => _open(request, wide: wide),
                ),
          ],
          filters: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final filter in helpStates.entries)
                  Padding(
                    padding: const EdgeInsets.only(right: AppSpacing.sm),
                    child: CivicFilterChip(
                      label: filter.value,
                      selected: _state == filter.key,
                      trailing: filter.key == 'WAITING' && page != null
                          ? Text('${page.counts['WAITING']}')
                          : null,
                      onTap: !interactive
                          ? null
                          : () {
                              if (_state != filter.key) {
                                _change(() => _state = filter.key);
                              }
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
            if (_source.loading && page == null)
              const GhanaLoadingIndicator(label: 'Loading requests'),
            if (_source.owner() == null)
              const AppStateMessage(
                icon: AppIcons.warning,
                title: 'Super Admin access required',
                message: 'Only a Super Admin can open the Help Desk.',
              )
            else if (_source.error != null && page == null)
              LoadFailedMessage(
                title: 'Unable to load requests',
                message: 'Check your connection and try again.',
                problem: adminServiceProblem(_source.failure),
                known: true,
                onRetry: _source.load,
              ),
            if (page != null && requests.isEmpty)
              AppStateMessage(
                icon: _query.isEmpty
                    ? AppIcons.statusResolved
                    : AppIcons.noFilterMatch,
                title: _query.isEmpty
                    ? _emptyTitles[_state]!
                    : 'No matching requests',
              ),
            if (requests.isNotEmpty)
              CompactGroup(
                children: [
                  for (final request in requests)
                    CompactRecordRow(
                      key: ValueKey('desk-${request.id}'),
                      eyebrow: request.reference,
                      time: timeAgo(request.lastMessageAt),
                      title: request.title,
                      meta:
                          '${request.sender.displayName} · ${request.sender.account}',
                      tags: [
                        CompactTag(request.topicLabel),
                        if (request.phoneOnly)
                          const CompactTag(
                            'Phone only',
                            tone: CompactTone.warning,
                          ),
                      ],
                      selected: wide && request.id == _selected,
                      onTap: () => _open(request, wide: wide),
                    ),
                ],
              ),
            if (page != null && (_moreFailed || _next != null))
              CompactLoadMore(
                noun: 'requests',
                loading: _loadingMore,
                failed: _moreFailed,
                onLoad: _loadMore,
              ),
          ],
        ),
      ),
    );
  }
}

/// One request as a page of its own, for phones and notifications.
class AdminHelpRequestScreen extends StatefulWidget {
  const AdminHelpRequestScreen({
    super.key,
    required this.id,
    this.api = const HelpDeskApi(),
  });

  static const routeName = '/admin/help-desk/request';

  final String id;
  final HelpDeskApi api;

  @override
  State<AdminHelpRequestScreen> createState() => _AdminHelpRequestScreenState();
}

class _AdminHelpRequestScreenState extends State<AdminHelpRequestScreen> {
  final _reference = ValueNotifier<String?>(null);

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AdminPage(
    title: 'Help request',
    parent: 'Help Desk',
    destination: AdminDrawerDestination.helpDesk,
    onBack: Navigator.of(context).maybePop,
    appBar: AppBar(
      title: ValueListenableBuilder(
        valueListenable: _reference,
        builder: (context, reference, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Help request'),
            if (reference != null)
              Text(reference, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    ),
    body: AdminHelpDetail(
      id: widget.id,
      api: widget.api,
      reference: _reference,
    ),
  );
}

/// The conversation, the reply box and who sent it.
class AdminHelpDetail extends StatefulWidget {
  const AdminHelpDetail({
    super.key,
    required this.id,
    this.api = const HelpDeskApi(),
    this.drafts,
    this.onChanged,
    this.reference,
    this.launch,
  });

  final String id;
  final HelpDeskApi api;

  /// Replies kept while the person looks at another request in the same list.
  final Map<String, String>? drafts;
  final VoidCallback? onChanged;
  final ValueNotifier<String?>? reference;

  /// Test seam for the call and email links.
  final Future<bool> Function(Uri uri)? launch;

  @override
  State<AdminHelpDetail> createState() => _AdminHelpDetailState();
}

class _AdminHelpDetailState extends State<AdminHelpDetail> with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'help'},
    busy: () => _source.loading || _source.writing,
    read: _source.check,
  );

  late final AdminResource<HelpRequest> _source = widget.api.request(widget.id);
  late final _note = TextEditingController(text: widget.drafts?[widget.id]);
  late final _release = ScreenHold.instance.holdWhile(
    () => _note.text.trim().isNotEmpty,
  );

  @override
  void initState() {
    super.initState();
    _release;
    _source.addListener(_named);
    unawaited(_source.load());
  }

  void _named() {
    final reference = _source.data?.reference;
    if (reference != null) widget.reference?.value = reference;
  }

  @override
  void dispose() {
    _release();
    widget.drafts?[widget.id] = _note.text;
    _note.dispose();
    _source.removeListener(_named);
    _source.dispose();
    super.dispose();
  }

  bool get _locked => _source.loading || _source.writing;

  Future<void> _answer() async {
    final message = _note.text.trim();
    if (message.isEmpty || _locked) return;
    final saved = await _source.mutate(
      (token, request) => widget.api.answer(token, request, message),
      verify: (request) => request.messages.any(
        (item) => item.fromStaff && item.body == message,
      ),
    );
    if (saved && mounted) {
      _note.clear();
      setState(() {});
      widget.onChanged?.call();
    }
  }

  Future<void> _setState(String state) async {
    final request = _source.data;
    if (request == null || _locked) return;
    // Closing without an answer asks first.
    if (state == 'CLOSED' && request.state == 'WAITING') {
      final confirmed = await showConfirmDialog(
        context,
        title: 'Close without answering?',
        message: 'It moves to Closed. You can reopen it.',
        confirmLabel: 'Close',
      );
      if (!confirmed || !mounted) return;
    }
    final saved = await _source.mutate(
      (token, current) => widget.api.setState(token, current, state),
      verify: (next) => next.state == state,
    );
    if (saved && mounted) widget.onChanged?.call();
  }

  Future<void> _resend(String messageId) async {
    await _source.mutate(
      (token, request) => widget.api.resend(token, request, messageId),
    );
  }

  Widget _link(String label, Uri uri) => TextButton(
    style: TextButton.styleFrom(padding: EdgeInsets.zero),
    onPressed: () => (widget.launch ?? launchUrl)(uri),
    child: Text(label),
  );

  Uri _call(String phone) =>
      Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+]'), ''));

  Widget? _emailNote(HelpRequest request, HelpMessage message) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return switch (message.email) {
      null => null,
      'FAILED' => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: AppSpacing.sm,
        children: [
          Text(
            'Email not sent',
            style: muted?.copyWith(color: theme.colorScheme.error),
          ),
          if (request.replyEmail != null)
            TextButton(
              onPressed: _locked ? null : () => _resend(message.id),
              child: const Text('Send again'),
            ),
        ],
      ),
      'SENT' => Text('Emailed', style: muted),
      _ => Text('Sending email…', style: muted),
    };
  }

  /// Where a reply goes, in the words shown above the buttons.
  String _goesTo(HelpRequest request) {
    final email = request.replyEmail;
    if (request.replyInHelp && email != null) {
      return 'Goes to Help in their app and to $email.';
    }
    if (request.replyInHelp) {
      return request.emailOff
          ? 'Goes to Help in their app. Email isn’t set up, so nothing is sent to ${request.email}.'
          : 'Goes to Help in their app.';
    }
    return 'Goes to $email.';
  }

  Widget _answerBox(BuildContext context, HelpRequest request) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    // Replaces the editor: nothing can be saved until this is read again. The
    // reply comes back with it.
    if (_source.uncertain) {
      return CompactAlertCard(
        title: _source.conflict
            ? 'This request changed while you were writing'
            : 'That could not be confirmed',
        message: 'Reload the request before you try again.',
        action: 'Reload request',
        onAction: _source.load,
      );
    }
    final closed = request.state == 'CLOSED';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (request.canReply) ...[
          Text('Your reply', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _note,
            enabled: !_locked,
            minLines: 3,
            maxLines: 8,
            maxLength: 2000,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
          ),
          Text(_goesTo(request), style: muted),
        ] else if (request.emailOff) ...[
          Text(
            'Email isn’t set up, so write to them yourself'
            '${request.writeFrom == null ? '' : ' from ${request.writeFrom}'}.',
            style: muted,
          ),
          if (request.email case final email?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _link(email, Uri(scheme: 'mailto', path: email)),
            ),
        ] else ...[
          Text('They left only a phone number.', style: muted),
          if (request.phone case final phone?)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _link('Call $phone', _call(phone)),
            ),
        ],
        const SizedBox(height: AppSpacing.sm),
        CompactActions(
          children: [
            PressScale(
              child: OutlinedButton(
                onPressed: _locked
                    ? null
                    : () => _setState(closed ? 'WAITING' : 'CLOSED'),
                child: Text(closed ? 'Reopen' : 'Close'),
              ),
            ),
            if (request.canReply)
              PressScale(
                child: FilledButton(
                  onPressed: _locked || _note.text.trim().isEmpty
                      ? null
                      : _answer,
                  child: const Text('Send reply'),
                ),
              ),
          ],
        ),
      ],
    );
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
          // Also true in the pane beside the list on a laptop.
          child: _content(context, constraints.maxWidth >= 520),
        ),
      ),
    ),
  );

  Widget _content(BuildContext context, bool wide) {
    final request = _source.data;
    final theme = Theme.of(context);
    if (request == null) {
      if (_source.loading) {
        return const GhanaLoadingIndicator(label: 'Loading request');
      }
      return LoadFailedMessage(
        title: 'Unable to load request',
        message: 'Check your connection and try again.',
        problem: adminServiceProblem(_source.failure),
        known: true,
        onRetry: _source.load,
      );
    }
    final tags = [CompactTag(request.topicLabel), helpStateTag(request)];
    final title = Semantics(
      header: true,
      child: Text(
        request.title,
        // A long first line is shortened; the whole message is just below.
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.titleLarge,
      ),
    );
    final talk = [
      HelpConversation(
        messages: request.messages,
        name: request.sender.displayName,
        note: (message) => _emailNote(request, message),
      ),
      const SizedBox(height: AppSpacing.md),
      _answerBox(context, request),
    ];
    final sender = CompactFacts(
      title: 'Who sent it',
      facts: [
        CompactFact('Name', request.sender.displayName),
        CompactFact(
          'Account',
          request.sender.role == null
              ? 'Not signed in'
              : request.sender.account,
        ),
        CompactFact('Phone', request.phone, copyable: true),
        CompactFact('Email', request.email, copyable: true),
        CompactFact('Region', auditRegion(request.region)),
        CompactFact('Assembly or place', request.place),
        CompactFact('Using', request.client),
        CompactFact(
          'Sent',
          '${formatCivicShortDay(request.createdAt)}, ${formatCivicClock(request.createdAt)}',
        ),
      ],
    );
    final conversation = CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (wide)
            Text('Conversation', style: theme.textTheme.titleMedium)
          else ...[
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: tags,
            ),
            const SizedBox(height: AppSpacing.sm),
            title,
          ],
          const SizedBox(height: AppSpacing.md),
          ...talk,
        ],
      ),
    );
    if (!wide) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          conversation,
          const SizedBox(height: AppSpacing.md),
          sender,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.xs,
          children: [CompactTag(request.reference), ...tags],
        ),
        const SizedBox(height: AppSpacing.sm),
        title,
        const SizedBox(height: AppSpacing.md),
        WideSplitLayout(
          breakpoint: 640,
          even: true,
          gap: AppSpacing.lg,
          spacing: AppSpacing.md,
          primary: [conversation],
          secondary: [sender],
        ),
      ],
    );
  }
}
