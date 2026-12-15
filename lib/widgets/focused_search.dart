import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/theme/app_theme.dart';
import '../services/app_cache_service.dart';
import '../services/app_haptics.dart';
import 'confirm_dialog.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';

/// One row in a focused-search result list.
@immutable
class FocusedSearchResult {
  const FocusedSearchResult({
    required this.title,
    this.subtitle,
    this.trailing,
    this.onSelected,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Opens the result. Null renders a static, non-interactive row (e.g.
  /// Ministry's read-only results).
  final VoidCallback? onSelected;
}

/// Screen-specific matching: returns the rows for a non-empty [query]. The
/// screen decides whether its active filter chips apply.
typedef FocusedSearchResultsBuilder =
    List<FocusedSearchResult> Function(String query);

List<FocusedSearchResult> emptySearchResults(String query) => const [];

/// Opens the shared focused-search mode (F03) over the current screen and
/// resolves to the query the person submitted, or null if they closed it.
///
/// * A dedicated full-screen surface hides the underlying screen. Close,
///   Back and Escape dismiss it without moving the list underneath.
/// * With an empty query it lists this screen's recent searches
///   ([screenKey] scopes them) with per-entry removal and a Clear that
///   confirms first. History is recorded on submit and on result
///   activation — never per keystroke — trimmed and case-insensitively
///   de-duplicated.
/// * The list underneath is untouched, so its scroll position survives any
///   number of open/close cycles. Open it from a [SearchTriggerField] (not an
///   editable field) so closing never refocuses a text field and reopens
///   the keyboard.
/// * One short fade/settle; none under reduced motion.
Future<String?> showFocusedSearch(
  BuildContext context, {
  required String screenKey,
  required String hintText,
  required FocusedSearchResultsBuilder results,
  String initialQuery = '',
}) {
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Close search',
    barrierColor: AppColors.scrimStrong.withValues(alpha: 0.48),
    transitionDuration: AppMotion.duration(context, AppMotionDuration.standard),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: CurvedAnimation(
        parent: animation,
        curve: AppMotionCurve.decelerate,
      ),
      child: child,
    ),
    pageBuilder: (context, _, _) => FocusedSearchPanel(
      screenKey: screenKey,
      hintText: hintText,
      results: results,
      initialQuery: initialQuery,
    ),
  );
}

/// The panel [showFocusedSearch] presents; public for tests and previews.
class FocusedSearchPanel extends StatefulWidget {
  const FocusedSearchPanel({
    super.key,
    required this.screenKey,
    required this.hintText,
    required this.results,
    this.initialQuery = '',
  });

  final String screenKey;
  final String hintText;
  final FocusedSearchResultsBuilder results;
  final String initialQuery;

  @override
  State<FocusedSearchPanel> createState() => _FocusedSearchPanelState();
}

class _FocusedSearchPanelState extends State<FocusedSearchPanel> {
  late final TextEditingController _query = TextEditingController(
    text: widget.initialQuery,
  );
  late List<String> _history = AppCacheService.instance.searchHistory(
    widget.screenKey,
  );

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _submit(String value) async {
    final term = value.trim();
    if (term.isNotEmpty) {
      await AppCacheService.instance.recordSearch(widget.screenKey, term);
    }
    if (mounted) Navigator.of(context).pop(term);
  }

  Future<void> _activate(FocusedSearchResult result) async {
    final select = result.onSelected;
    if (select == null) return;
    AppHaptics.activate();
    await AppCacheService.instance.recordSearch(widget.screenKey, _query.text);
    if (!mounted) return;
    Navigator.of(context).pop();
    select();
  }

  Future<void> _remove(String entry) async {
    final next = await AppCacheService.instance.removeSearch(
      widget.screenKey,
      entry,
    );
    if (mounted) setState(() => _history = next);
  }

  Future<void> _clearAll() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Clear recent searches?',
      message: 'Your recent searches on this screen will be removed.',
      confirmLabel: 'Clear',
      destructive: true,
    );
    if (!confirmed) return;
    await AppCacheService.instance.clearSearchHistory(widget.screenKey);
    if (mounted) setState(() => _history = const []);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final query = _query.text.trim();
    OutlineInputBorder border(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(999),
          borderSide: BorderSide(color: color, width: width),
        );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Scaffold(
        backgroundColor: colors.surface,
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppDimensions.maxContentWidth,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: TextField(
                      controller: _query,
                      autofocus: true,
                      textInputAction: TextInputAction.search,
                      style: theme.textTheme.bodyMedium,
                      decoration: InputDecoration(
                        hintText: widget.hintText,
                        isDense: true,
                        filled: true,
                        fillColor: colors.surface,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        border: border(colors.outline),
                        enabledBorder: border(colors.outline),
                        focusedBorder: border(
                          AppSemanticColors.of(context).actionText,
                          2,
                        ),
                        prefixIcon: const Icon(
                          AppIcons.search,
                          size: AppIconSize.md,
                        ),
                        suffixIcon: IconButton(
                          tooltip: 'Close search',
                          icon: const Icon(
                            AppIcons.close,
                            size: AppIconSize.md,
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      onChanged: (_) => setState(() {}),
                      onSubmitted: _submit,
                    ),
                  ),
                  Expanded(
                    child: query.isEmpty
                        ? _HistoryList(
                            history: _history,
                            onPick: (entry) {
                              _query.text = entry;
                              _query.selection = TextSelection.collapsed(
                                offset: entry.length,
                              );
                              setState(() {});
                            },
                            onRemove: _remove,
                            onClear: _clearAll,
                          )
                        : _ResultList(
                            query: query,
                            results: widget.results(query),
                            onActivate: _activate,
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({
    required this.history,
    required this.onPick,
    required this.onRemove,
    required this.onClear,
  });

  final List<String> history;
  final ValueChanged<String> onPick;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    if (history.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Text(
          'Your recent searches will appear here.',
          style: textTheme.bodyMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.sm,
            AppSpacing.xs,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Recent searches',
                    style: textTheme.bodySmall?.copyWith(
                      fontWeight: AppFontWeight.medium,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              PressScale(child: TextButton(onPressed: onClear, child: const Text('Clear'))),
            ],
          ),
        ),
        for (final entry in history)
          ListTile(
            leading: Icon(
              AppIcons.recentSearch,
              size: AppIconSize.md,
              color: colorScheme.onSurfaceVariant,
            ),
            title: Text(entry, maxLines: 1, overflow: TextOverflow.ellipsis),
            onTap: () => onPick(entry),
            trailing: IconButton(
              tooltip: 'Remove "$entry" from recent searches',
              icon: Icon(
                AppIcons.close,
                size: AppIconSize.sm,
                color: colorScheme.onSurfaceVariant,
              ),
              onPressed: () => onRemove(entry),
            ),
          ),
      ],
    );
  }
}

class _ResultList extends StatelessWidget {
  const _ResultList({
    required this.query,
    required this.results,
    required this.onActivate,
  });

  final String query;
  final List<FocusedSearchResult> results;
  final ValueChanged<FocusedSearchResult> onActivate;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    if (results.isEmpty) {
      return Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Text(
            'No results for "$query".',
            style: textTheme.bodyMedium?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final result = results[index];
        return ListTile(
          title: Text(result.title),
          subtitle: result.subtitle == null
              ? null
              : Text(
                  result.subtitle!,
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
          trailing:
              result.trailing ??
              (result.onSelected == null
                  ? null
                  : Icon(
                      AppIcons.chevronRight,
                      size: AppIconSize.sm,
                      color: colorScheme.onSurfaceVariant,
                    )),
          onTap: result.onSelected == null ? null : () => onActivate(result),
        );
      },
    );
  }
}

/// A search field that is really a button: it opens [showFocusedSearch]
/// instead of taking focus itself, so Back/Close from the focused mode can
/// never refocus an editable field. Shows the active query, with a clear
/// action, when one is applied.
class SearchTriggerField extends StatelessWidget {
  const SearchTriggerField({
    super.key,
    required this.hintText,
    required this.onOpen,
    this.query = '',
    this.onClear,
    this.compact = false,
    this.enabled = true,
  });

  final String hintText;
  final VoidCallback onOpen;

  /// The applied query; empty shows [hintText].
  final String query;

  /// Clears the applied query; shown only while [query] is non-empty.
  final VoidCallback? onClear;

  /// Icon-only trigger for the collapsed filter rail.
  final bool compact;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final hasQuery = query.trim().isNotEmpty;

    if (compact) {
      return IconButton(
        tooltip: hasQuery ? 'Search: $query' : hintText,
        icon: const Icon(AppIcons.search, size: AppIconSize.md),
        onPressed: enabled ? onOpen : null,
      );
    }

    // Button semantics without excluding children, so the Clear action
    // stays reachable for screen readers.
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: colorScheme.surface,
        shape: StadiumBorder(side: BorderSide(color: colorScheme.outline)),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: enabled ? onOpen : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.only(left: AppSpacing.md),
              child: Row(
                children: [
                  Icon(
                    AppIcons.search,
                    size: AppIconSize.md,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      hasQuery ? query : hintText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: hasQuery
                            ? colorScheme.onSurface
                            : colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (hasQuery && onClear != null)
                    IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(AppIcons.close, size: AppIconSize.sm),
                      onPressed: enabled ? onClear : null,
                    )
                  else
                    const SizedBox(width: AppSpacing.md),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
