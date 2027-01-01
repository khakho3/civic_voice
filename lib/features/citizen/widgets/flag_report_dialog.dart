import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/press_scale.dart';
import '../../../services/api_client.dart';
import '../../../widgets/busy_indicator.dart';
import '../../../widgets/choice_row.dart';
import '../../../widgets/glass_dialog_backdrop.dart';
import '../models/posting_rules.dart';
import '../services/report_flag_service.dart';

/// Asks what is wrong with someone else's report and sends it. True once the
/// server has it.
Future<bool> showFlagReportDialog(
  BuildContext context, {
  required String reportId,
  FlagReport flag = flagReport,
}) async =>
    await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.dialogAnimation(context),
      builder: (_) => GlassDialogBackdrop(
        child: _FlagReportDialog(reportId: reportId, flag: flag),
      ),
    ) ??
    false;

class _FlagReportDialog extends StatefulWidget {
  const _FlagReportDialog({required this.reportId, required this.flag});

  final String reportId;
  final FlagReport flag;

  @override
  State<_FlagReportDialog> createState() => _FlagReportDialogState();
}

class _FlagReportDialogState extends State<_FlagReportDialog> {
  FlagReason? _reason;
  bool _busy = false;
  String? _error;

  Future<void> _send() async {
    final reason = _reason;
    if (_busy || reason == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String error;
    try {
      await widget.flag(widget.reportId, reason);
      if (mounted) Navigator.of(context).pop(true);
      return;
    } on ApiException catch (failure) {
      error = failure.message;
    } catch (_) {
      error = 'This could not be sent. Try again.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = _error;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('What’s wrong with it?'),
        scrollable: true,
        contentPadding: const EdgeInsets.fromLTRB(
          AppSpacing.sm,
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.md,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final reason in FlagReason.values)
              ChoiceRow(
                label: reason.label,
                selected: reason == _reason,
                onTap: () {
                  if (!_busy) setState(() => _reason = reason);
                },
              ),
            if (error != null)
              Semantics(
                liveRegion: true,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                    0,
                  ),
                  child: Text(
                    error,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppSemanticColors.of(context).errorText,
                    ),
                  ),
                ),
              ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.end,
        actionsOverflowAlignment: OverflowBarAlignment.end,
        actionsOverflowButtonSpacing: AppSpacing.sm,
        actions: [
          PressScale(
            child: TextButton(
              style: theme.brightness == Brightness.dark
                  ? TextButton.styleFrom(
                      foregroundColor: theme.colorScheme.onSurface,
                    )
                  : null,
              onPressed: _busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
          ),
          PressScale(
            child: FilledButton(
              onPressed: _busy || _reason == null ? null : _send,
              child: BusyLabel(
                busy: _busy,
                busyLabel: 'Sending',
                child: const Text('Send'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
