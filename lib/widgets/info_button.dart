import 'dart:async';

import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/theme/app_theme.dart';
import 'breathing_dot.dart';
import 'civic_bottom_sheet.dart';

/// One shared way to keep secondary explanations off the page.
///
/// Phones: the text opens in the shared bottom sheet (drag or Back to close).
/// Tablets and wider: a small popover anchored to the icon. The help is one to
/// a few sentences about the thing next to it, so a popover keeps the reader in
/// place without dimming the page. Errors and required instructions stay on the
/// page.
class InfoButton extends StatefulWidget {
  const InfoButton({
    super.key,
    required this.title,
    required this.message,
    this.items = const <String>[],
    this.tooltip,
    this.newKey,
  });

  final String title;
  final String message;
  final List<String> items;
  final String? tooltip;

  /// Puts a breathing dot on the icon until the help is opened once on this
  /// device. Only for help everyone should read, so the dot keeps its meaning.
  final String? newKey;

  /// Tests turn the dot off by default: it never stops moving, so
  /// `pumpAndSettle` would never finish.
  @visibleForTesting
  static bool showsNew = true;

  @override
  State<InfoButton> createState() => _InfoButtonState();
}

class _InfoButtonState extends State<InfoButton> {
  final OverlayPortalController _popover = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _buttonFocus = FocusNode(debugLabel: 'InfoButton');
  final Object _tapGroup = Object();
  bool _unread = false;

  String get _seenKey => 'info_seen_${widget.newKey}';

  @override
  void initState() {
    super.initState();
    if (widget.newKey != null && InfoButton.showsNew) _checkUnread();
  }

  Future<void> _checkUnread() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool(_seenKey) ?? false;
      if (mounted && !seen) setState(() => _unread = true);
    } catch (_) {
      // No dot is better than one that never goes away.
    }
  }

  Future<void> _markRead() async {
    if (!_unread) return;
    setState(() => _unread = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_seenKey, true);
    } catch (_) {
      // It shows again next time.
    }
  }

  @override
  void dispose() {
    _buttonFocus.dispose();
    super.dispose();
  }

  void _close() {
    if (!_popover.isShowing) return;
    _popover.hide();
    setState(() {});
    _buttonFocus.requestFocus();
  }

  Future<void> _open() async {
    unawaited(_markRead());
    if (!context.isTabletLayout) {
      await showCivicBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (sheetContext) => Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.lg,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                widget.title,
                style: Theme.of(sheetContext).textTheme.titleLarge,
              ),
              const SizedBox(height: AppSpacing.sm),
              _InfoBody(message: widget.message, items: widget.items),
              const SizedBox(height: AppSpacing.md),
              PressScale(
                child: TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      );
      return;
    }
    if (_popover.isShowing) {
      _close();
    } else {
      _popover.show();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final open = _popover.isShowing;
    final button = IconButton(
      focusNode: _buttonFocus,
      onPressed: _open,
      tooltip: open
          ? null
          : '${widget.tooltip ?? 'About ${widget.title}'}'
                '${_unread ? ', new' : ''}',
      isSelected: open,
      iconSize: AppIconSize.md,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      constraints: const BoxConstraints.tightFor(
        width: AppDimensions.controlHeightStandard,
        height: AppDimensions.controlHeightStandard,
      ),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(AppIcons.info),
          if (_unread)
            const Positioned(
              top: -4,
              right: -4,
              child: BreathingDot(
                color: AppColors.primary,
                size: 8,
                halo: (from: 0.15, to: 0.45, still: 0.3),
              ),
            ),
        ],
      ),
    );

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _popover,
        overlayChildBuilder: (_) => CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: Alignment.bottomLeft,
          followerAnchor: Alignment.topLeft,
          offset: const Offset(0, AppSpacing.xs),
          child: Align(
            alignment: Alignment.topLeft,
            child: TapRegion(
              groupId: _tapGroup,
              onTapOutside: (_) => _close(),
              child: CallbackShortcuts(
                bindings: {
                  const SingleActivator(LogicalKeyboardKey.escape): _close,
                },
                child: FocusScope(
                  autofocus: true,
                  child: _InfoPopover(
                    title: widget.title,
                    message: widget.message,
                    items: widget.items,
                    onClose: _close,
                  ),
                ),
              ),
            ),
          ),
        ),
        child: TapRegion(
          groupId: _tapGroup,
          child: Semantics(button: true, expanded: open, child: button),
        ),
      ),
    );
  }
}

class _InfoPopover extends StatelessWidget {
  const _InfoPopover({
    required this.title,
    required this.message,
    required this.items,
    required this.onClose,
  });

  final String title;
  final String message;
  final List<String> items;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: title,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: Material(
          color: theme.colorScheme.surface,
          elevation: 6,
          shadowColor: Colors.black26,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.xs,
              AppSpacing.md,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(title, style: theme.textTheme.titleSmall),
                    ),
                    IconButton(
                      onPressed: onClose,
                      tooltip: 'Close',
                      icon: const Icon(AppIcons.close),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpacing.sm),
                  child: _InfoBody(message: message, items: items),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InfoBody extends StatelessWidget {
  const _InfoBody({required this.message, required this.items});

  final String message;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium?.copyWith(
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(message, style: style),
        if (items.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.sm),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        color: AppSemanticColors.of(context).actionText,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(child: Text(item, style: style)),
                ],
              ),
            ),
        ],
      ],
    );
  }
}
