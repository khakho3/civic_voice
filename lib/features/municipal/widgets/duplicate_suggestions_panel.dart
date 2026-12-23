import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../models/report_status.dart';
import '../../../services/api_client.dart';
import '../../../widgets/confirm_dialog.dart';

/// One possible original for the report under review (API #20).
class DuplicateSuggestion {
  const DuplicateSuggestion({
    required this.id,
    required this.reference,
    required this.title,
    required this.status,
    required this.distanceMeters,
    this.daysApart,
    this.resolvedAt,
  });

  final String id, reference, title;
  final ReportStatus status;
  final int distanceMeters;
  final int? daysApart;
  final DateTime? resolvedAt;

  static DuplicateSuggestion? fromApi(Map<String, dynamic> raw) {
    final id = raw['id'], reference = raw['publicReference'];
    final title = raw['title'], distance = raw['distanceMeters'];
    if (id is! String ||
        id.isEmpty ||
        reference is! String ||
        title is! String ||
        distance is! num ||
        raw['status'] is! String) {
      return null;
    }
    final ReportStatus status;
    try {
      status = ReportStatus.fromApi(raw['status'] as String);
    } on FormatException {
      return null;
    }
    if (status == ReportStatus.rejected) return null;
    final days = raw['daysApart'];
    final resolved = raw['resolvedAt'];
    return DuplicateSuggestion(
      id: id,
      reference: reference,
      title: title,
      status: status,
      distanceMeters: distance.round(),
      daysApart: days is int ? days : null,
      resolvedAt: resolved is String
          ? DateTime.tryParse(resolved)?.toLocal()
          : null,
    );
  }

  String get meta {
    final parts = [reference, '$distanceMeters m apart'];
    final days = daysApart;
    if (days != null) {
      parts.add(
        days == 0 ? 'same day' : '$days ${days == 1 ? 'day' : 'days'} apart',
      );
    }
    final fixed = resolvedAt;
    parts.add(
      fixed != null
          ? 'Fixed on ${fixed.day} ${_months[fixed.month - 1]}'
          : status.label,
    );
    return parts.join(' · ');
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

typedef DuplicateLoader =
    Future<List<Map<String, dynamic>>> Function(String id);
typedef DuplicateAction = Future<void> Function(String id, String otherId);

Future<String> _token() async {
  final token = await FirebaseAuth.instance.currentUser?.getIdToken();
  if (token == null) {
    throw const ApiException(statusCode: 401, message: 'Sign in required');
  }
  return token;
}

/// Officer's "Possible duplicates" on Report Review. Shows nothing when there
/// are none. Only the reviewing officer can combine or dismiss.
class DuplicateSuggestionsPanel extends StatefulWidget {
  const DuplicateSuggestionsPanel({
    super.key,
    required this.reportId,
    required this.canAct,
    this.onCombined,
    this.loader,
    this.dismiss,
    this.combine,
    this.wrap,
  });

  final String reportId;
  final bool canAct;
  final VoidCallback? onCombined;
  final DuplicateLoader? loader;
  final DuplicateAction? dismiss, combine;

  /// Puts the panel in the screen's own section card.
  final Widget Function(Widget child)? wrap;

  @override
  State<DuplicateSuggestionsPanel> createState() =>
      _DuplicateSuggestionsPanelState();
}

class _DuplicateSuggestionsPanelState extends State<DuplicateSuggestionsPanel> {
  List<DuplicateSuggestion> _items = const [];
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final rows =
          await (widget.loader ??
              (id) async => ApiClient.instance.duplicateSuggestions(
                id,
                idToken: await _token(),
              ))(widget.reportId);
      if (!mounted) return;
      setState(
        () => _items = rows
            .map(DuplicateSuggestion.fromApi)
            .whereType<DuplicateSuggestion>()
            .take(5)
            .toList(),
      );
    } catch (_) {
      // Suggestions are optional help; the review works without them.
    }
  }

  Future<void> _run(Future<void> Function() action, VoidCallback after) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) after();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'That could not be saved. Reload and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _dismiss(DuplicateSuggestion item) => _run(
    () async =>
        (widget.dismiss ??
        (id, other) async => ApiClient.instance.dismissDuplicate(
          id,
          other,
          idToken: await _token(),
        ))(widget.reportId, item.id),
    () => setState(
      () => _items = _items.where((other) => other.id != item.id).toList(),
    ),
  );

  Future<void> _combine(DuplicateSuggestion item) async {
    final accepted = await showConfirmDialog(
      context,
      title: 'Combine with ${item.reference}?',
      message:
          'This report closes as a duplicate. Its reporter follows the '
          'original and gets its updates. You can undo this for 7 days.',
      confirmLabel: 'Combine',
    );
    if (!mounted || !accepted) return;
    await _run(
      () async =>
          (widget.combine ??
          (id, other) async => ApiClient.instance.combineReport(
            id,
            other,
            idToken: await _token(),
          ))(widget.reportId, item.id),
      () => widget.onCombined?.call(),
    );
  }

  static final _dense = ButtonStyle(
    minimumSize: const WidgetStatePropertyAll(Size(0, 40)),
    padding: const WidgetStatePropertyAll(
      EdgeInsets.symmetric(horizontal: AppSpacing.md),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty && _error == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final body = Column(
      key: const ValueKey('duplicate-suggestions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Nearby reports that may be the same issue. Nothing is combined '
          'unless you choose it.',
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final item in _items)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: AppRadius.allMd,
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.sm + 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(item.title, style: theme.textTheme.titleMedium),
                    const SizedBox(height: 2),
                    Text(
                      item.meta,
                      style: theme.textTheme.bodySmall?.copyWith(color: muted),
                    ),
                    if (widget.canAct) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        alignment: WrapAlignment.end,
                        children: [
                          PressScale(
                            child: TextButton(
                              style: _dense,
                              onPressed: _busy ? null : () => _dismiss(item),
                              child: const Text('Different issue'),
                            ),
                          ),
                          PressScale(
                            child: FilledButton(
                              style: _dense,
                              onPressed: _busy ? null : () => _combine(item),
                              child: const Text('Same issue: combine'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (_error != null)
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    );
    return widget.wrap?.call(body) ?? body;
  }
}
