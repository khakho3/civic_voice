import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ghana_refresh_indicator.dart';
import '../../../widgets/app_state_message.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/role_sidebar.dart';
import '../../../widgets/service_problem_view.dart';
import '../../../widgets/wide_split_layout.dart';
import '../models/admin_audit.dart';
import '../widgets/admin_scaffold.dart';
import '../services/admin_activity_repository.dart';
import '../services/admin_read_failure.dart';
import '../services/admin_resource.dart';
import '../widgets/audit_event_tags.dart';
import 'admin_alerts_screen.dart';

class AuditDetailArguments {
  const AuditDetailArguments(this.id);
  final String id;
}

class AdminActivityDetailScreen extends StatefulWidget {
  const AdminActivityDetailScreen({
    super.key,
    required this.id,
    this.repository,
    this.fromActivity = false,
  });
  static const routeName = '/admin/activity-detail';
  static const activityRouteName = '/admin/system-activity';
  final String id;
  final AdminActivityRepository? repository;
  final bool fromActivity;

  static AdminActivityDetailScreen fromSettings(RouteSettings? settings) {
    final args = settings?.arguments;
    final uri = Uri.tryParse(settings?.name ?? '');
    return AdminActivityDetailScreen(
      id: args is AuditDetailArguments
          ? args.id
          : uri?.queryParameters['eventId'] ?? '',
      fromActivity: args is AuditDetailArguments,
    );
  }

  @override
  State<AdminActivityDetailScreen> createState() =>
      _AdminActivityDetailScreenState();
}

class _AdminActivityDetailScreenState extends State<AdminActivityDetailScreen> {
  late final _repo = widget.repository ?? AdminActivityRepository();
  late final _initialOwner = _repo.owner();
  late final AdminResource<AuditDetail> _source = _repo.detail(widget.id);
  bool _leaving = false;
  @override
  void initState() {
    super.initState();
    unawaited(_source.load());
  }

  @override
  void dispose() {
    _source.dispose();
    super.dispose();
  }

  void _back() {
    if (_leaving) return;
    _leaving = true;
    final navigator = Navigator.of(context);
    if (widget.fromActivity && navigator.canPop()) {
      navigator.pop();
    } else {
      navigator.pushReplacementNamed(
        AdminActivityDetailScreen.activityRouteName,
      );
    }
  }

  void _review(AuditEvent event) => unawaited(
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdminAlertReviewScreen(id: event.id),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: widget.fromActivity && Navigator.of(context).canPop(),
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _back();
    },
    child: ListenableBuilder(
      listenable: _source,
      builder: (context, body) => AdminPage(
        title: _source.data?.event?.item.title ?? 'Audit event',
        parent: 'System Activity',
        tab: AdminTab.activity,
        onBack: _back,
        body: body!,
        appBar: AppBar(
          title: const Text('Audit event'),
          leading: IconButton(
            tooltip: 'Back to Activity',
            onPressed: _back,
            icon: const Icon(AppIcons.back),
          ),
        ),
      ),
      child: AnimatedBuilder(
        animation: Listenable.merge([
          _source,
          AdminActivityRepository.sessionChanges,
        ]),
        builder: (context, _) {
          if (_repo.owner() == null ||
              _repo.owner() != _initialOwner ||
              _source.failure == AdminReadFailure.unauthorized) {
            return const _DetailState(
              title: 'Administrative access required',
              message:
                  'Sign in with an active administrator account to view audit activity.',
            );
          }
          if (_source.loading && _source.data == null) {
            return const GhanaLoadingIndicator(label: 'Loading audit event');
          }
          if (_source.error != null && _source.data == null) {
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: LoadFailedMessage(
                title: 'Unable to load event',
                message:
                    'This audit event could not be verified. Try loading it again.',
                problem: adminServiceProblem(_source.failure),
                known: true,
                onRetry: _source.load,
              ),
            );
          }
          final event = _source.data?.event;
          if (event == null) {
            return const _DetailState(
              title: 'Event not found',
              message:
                  'This event is unavailable or outside your administrative scope.',
            );
          }
          return _EventDetail(event: event, onReview: () => _review(event));
        },
      ),
    ),
  );
}

String _contextLabel(String key) {
  const labels = {
    'active': 'Now active',
    'previousObservedActive': 'Previously observed active',
    'role': 'New role',
    'status': 'New status',
    'auditLogging': 'New audit collection',
    'previousAuditLogging': 'Previous audit collection',
    'authenticatedAt': 'Verified authentication time',
  };
  if (labels.containsKey(key)) return labels[key]!;
  final spaced = key.replaceAllMapped(
    RegExp('[A-Z]'),
    (match) => ' ${match[0]!.toLowerCase()}',
  );
  return spaced[0].toUpperCase() + spaced.substring(1);
}

String _contextValue(String key, Object? value) {
  // Recorded as empty, such as a removed team. That is part of the record.
  if (value == null) return 'None';
  if (value is bool) return value ? 'Yes' : 'No';
  if ([
    'authenticatedAt',
    'observedAt',
    'failedSince',
    'from',
    'to',
  ].contains(key)) {
    final text = value.toString();
    final time = RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(text)
        ? DateTime.tryParse(text)
        : null;
    return time == null ? 'Not recorded' : formatCivicFullMoment(time);
  }
  if (key.toLowerCase().endsWith('region')) {
    return auditRegion(value.toString()) ?? value.toString();
  }
  return auditWords(value.toString());
}

class _EventDetail extends StatelessWidget {
  const _EventDetail({required this.event, required this.onReview});

  final AuditEvent event;
  final VoidCallback onReview;

  /// Content at least this wide shows two columns (Figma 8:383).
  static const double _twoColumns = 760;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= _twoColumns;
      final cards = [
        CompactFacts(
          title: 'Actor',
          facts: [
            CompactFact('Name', event.actor),
            CompactFact('Role at the time', switch (event.fields['actorRole']) {
              null => null,
              final role => auditRoles[role] ?? auditWords(role),
            }),
            CompactFact(
              'Actor ID',
              event.fields['actorPublicId'] ?? event.fields['actorId'],
              copyable: true,
            ),
            if (event.fields['actorPublicId'] != null)
              CompactFact(
                'Account ID',
                event.fields['actorId'],
                copyable: true,
              ),
          ],
        ),
        CompactFacts(
          title: 'Where',
          info:
              "The place recorded with the event, not the actor's current assignment.",
          facts: [
            CompactFact('Region', event.regionLabel),
            CompactFact('Assembly', event.assemblyLabel),
          ],
        ),
        CompactFacts(
          title: 'Target',
          facts: [
            CompactFact('Type', switch (event.fields['subjectType']) {
              null => null,
              final type => auditWords(type),
            }),
            CompactFact('Reference', event.fields['subjectId'], copyable: true),
          ],
        ),
        CompactFacts(
          title: 'Record',
          facts: [
            CompactFact('Event ID', event.id, copyable: true),
            CompactFact('Action', event.action, copyable: true),
            CompactFact(
              'Outcome',
              auditOutcomes[event.outcome],
              info: event.outcome == 'UNKNOWN'
                  ? 'The outcome was not established. This record does not prove the action succeeded.'
                  : null,
            ),
            CompactFact('Recorded at (UTC)', _utc(event.item.timestamp)),
          ],
        ),
      ];
      final recorded = CompactFacts(
        title: 'Recorded context',
        collapsible: !wide,
        info:
            event.context.keys.any((key) => key.startsWith('previousObserved'))
            ? 'Earlier values are what the server read before this change. Another update may have happened before it was saved.'
            : null,
        facts: [
          for (final entry in event.context.entries)
            CompactFact(
              _contextLabel(entry.key),
              _contextValue(entry.key, entry.value),
            ),
        ],
      );
      final main = [
        _Summary(event: event),
        if (event.requiresFollowUp) _AlertCard(wide: wide, onReview: onReview),
      ];
      return ListView(
        key: const PageStorageKey('audit-event-detail'),
        padding: EdgeInsets.fromLTRB(
          AppSpacing.md,
          WideContent.topOf(context),
          AppSpacing.md,
          AppSpacing.xl,
        ),
        children: wide
            ? [
                WideSplitLayout(
                  breakpoint: _twoColumns - AppSpacing.md * 2,
                  gap: AppSpacing.lg,
                  primary: _spaced([...main, recorded]),
                  secondary: _spaced(cards),
                ),
              ]
            : _spaced([...main, ...cards, recorded]),
      );
    },
  );

  static List<Widget> _spaced(List<Widget> children) => [
    for (var i = 0; i < children.length; i++) ...[
      if (i > 0) const SizedBox(height: AppSpacing.md),
      children[i],
    ],
  ];

  static String _utc(DateTime value) =>
      value.toUtc().toIso8601String().substring(0, 19).replaceFirst('T', ' ');
}

class _Summary extends StatelessWidget {
  const _Summary({required this.event});

  final AuditEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.xs + 2,
            runSpacing: AppSpacing.xs,
            children: auditSummaryTags(event),
          ),
          const SizedBox(height: AppSpacing.sm),
          Semantics(
            header: true,
            child: Text(event.item.title, style: theme.textTheme.headlineSmall),
          ),
          if (event.item.description.trim().isNotEmpty) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              event.item.description,
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          CompactIconLine(
            icon: AppIcons.eta,
            text: formatCivicFullMoment(event.item.timestamp),
          ),
        ],
      ),
    );
  }
}

/// The server opened an alert for this event. Phones make the whole card the
/// button; wide screens give it one.
class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.wide, required this.onReview});

  final bool wide;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final amber = AppSemanticColors.of(context).warningText;
    final body = Padding(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Row(
        children: [
          Icon(AppIcons.warning, size: AppIconSize.md, color: amber),
          const SizedBox(width: AppSpacing.sm + AppSpacing.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'This event opened an alert',
                  style: theme.textTheme.labelLarge,
                ),
                Text(
                  'Acknowledge or resolve it in Alerts.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          if (wide)
            PressScale(
              child: FilledButton(
                onPressed: onReview,
                child: const Text('Review alert follow-up'),
              ),
            )
          else
            Icon(
              AppIcons.chevronRight,
              size: AppIconSize.md,
              color: theme.colorScheme.onSurface,
            ),
        ],
      ),
    );
    return CompactCard(
      padding: EdgeInsets.zero,
      borderColor: amber,
      child: wide
          ? body
          : Semantics(
              button: true,
              child: InkWell(onTap: onReview, child: body),
            ),
    );
  }
}

class _DetailState extends StatelessWidget {
  const _DetailState({required this.title, required this.message});
  final String title, message;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.all(AppSpacing.md),
    child: AppStateMessage(
      icon: AppIcons.warning,
      badgeColor: AppColors.error,
      title: title,
      message: message,
    ),
  );
}
