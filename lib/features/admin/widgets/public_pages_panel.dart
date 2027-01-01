import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/api_client.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/confirm_dialog.dart';
import '../services/admin_resource.dart';

/// One report's public page, as a Super Admin sees it. Never who sent it.
class PublicPage {
  const PublicPage({
    required this.reference,
    required this.title,
    required this.status,
    required this.page,
    this.assembly,
    this.canHide = false,
  });

  final String reference;
  final String title;
  final String status;
  final String? assembly;

  /// PUBLIC, HIDDEN, or NONE when the report has no page.
  final String page;

  /// A report without a page yet still shows nearby, so it can be hidden.
  final bool canHide;

  bool get hides => page == 'PUBLIC' || (page == 'NONE' && canHide);
  bool get unreviewed => status == 'SUBMITTED';
  String get action => !hides
      ? 'Show again'
      : unreviewed
      ? 'Hide report'
      : 'Hide page';

  /// Null when the shape isn't what the API promises.
  static PublicPage? parse(Object? raw) {
    if (raw is! Map) return null;
    final page = raw['page'];
    if (raw['publicReference'] is! String ||
        raw['title'] is! String ||
        raw['status'] is! String ||
        !const {'PUBLIC', 'HIDDEN', 'NONE'}.contains(page)) {
      return null;
    }
    final assembly = raw['assembly'];
    return PublicPage(
      reference: raw['publicReference'] as String,
      title: raw['title'] as String,
      status: raw['status'] as String,
      page: page as String,
      assembly: assembly is String ? assembly : null,
      canHide: raw['canHide'] == true,
    );
  }
}

/// The calls behind [PublicPagesPanel], so tests can stand in for the server.
class PublicPagesApi {
  const PublicPagesApi();

  Future<String> _token() async {
    final token = await FirebaseAuth.instance.currentUser?.getIdToken();
    if (token == null) throw StateError('signed out');
    return token;
  }

  Future<Map<String, dynamic>> hidden() async =>
      ApiClient.instance.hiddenPublicPages(idToken: await _token());

  Future<Map<String, dynamic>> find(String reference) async =>
      ApiClient.instance.publicPage(reference, idToken: await _token());

  Future<Map<String, dynamic>> setHidden(
    String reference, {
    required bool hidden,
    required String reason,
  }) async => ApiClient.instance.setPublicPageHidden(
    reference,
    idToken: await _token(),
    hidden: hidden,
    reason: reason,
  );
}

/// Super Admin: take one report's public page down, or put it back. Before its
/// review a report has no page, but it already shows nearby, so it can be
/// hidden too. Takes effect at once, apart from the settings form around it. The web's twin is
/// PublicPagesPanel.jsx.
class PublicPagesPanel extends StatefulWidget {
  const PublicPagesPanel({super.key, this.api = const PublicPagesApi()});

  final PublicPagesApi api;

  @override
  State<PublicPagesPanel> createState() => _PublicPagesPanelState();
}

enum _Busy { find, save }

class _PublicPagesPanelState extends State<PublicPagesPanel> {
  final _reference = TextEditingController();
  final _reason = TextEditingController();
  PublicPage? _report;
  List<PublicPage> _hidden = const [];
  _Busy? _busy;
  String? _error, _done;

  /// Whose answers these are: a reply for an earlier account is dropped.
  final String? _owner = adminRequestKey();

  @override
  void initState() {
    super.initState();
    _loadHidden();
  }

  @override
  void dispose() {
    _reference.dispose();
    _reason.dispose();
    super.dispose();
  }

  bool get _current => mounted && adminRequestKey() == _owner;

  /// The list is a shortcut; without it, finding by reference still works.
  Future<void> _loadHidden() async {
    try {
      final raw = (await widget.api.hidden())['reports'];
      if (!_current || raw is! List) return;
      setState(
        () => _hidden = [for (final item in raw) ?PublicPage.parse(item)],
      );
    } catch (_) {}
  }

  Future<PublicPage?> _send(
    _Busy what,
    Future<Map<String, dynamic>> Function() call,
  ) async {
    if (_busy != null) return null;
    setState(() {
      _busy = what;
      _error = _done = null;
    });
    PublicPage? next;
    String? error;
    try {
      next = PublicPage.parse((await call())['report']);
      if (next == null) throw const FormatException('Unexpected answer');
    } catch (failure) {
      error = what == _Busy.save
          ? 'The change could not be confirmed. Find the report again to check.'
          : failure is ApiException && failure.statusCode == 404
          ? 'No report has this reference.'
          : 'The report could not be loaded. Try again.';
    }
    if (!_current) return null;
    setState(() {
      _busy = null;
      _report = next;
      _error = error;
    });
    return next;
  }

  Future<void> _find() async {
    final wanted = _reference.text.trim();
    _reason.clear();
    if (wanted.isEmpty) return;
    FocusScope.of(context).unfocus();
    await _send(_Busy.find, () => widget.api.find(wanted));
  }

  Future<void> _change(PublicPage report) async {
    final hide = report.hides;
    final reason = _reason.text.trim();
    final confirmed = await showConfirmDialog(
      context,
      title: report.unreviewed
          ? (hide ? 'Hide this report?' : 'Show this report again?')
          : hide
          ? 'Hide this public page?'
          : 'Show this page again?',
      message: report.unreviewed
          ? (hide
                ? 'Other people no longer see it nearby. Officers still do.'
                : 'People nearby can see it again.')
          : hide
          ? 'Links to it stop working at once and its photo is taken down. The report itself stays.'
          : 'Anyone with the link can open it again.',
      confirmLabel: report.action,
      destructive: hide,
    );
    if (!confirmed || !_current) return;
    final next = await _send(
      _Busy.save,
      () =>
          widget.api.setHidden(report.reference, hidden: hide, reason: reason),
    );
    if (next == null || !mounted) return;
    _reason.clear();
    setState(
      () => _done = hide
          ? (report.page == 'PUBLIC'
                ? 'The page is hidden.'
                : 'The report is hidden.')
          : next.page == 'PUBLIC'
          ? 'The page is public again.'
          : 'The report shows again.',
    );
    await _loadHidden();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final report = _report;
    final others = [
      for (final item in _hidden)
        if (item.reference != report?.reference) item,
    ];
    return Padding(
      key: const ValueKey('public-pages-panel'),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.md,
        children: [
          TextField(
            key: const ValueKey('public-page-reference'),
            controller: _reference,
            enabled: _busy == null,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              labelText: 'Report reference',
              hintText: 'CV-2026-1A2B3C4D5E',
              errorText: _error,
              errorMaxLines: 3,
            ),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _find(),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PressScale(
              child: OutlinedButton(
                onPressed: _busy != null || _reference.text.trim().isEmpty
                    ? null
                    : _find,
                child: BusyLabel(
                  busy: _busy == _Busy.find,
                  busyLabel: 'Finding the report',
                  child: const Text('Find report'),
                ),
              ),
            ),
          ),
          if (report != null) ...[
            const Divider(height: 1),
            ..._reportDetails(theme, muted, report),
          ],
          if (others.isNotEmpty) ...[
            const Divider(height: 1),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Hidden now', style: muted),
                Wrap(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final item in others)
                      TextButton(
                        style: TextButton.styleFrom(padding: EdgeInsets.zero),
                        onPressed: _busy != null
                            ? null
                            : () {
                                _reference.text = item.reference;
                                _find();
                              },
                        child: Text(item.reference),
                      ),
                  ],
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Widget> _reportDetails(
    ThemeData theme,
    TextStyle? muted,
    PublicPage report,
  ) {
    final hide = report.hides;
    final done = _done;
    final words = report.status.toLowerCase().replaceAll('_', ' ');
    return [
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: switch (report.page) {
          'PUBLIC' => const CompactTag(
            'Page is public',
            tone: CompactTone.info,
          ),
          'HIDDEN' => const CompactTag(
            'Page is hidden',
            tone: CompactTone.warning,
          ),
          _ => const CompactTag('No public page'),
        },
      ),
      Text(report.title, style: theme.textTheme.titleSmall),
      CompactFactRows(
        flush: true,
        facts: [
          CompactFact('Reference', report.reference),
          if (report.assembly != null)
            CompactFact('Assembly', report.assembly!),
          CompactFact(
            'Status',
            '${words.substring(0, 1).toUpperCase()}${words.substring(1)}',
          ),
        ],
      ),
      if (done != null)
        Semantics(liveRegion: true, child: Text(done, style: muted)),
      if (report.page == 'NONE' && !hide)
        Text(
          'A report gets a page when its review starts, and none if it was rejected as false.',
          style: muted,
        )
      else if (done == null) ...[
        TextField(
          key: const ValueKey('public-page-reason'),
          controller: _reason,
          enabled: _busy == null,
          minLines: 2,
          maxLines: 4,
          maxLength: 200,
          decoration: InputDecoration(
            labelText: hide ? 'Why hide it?' : 'Why show it again?',
            hintText: 'At least 10 characters',
          ),
          onChanged: (_) => setState(() {}),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: PressScale(
            child: FilledButton(
              key: const ValueKey('public-page-change'),
              onPressed: _busy != null || _reason.text.trim().length < 10
                  ? null
                  : () => _change(report),
              child: BusyLabel(
                busy: _busy == _Busy.save,
                busyLabel: 'Saving',
                child: Text(report.action),
              ),
            ),
          ),
        ),
      ],
    ];
  }
}
