import 'package:flutter/material.dart';

import '../../../models/report_status.dart';
import '../../../services/public_case_share.dart';
import '../../../utils/report_text.dart';
import '../../../widgets/app_message.dart';
import '../models/incoming_report.dart';

/// Shares what the public may know about a report, and says how it went. A
/// failed share offers to copy the text instead.
Future<void> shareReport(
  BuildContext context,
  IncomingReportItem report,
) async {
  final summary = PublicCaseSummary(
    reference: report.referenceId,
    title: report.title,
    status: report.status.name,
    locality: recordedText(report.locationLabel),
    resolvedAt: report.status == ReportStatus.resolved
        ? report.approvedAt
        : null,
  );
  final outcome = await PublicCaseShare.share(summary);
  if (!context.mounted) return;
  _say(context, summary, outcome);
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
