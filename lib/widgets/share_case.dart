import 'package:flutter/material.dart';

import '../services/public_case_share.dart';
import 'app_message.dart';

/// Shares what the public may know about a report, and says how it went. A
/// failed share offers to copy the text instead.
Future<void> shareCase(BuildContext context, PublicCaseSummary summary) async {
  final outcome = await PublicCaseShare.share(summary);
  if (context.mounted) _say(context, summary, outcome);
}

void _say(
  BuildContext context,
  PublicCaseSummary summary,
  PublicShareOutcome outcome,
) {
  final message = PublicCaseShare.outcomeMessage(outcome);
  if (message.isEmpty) return;
  final failed = outcome == PublicShareOutcome.failed;
  showAppMessage(
    context,
    message,
    tone: failed ? AppMessageTone.error : AppMessageTone.success,
    action: !failed
        ? null
        : SnackBarAction(
            label: 'Copy',
            onPressed: () async {
              final copied = await PublicCaseShare.copy(summary);
              if (context.mounted) _say(context, summary, copied);
            },
          ),
  );
}
