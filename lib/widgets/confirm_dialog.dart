import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../services/app_haptics.dart';
import 'glass_dialog_backdrop.dart';
import 'package:civic_voice/core/widgets/press_scale.dart';

/// Shows a confirm/cancel [AlertDialog] and resolves to whether the user
/// confirmed — `false` for both "Cancel" and dismissing the dialog (tap
/// outside, back button), so callers never need to distinguish the two.
///
/// Global (`lib/widgets/`), not module-scoped: important-action
/// confirmation applies the same way across every module, not just
/// System Administrator. [destructive] fills the confirm button with the
/// error red and white ink for actions that remove access or apply changes
/// that are hard to walk back (deactivating an account, saving
/// platform-wide settings) — leave it false for lower-stakes
/// confirmations (signing out). Callers never pass their own colors, so
/// every role renders the same pair in both themes.
///
/// Actions are compact and trailing: each button keeps its intrinsic width
/// and the 48px control height, and [AlertDialog]'s overflow bar stacks
/// them (still trailing-aligned) when a narrow screen or large text scale
/// leaves no room side by side. An optional [icon] sits above the title.
///
/// While the dialog animates closed, its route ignores pointer and focus
/// input (Flutter's `ModalRoute` does this during the reverse animation),
/// so a rapid second tap cannot fire a second decision.
///
/// [confirmWord] is for very sensitive actions: a field asks the user to
/// type it (any case) and the confirm button stays off until they do.
///
/// [changes] lists what moves ("From" and "To") and [quote] repeats the note
/// or reason the user typed, both above [message]. With a [confirmWord] the
/// message comes first, as on web, so the field follows the facts.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = 'Confirm',
  String cancelLabel = 'Cancel',
  bool destructive = false,
  IconData? icon,
  String? confirmWord,
  Map<String, String> changes = const {},
  String? quote,
}) async {
  final result = await showDialog<bool>(
    context: context,
    animationStyle: AppMotion.dialogAnimation(context),
    builder: (context) => GlassDialogBackdrop(
      child: _ConfirmDialog(
        title: title,
        message: message,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        destructive: destructive,
        icon: icon,
        confirmWord: confirmWord,
        changes: changes,
        quote: quote,
      ),
    ),
  );
  return result ?? false;
}

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.destructive,
    this.icon,
    this.confirmWord,
    this.changes = const {},
    this.quote,
  });

  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final bool destructive;
  final IconData? icon;
  final String? confirmWord;
  final Map<String, String> changes;
  final String? quote;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  bool get _wordMissing {
    final word = widget.confirmWord;
    if (word == null) return false;
    return _typed.text.trim().toUpperCase() != word.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.title;
    final message = widget.message;
    final confirmLabel = widget.confirmLabel;
    final cancelLabel = widget.cancelLabel;
    final destructive = widget.destructive;
    final icon = widget.icon;
    final word = widget.confirmWord;
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return AlertDialog(
      icon: icon == null
          ? null
          : _ConfirmIcon(icon: icon, destructive: destructive),
      title: Text(title),
      scrollable:
          widget.quote != null || (word != null && widget.changes.isNotEmpty),
      content: word == null
          ? widget.quote == null && widget.changes.isEmpty
                ? Text(message)
                : _ConfirmDetails(
                    changes: widget.changes,
                    quote: widget.quote,
                    message: message,
                  )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(message),
                if (widget.changes.isNotEmpty) ...[
                  const SizedBox(height: AppSpacing.md),
                  _ConfirmDetails(changes: widget.changes),
                ],
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: _typed,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    labelText: 'Type $word to confirm',
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
      actionsAlignment: MainAxisAlignment.end,
      actionsOverflowAlignment: OverflowBarAlignment.end,
      actionsOverflowButtonSpacing: AppSpacing.sm,
      actions: [
        PressScale(
          child: TextButton(
            // Dark theme keeps Cancel neutral so the gold/red confirm is the
            // single emphasized action (web confirm-dialog.css parity).
            style: isDark
                ? TextButton.styleFrom(
                    foregroundColor: theme.colorScheme.onSurface,
                  )
                : null,
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(cancelLabel),
          ),
        ),
        PressScale(
          child: FilledButton(
            style: destructive
                ? FilledButton.styleFrom(
                    backgroundColor: semantic.error,
                    foregroundColor: semantic.onError,
                  )
                : null,
            onPressed: _wordMissing
                ? null
                : () {
                    AppHaptics.activate();
                    Navigator.of(context).pop(true);
                  },
            child: Text(confirmLabel),
          ),
        ),
      ],
    );
  }
}

class _ConfirmIcon extends StatelessWidget {
  const _ConfirmIcon({required this.icon, required this.destructive});

  final IconData icon;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final semantic = AppSemanticColors.of(context);
    final hue = destructive ? semantic.error : semantic.actionFill;
    final ink = destructive ? semantic.errorText : semantic.actionText;

    return ExcludeSemantics(
      child: Container(
        width: AppIconSize.xl,
        height: AppIconSize.xl,
        decoration: BoxDecoration(
          color: hue.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: AppIconSize.standard, color: ink),
      ),
    );
  }
}

class _ConfirmDetails extends StatelessWidget {
  const _ConfirmDetails({required this.changes, this.message, this.quote});

  final Map<String, String> changes;
  final String? quote;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (changes.isNotEmpty) ...[
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppSemanticColors.of(context).iconBadgeSurface,
              borderRadius: AppRadius.allSm,
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.sm + AppSpacing.xs),
              child: Table(
                columnWidths: const {
                  0: IntrinsicColumnWidth(),
                  1: FlexColumnWidth(),
                },
                children: [
                  for (final (index, change) in changes.entries.indexed)
                    TableRow(
                      children: [
                        Padding(
                          padding: EdgeInsets.only(
                            top: index == 0 ? 0 : AppSpacing.xs,
                            right: AppSpacing.md,
                          ),
                          child: Text(change.key, style: muted),
                        ),
                        Padding(
                          padding: EdgeInsets.only(
                            top: index == 0 ? 0 : AppSpacing.xs,
                          ),
                          child: Text(
                            change.value,
                            style: change.key == 'From'
                                ? muted
                                : theme.textTheme.labelLarge,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (quote != null || message != null)
            const SizedBox(height: AppSpacing.md),
        ],
        if (quote != null) ...[
          Text('“$quote”', style: muted),
          const SizedBox(height: AppSpacing.md),
        ],
        if (message case final message?) Text(message),
      ],
    );
  }
}
