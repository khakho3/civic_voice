import 'package:civic_voice/core/widgets/press_scale.dart';
import 'package:flutter/material.dart';
import '../core/widgets/steady_keyboard.dart';

import '../core/theme/app_theme.dart';
import 'profile_action_row.dart';
import 'profile_section.dart';

const _deleteWord = 'DELETE';

/// The full written date, e.g. "Monday, 18 January 2027".
String formatDeletionDate(BuildContext context, DateTime date) {
  final local = date.toLocal();
  return MaterialLocalizations.of(context).formatFullDate(local);
}

/// Delete account for a citizen's Profile. With nothing pending it is one red
/// row that opens a sheet where the citizen types DELETE; once scheduled it
/// is a notice with the exact date and a Keep my account button.
class AccountDeletionSection extends StatefulWidget {
  const AccountDeletionSection({
    super.key,
    required this.scheduledAt,
    required this.onRequest,
    required this.onCancel,
  });

  final DateTime? scheduledAt;
  final Future<DateTime> Function() onRequest;
  final Future<void> Function() onCancel;

  @override
  State<AccountDeletionSection> createState() => _AccountDeletionSectionState();
}

class _AccountDeletionSectionState extends State<AccountDeletionSection> {
  bool _busy = false;
  String? _error;

  Future<void> _keep() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onCancel();
    } catch (_) {
      if (mounted)
        setState(() => _error = 'Could not keep your account. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _DeleteSheet(onRequest: widget.onRequest),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    final at = widget.scheduledAt;
    if (at != null) {
      return Container(
        key: const ValueKey('account-deletion-pending'),
        margin: const EdgeInsets.only(top: AppSpacing.lg),
        padding: const EdgeInsets.all(AppSpacing.md),
        decoration: BoxDecoration(
          color: semantic.errorText.withValues(alpha: 0.06),
          border: Border.all(color: semantic.errorText.withValues(alpha: 0.35)),
          borderRadius: AppRadius.allMd,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              header: true,
              child: Text(
                'Your account will be deleted on ${formatDeletionDate(context, at)}',
                style: textTheme.titleSmall,
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              'Until then everything works as normal. Keep your account to '
              'cancel the deletion.',
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                _error!,
                style: textTheme.bodySmall?.copyWith(color: semantic.errorText),
              ),
            ],
            const SizedBox(height: AppSpacing.sm),
            PressScale(child: OutlinedButton(
              onPressed: _busy ? null : _keep,
              child: Text(_busy ? 'Keeping your account…' : 'Keep my account'),
            )),
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.lg),
      child: ProfileSection(
        children: [
          ProfileActionRow(
            key: const ValueKey('account-deletion-row'),
            icon: AppIcons.delete,
            label: 'Delete account',
            destructive: true,
            onTap: _openSheet,
          ),
        ],
      ),
    );
  }
}

class _DeleteSheet extends StatefulWidget {
  const _DeleteSheet({required this.onRequest});

  final Future<DateTime> Function() onRequest;

  @override
  State<_DeleteSheet> createState() => _DeleteSheetState();
}

class _DeleteSheetState extends State<_DeleteSheet> {
  final _controller = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() => _error = null));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _matches => _controller.text.trim().toUpperCase() == _deleteWord;

  Future<void> _confirm() async {
    setState(() => _busy = true);
    try {
      await widget.onRequest();
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Could not schedule the deletion. Try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final semantic = AppSemanticColors.of(context);
    final secondary = textTheme.bodyMedium?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    return KeyboardPadding(
      child: Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        0,
        AppSpacing.md,
        AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Delete your account?', style: textTheme.titleLarge),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Your account will be deleted 30 days from today. You can cancel '
            'any time before then by keeping your account.',
            style: secondary,
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final line in const [
            'Your name, phone number and sign-in are deleted.',
            'Reports you sent stay, without your name, so assemblies can still fix them.',
            'Your reporting standing is deleted.',
          ])
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.xs),
              child: Text('•  $line', style: secondary),
            ),
          const SizedBox(height: AppSpacing.md),
          TextField(
            key: const ValueKey('account-deletion-confirm-field'),
            controller: _controller,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: 'Type $_deleteWord to confirm',
              errorText: _error,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PressScale(child: TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          )),
          PressScale(child: FilledButton(
            key: const ValueKey('account-deletion-confirm'),
            style: FilledButton.styleFrom(
              backgroundColor: semantic.errorText,
              foregroundColor: colorScheme.onError,
            ),
            onPressed: _matches && !_busy ? _confirm : null,
            child: Text(_busy ? 'Scheduling…' : 'Delete in 30 days'),
          )),
        ],
      ),
    ));
  }
}
