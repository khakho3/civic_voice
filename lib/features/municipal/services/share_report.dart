import 'package:flutter/material.dart';

import '../../../models/report_status.dart';
import '../../../services/public_case_share.dart';
import '../../../widgets/share_case.dart';
import '../models/incoming_report.dart';

/// Shares what the public may know about a report the officer handled.
Future<void> shareReport(BuildContext context, IncomingReportItem report) =>
    shareCase(
      context,
      PublicCaseSummary(
        reference: report.referenceId,
        title: report.title,
        status: report.status.name,
        locality: report.community,
        assembly: report.assembly,
        resolvedAt: report.status == ReportStatus.resolved
            ? report.approvedAt
            : null,
      ),
    );
