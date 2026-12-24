import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../../core/theme/app_radius.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../models/report_status.dart';
import '../../../services/api_client.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/confirm_dialog.dart';
import '../../../widgets/report_detail.dart';
import '../../../widgets/report_location_map_screen.dart';
import '../../../widgets/report_rows.dart';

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
    this.latitude,
    this.longitude,
    this.photoUrl,
  });

  final String id, reference, title;
  final ReportStatus status;
  final int distanceMeters;
  final int? daysApart;
  final DateTime? resolvedAt;
  final double? latitude, longitude;

  /// The other report's first photo.
  final String? photoUrl;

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
    final photo = raw['firstPhotoUrl'];
    return DuplicateSuggestion(
      id: id,
      reference: reference,
      title: title,
      status: status,
      distanceMeters: distance.round(),
      daysApart: days is int ? days : null,
      resolvedAt: resolved is String ? DateTime.tryParse(resolved) : null,
      latitude: _number(raw['latitude']),
      longitude: _number(raw['longitude']),
      photoUrl: photo is String && photo.trim().isNotEmpty
          ? ApiClient.assetUrl(photo.trim())
          : null,
    );
  }

  static double? _number(Object? value) =>
      value is num ? value.toDouble() : null;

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
      fixed != null ? 'Fixed on ${formatCivicShortDay(fixed)}' : status.label,
    );
    return parts.join(' · ');
  }
}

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

  /// The one whose map is open.
  String? _map;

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
        for (final (index, item) in _items.indexed)
          Padding(
            padding: EdgeInsets.only(top: index == 0 ? 0 : AppSpacing.sm),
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
                    if (item.photoUrl case final photo?)
                      ReportPhoto(
                        photo,
                        size: 200,
                        // No empty box for a photo that can't be read.
                        missing: const SizedBox.shrink(),
                        frame: (image) => Padding(
                          padding: const EdgeInsets.only(top: AppSpacing.sm),
                          child: Semantics(
                            image: true,
                            label: 'First photo of ${item.reference}',
                            child: ClipRRect(
                              borderRadius: AppRadius.allSm,
                              child: SizedBox(
                                height: 140,
                                width: double.infinity,
                                child: image,
                              ),
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: AppSpacing.sm),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.xs,
                      alignment: WrapAlignment.end,
                      children: [
                        if (widget.canAct)
                          PressScale(
                            child: TextButton(
                              style: _dense,
                              onPressed: _busy ? null : () => _dismiss(item),
                              child: const Text('Different issue'),
                            ),
                          ),
                        PressScale(
                          child: TextButton(
                            style: _dense,
                            onPressed: _busy
                                ? null
                                : () => setState(
                                    () =>
                                        _map = _map == item.id ? null : item.id,
                                  ),
                            child: Text(
                              _map == item.id ? 'Hide map' : 'View on map',
                            ),
                          ),
                        ),
                        if (widget.canAct)
                          PressScale(
                            child: FilledButton(
                              style: _dense,
                              onPressed: _busy ? null : () => _combine(item),
                              child: const Text('Same issue: combine'),
                            ),
                          ),
                      ],
                    ),
                    if (_map == item.id) ...[
                      const SizedBox(height: AppSpacing.sm),
                      if (ReportLocationMapScreen.valid(
                        item.latitude,
                        item.longitude,
                      ))
                        Semantics(
                          image: true,
                          label: 'Map preview of ${item.title}',
                          child: ReportMapPreview(
                            latitude: item.latitude!,
                            longitude: item.longitude!,
                          ),
                        )
                      else
                        Text(
                          'No map location was captured for this report.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: muted,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        if (_error != null) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
      ],
    );
    return widget.wrap?.call(body) ?? body;
  }
}

/// "Combined with CV-xxxx", with an officer's undo for 7 days.
class CombinedNotice extends StatefulWidget {
  const CombinedNotice({
    super.key,
    required this.reportId,
    this.reference,
    this.combinedAt,
    this.onUndone,
    this.loadReference,
    this.undo,
  });

  final String reportId;

  /// The report it was combined into. Lists don't carry it, so it is looked
  /// up when missing.
  final String? reference;
  final DateTime? combinedAt;
  final Future<void> Function()? onUndone;
  final Future<String?> Function(String id)? loadReference;
  final Future<void> Function(String id)? undo;

  @override
  State<CombinedNotice> createState() => _CombinedNoticeState();
}

class _CombinedNoticeState extends State<CombinedNotice> {
  static const _undoFor = Duration(days: 7);

  late String? _reference = widget.reference;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (_reference == null) _load();
  }

  Future<void> _load() async {
    try {
      final reference =
          await (widget.loadReference ??
              (id) async {
                final report = await ApiClient.instance.getReport(
                  id,
                  idToken: await _token(),
                );
                final original = report['combinedInto'];
                return original is Map
                    ? original['publicReference'] as String?
                    : null;
              })(widget.reportId);
      if (mounted) setState(() => _reference = reference);
    } catch (_) {
      // The notice still says it was combined, and can still be undone.
    }
  }

  Future<void> _undo() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? failure;
    try {
      await (widget.undo ??
          (id) async => ApiClient.instance.undoCombine(
            id,
            idToken: await _token(),
          ))(widget.reportId);
    } on ApiException catch (error) {
      failure = error.message;
    } catch (_) {
      failure = 'The combine could not be undone.';
    }
    if (failure == null) await widget.onUndone?.call();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = failure;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final at = widget.combinedAt;
    final canUndo = at != null && DateTime.now().difference(at) <= _undoFor;
    final style = theme.textTheme.bodyMedium;
    return Semantics(
      container: true,
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: AppRadius.allMd,
          color: theme.colorScheme.primary.withValues(alpha: .1),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: 'Combined with ${_reference ?? 'another report'}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    TextSpan(
                      text:
                          '${at == null ? '' : ' on ${formatCivicShortDay(at)}'}. '
                          'Its reporter follows that report.',
                    ),
                  ],
                ),
                style: style,
              ),
              if (canUndo)
                PressScale(
                  child: TextButton(
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _busy ? null : _undo,
                    child: Text(_busy ? 'Undoing…' : 'Undo combine'),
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
          ),
        ),
      ),
    );
  }
}
