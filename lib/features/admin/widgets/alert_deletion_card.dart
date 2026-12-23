import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/api_client.dart';
import '../../../utils/civic_date.dart';
import '../../../widgets/app_message.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/confirm_dialog.dart';
import '../models/admin_alert_deletion.dart';

/// What is left decides the words. Kept the same as the web's
/// AlertDeletionCard.jsx; change both together.
typedef _Step = ({
  String left,
  String button,
  String title,
  String deleted,
  String kept,
  String done,
  String failed,
});

const _data = (
  left: 'Account data and sign-in',
  button: 'Delete account',
  title: 'Delete this account?',
  deleted:
      'Name, contact details, sign-in, reporting standing, notifications, confirmations of other reports, and where their reports were sent from.',
  kept:
      'Reports with their photos, and past System Activity entries. Both without the name.',
  done: 'Account deleted.',
  failed: 'The account data is still there. The alert stays open.',
);

const _signIn = (
  left: 'Sign-in only',
  button: 'Delete sign-in',
  title: 'Delete this sign-in?',
  deleted: 'The sign-in. The rest of the account is already deleted.',
  kept: 'Past entries in System Activity.',
  done: 'Sign-in deleted.',
  failed: 'The sign-in is still there. The alert stays open.',
);

/// A failed account deletion and the way to finish it, above the follow-up.
class AlertDeletionCard extends StatefulWidget {
  const AlertDeletionCard({
    super.key,
    required this.deletion,
    required this.delete,
    required this.reload,
    this.enabled = true,
    this.onBusy,
    this.onDeleted,
  });

  final AdminAlertDeletion deletion;

  /// Asks the server to finish the deletion and returns its answer.
  final Future<Map<String, dynamic>> Function() delete;

  /// Reads the alert again; what the server says wins over this card.
  final Future<void> Function() reload;
  final bool enabled;
  final ValueChanged<bool>? onBusy;
  final VoidCallback? onDeleted;

  @override
  State<AlertDeletionCard> createState() => _AlertDeletionCardState();
}

enum _Failure { again, unconfirmed }

class _AlertDeletionCardState extends State<AlertDeletionCard> {
  bool _asking = false, _deleting = false;
  _Failure? _failure;

  Future<void> _delete(_Step step) async {
    if (_asking || !widget.enabled) return;
    setState(() => _asking = true);
    widget.onBusy?.call(true);
    try {
      final confirmed = await showConfirmDialog(
        context,
        title: step.title,
        message: "This can't be undone. The phone number can register again.",
        changes: {
          'Account': widget.deletion.accountId,
          'Deleted': step.deleted,
          'Kept': step.kept,
        },
        confirmLabel: step.button,
        destructive: true,
        confirmWord: 'DELETE',
      );
      if (!confirmed || !mounted) return;
      setState(() {
        _deleting = true;
        _failure = null;
      });
      _Failure? failure;
      var kept = false;
      try {
        final answer = AdminAlertDeletion.parse(
          (await widget.delete())['deletion'],
        );
        if (answer?.status != 'DONE') failure = _Failure.unconfirmed;
      } catch (error) {
        final code = error is ApiException ? error.statusCode : null;
        // 409: the account was kept, which the alert itself says once read
        // again. 502 is the server saying it failed again.
        kept = code == 409;
        failure = code == 502 ? _Failure.again : _Failure.unconfirmed;
      }
      if (!mounted) return;
      if (failure == null) {
        showAppMessage(context, step.done, tone: AppMessageTone.success);
        widget.onDeleted?.call();
      }
      setState(() => _failure = kept ? null : failure);
      await widget.reload();
    } finally {
      if (mounted) {
        widget.onBusy?.call(false);
        setState(() => _asking = _deleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final deletion = widget.deletion;
    final step = switch (deletion.left) {
      'DATA' => _data,
      'SIGN_IN' => _signIn,
      _ => null,
    };
    final semantic = AppSemanticColors.of(context);
    final tried = deletion.lastAttemptAt, finished = deletion.finishedAt;
    return CompactCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: Semantics(
                  header: true,
                  child: Text(
                    'Account deletion',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ),
              const CompactInfo(
                title: 'Account deletion',
                message:
                    'CivicVoice tries again every day. This alert resolves by itself once the deletion has finished.',
              ),
            ],
          ),
          CompactFactRows(
            facts: [
              CompactFact('Account', deletion.accountId),
              if (step != null) ...[
                CompactFact('Still to delete', step.left),
                CompactFact(
                  'Last tried',
                  tried == null ? null : formatCivicFullMoment(tried),
                ),
              ] else ...[
                CompactFact(
                  'Result',
                  deletion.status == 'DONE' ? 'Deleted' : 'Account kept',
                ),
                CompactFact(
                  'Finished',
                  finished == null ? null : formatCivicFullMoment(finished),
                ),
              ],
            ],
          ),
          if (step != null) ...[
            if (_failure case final failure?) ...[
              const SizedBox(height: AppSpacing.sm),
              Semantics(
                liveRegion: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      failure == _Failure.again
                          ? 'The deletion failed again'
                          : 'The deletion could not be confirmed',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: semantic.errorText,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      failure == _Failure.again
                          ? step.failed
                          : 'Check what is still to delete before trying again.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            PressScale(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: semantic.error,
                  foregroundColor: semantic.onError,
                ),
                onPressed: widget.enabled && !_asking
                    ? () => _delete(step)
                    : null,
                icon: const Icon(AppIcons.delete),
                label: BusyLabel(
                  busy: _deleting,
                  busyLabel: 'Deleting',
                  child: Text(step.button),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
