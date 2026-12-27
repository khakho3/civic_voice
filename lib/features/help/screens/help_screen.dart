import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../models/app_role.dart';
import '../../../services/api_client.dart';
import '../../../services/live_reads.dart';
import '../../../services/notification_inbox_directory.dart';
import '../../../services/screen_hold.dart';
import '../../../utils/time_ago.dart';
import '../../../widgets/service_problem_view.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/civic_filter_chip.dart';
import '../../../widgets/compact_records.dart';
import '../../admin/services/admin_read_failure.dart';
import '../../admin/services/admin_resource.dart';
import '../../citizen/services/profile_crud_service.dart';
import '../models/help.dart';
import '../services/help_api.dart';
import '../widgets/help_conversation.dart';

const _columnWidth = 608.0;

String _failed(Object error) => error is ApiException && error.statusCode < 500
    ? error.message
    : 'Could not send. Check your connection and try again.';

/// One column, centred on wide screens, that scrolls and pulls to refresh.
Widget _column(Future<void> Function() onRefresh, List<Widget> children) =>
    GhanaRefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xxl,
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _columnWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
        ],
      ),
    );

Widget _sendButton(bool busy, VoidCallback? onPressed) => PressScale(
  child: FilledButton(
    onPressed: busy ? null : onPressed,
    child: BusyLabel(
      busy: busy,
      busyLabel: 'Sending',
      child: const Text('Send'),
    ),
  ),
);

Widget _errorText(BuildContext context, String message) => Semantics(
  liveRegion: true,
  child: Text(
    message,
    style: Theme.of(
      context,
    ).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.error),
  ),
);

/// Help: ask, and read our answers. Every signed-in role and guests; a Super
/// Admin answers on the Help Desk instead.
class HelpScreen extends StatefulWidget {
  const HelpScreen({
    super.key,
    this.api = const HelpApi(),
    this.citizen,
    this.guest,
    this.onCreateReport,
  });

  static const routeName = '/help';

  final HelpApi api;

  /// Test seams; otherwise read from the signed-in account.
  final bool? citizen, guest;
  final VoidCallback? onCreateReport;

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'help'},
    busy: () => _source.loading,
    read: _source.check,
  );

  late final AdminResource<HelpPage> _source = widget.api.requests();
  final _message = TextEditingController();
  final _email = TextEditingController();
  late final _release = ScreenHold.instance.holdWhile(
    () => _message.text.isNotEmpty || _email.text.isNotEmpty,
  );
  late final _report = TapGestureRecognizer()..onTap = _createReport;
  String _topic = askTopics.first;
  String? _messageError, _emailError, _error;
  bool _busy = false;

  bool get _citizen =>
      widget.citizen ?? currentInboxOwner()?.role == AppRole.citizen;
  bool get _guest =>
      widget.guest ??
      (_citizen && ProfileCrudService.instance.profile.value.isGuest);

  @override
  void initState() {
    super.initState();
    _release;
    unawaited(_source.load());
  }

  @override
  void dispose() {
    _release();
    _report.dispose();
    _message.dispose();
    _email.dispose();
    _source.dispose();
    super.dispose();
  }

  void _createReport() => widget.onCreateReport != null
      ? widget.onCreateReport!()
      : Navigator.of(context).pushNamed('/citizen/create-report');

  Future<void> _open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: HelpRequestScreen.routeName),
        builder: (_) => HelpRequestScreen(id: id, api: widget.api),
      ),
    );
    if (mounted) unawaited(_source.load());
  }

  Future<void> _send() async {
    if (_busy) return;
    final message = _message.text.trim(), email = _email.text.trim();
    setState(() {
      _messageError = message.length < 10
          ? 'Please write at least 10 characters.'
          : null;
      _emailError = email.isNotEmpty && !helpEmail.hasMatch(email)
          ? 'Please enter your email address.'
          : null;
      _error = null;
    });
    if (_messageError != null || _emailError != null) return;
    setState(() => _busy = true);
    try {
      final request = await widget.api.ask(
        _topic,
        message,
        email.isEmpty ? null : email,
      );
      if (!mounted) return;
      _message.clear();
      _email.clear();
      setState(() => _busy = false);
      await _open(request.id);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = _failed(error);
        });
      }
    }
  }

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('What is it about?', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final topic in askTopics)
                CivicFilterChip(
                  label: helpTopics[topic]!,
                  selected: _topic == topic,
                  onTap: _busy ? null : () => setState(() => _topic = topic),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            children: [
              Text('Your message', style: theme.textTheme.labelLarge),
              const CompactInfo(
                title: 'Sent with your message',
                message:
                    'We add your CivicVoice version and the type of device, so we can find the problem.',
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const ValueKey('help-message'),
            controller: _message,
            enabled: !_busy,
            minLines: 4,
            maxLines: 8,
            maxLength: 1000,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() => _messageError = null),
            decoration: InputDecoration(
              hintText: 'Tell us what happened',
              errorText: _messageError,
              errorMaxLines: 2,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text('Email (optional)', style: theme.textTheme.labelLarge),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            key: const ValueKey('help-email'),
            controller: _email,
            enabled: !_busy,
            maxLength: 254,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            onChanged: (_) => setState(() => _emailError = null),
            decoration: InputDecoration(
              hintText: 'To get our answer by email too',
              errorText: _emailError,
              counterText: '',
            ),
          ),
          if (_guest) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              'You’re using a guest session. If it ends, this request is lost, so an email helps.',
              style: muted,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.sm),
            _errorText(context, _error!),
          ],
          const SizedBox(height: AppSpacing.md),
          _sendButton(_busy, _send),
          const SizedBox(height: AppSpacing.md),
          // Only citizens and guests can create reports, so only they are
          // sent there.
          Text.rich(
            TextSpan(
              text: 'We answer here in Help.',
              children: [
                if (_citizen) ...[
                  const TextSpan(text: ' For a road, water or light problem, '),
                  TextSpan(
                    text: 'create a report',
                    style: TextStyle(
                      color: AppSemanticColors.of(context).actionText,
                      decoration: TextDecoration.underline,
                    ),
                    recognizer: _report,
                  ),
                  const TextSpan(text: ' instead.'),
                ],
              ],
            ),
            style: muted,
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Help')),
    body: AnimatedBuilder(
      animation: _source,
      builder: (context, _) {
        final requests = _source.data?.requests;
        return _column(_source.load, [
          _form(context),
          if (_source.loading && requests == null)
            const GhanaLoadingIndicator(label: 'Loading your requests'),
          if (_source.error != null && requests == null)
            LoadFailedMessage(
              title: 'Unable to load your requests',
              message: 'Check your connection and try again.',
              problem: adminServiceProblem(_source.failure),
              known: true,
              onRetry: _source.load,
            ),
          if (requests != null && requests.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.lg),
            Semantics(
              header: true,
              child: Text(
                'Your requests',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            CompactGroup(
              children: [
                for (final request in requests)
                  CompactRecordRow(
                    key: ValueKey('help-${request.id}'),
                    eyebrow: request.reference,
                    time: timeAgo(request.lastMessageAt),
                    title: request.title,
                    tags: [helpStateTag(request)],
                    onTap: () => _open(request.id),
                  ),
              ],
            ),
          ],
        ]);
      },
    ),
  );
}

/// One of the sender's requests: the messages and a reply box.
class HelpRequestScreen extends StatefulWidget {
  const HelpRequestScreen({
    super.key,
    required this.id,
    this.api = const HelpApi(),
  });

  static const routeName = '/help/request';

  final String id;
  final HelpApi api;

  @override
  State<HelpRequestScreen> createState() => _HelpRequestScreenState();
}

class _HelpRequestScreenState extends State<HelpRequestScreen> with LiveScreen {
  @override
  LiveRead get liveRead => LiveRead(
    topics: const {'help'},
    busy: () => _source.loading,
    read: _source.check,
  );

  late final AdminResource<HelpRequest> _source = widget.api.request(widget.id);
  final _reply = TextEditingController();
  late final _release = ScreenHold.instance.holdWhile(
    () => _reply.text.trim().isNotEmpty,
  );
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _release;
    unawaited(_source.load());
  }

  @override
  void dispose() {
    _release();
    _reply.dispose();
    _source.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _reply.text.trim();
    if (_busy || message.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.reply(widget.id, message);
      if (!mounted) return;
      _reply.clear();
      await _source.load();
    } catch (error) {
      if (mounted) setState(() => _error = _failed(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<Widget> _content(BuildContext context) {
    final request = _source.data;
    if (request == null) {
      return [
        if (_source.loading)
          const GhanaLoadingIndicator(label: 'Loading your request')
        else
          LoadFailedMessage(
            title: 'Unable to load this request',
            message: 'Check your connection and try again.',
            problem: adminServiceProblem(_source.failure),
            known: true,
            onRetry: _source.load,
          ),
      ];
    }
    return [
      CompactCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.xs,
              children: [CompactTag(request.topicLabel), helpStateTag(request)],
            ),
            const SizedBox(height: AppSpacing.md),
            HelpConversation(messages: request.messages, name: 'You'),
          ],
        ),
      ),
      const SizedBox(height: AppSpacing.lg),
      Text('Reply', style: Theme.of(context).textTheme.labelLarge),
      const SizedBox(height: AppSpacing.sm),
      TextField(
        controller: _reply,
        enabled: !_busy,
        minLines: 4,
        maxLines: 8,
        maxLength: 1000,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          hintText: 'Add something or ask again',
        ),
      ),
      if (_error != null) ...[
        _errorText(context, _error!),
        const SizedBox(height: AppSpacing.sm),
      ],
      _sendButton(_busy, _reply.text.trim().isEmpty ? null : _send),
    ];
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _source,
    builder: (context, _) => Scaffold(
      appBar: AppBar(
        title: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Help'),
            if (_source.data != null)
              Text(
                _source.data!.reference,
                style: Theme.of(context).textTheme.bodySmall,
              ),
          ],
        ),
      ),
      body: _column(_source.load, _content(context)),
    ),
  );
}
