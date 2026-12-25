import 'package:flutter/material.dart';

import '../../../models/report_status.dart';
import '../../../services/api_client.dart';
import '../../../widgets/compact_records.dart';
import '../../../widgets/report_rows.dart';
import '../../../core/theme/app_theme.dart';
import '../../../widgets/report_detail.dart';
import '../models/incoming_report.dart';
import '../services/municipal_report_directory.dart';

/// Keeps a page on the directory's copy of its report, so a change made here
/// or by a refresh shows at once.
mixin MunicipalRecord<T extends StatefulWidget> on State<T> {
  String get referenceId;

  /// What the page was opened with. The preview roles have no server, so this
  /// is their report's status until something on the page changes it.
  ReportStatus get openedStatus;

  late IncomingReportItem report;
  ReportStatus? _previewStatus;

  bool get live => report.apiId != null;

  static MunicipalReportDirectory get _directory =>
      MunicipalReportDirectory.instance;

  @override
  void initState() {
    super.initState();
    _previewStatus = _directory.byReferenceId(referenceId)?.status;
    report = _read();
    _directory.reports.addListener(_changed);
  }

  @override
  void dispose() {
    _directory.reports.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {
      report = _read();
      reportChanged();
    });
  }

  /// [report] was read again.
  @protected
  void reportChanged() {}

  IncomingReportItem _read() {
    final found = _directory.byReferenceId(referenceId);
    if (found == null) {
      return _previewStatus == null
          ? IncomingReportItem.sample(
              referenceId: referenceId,
              status: openedStatus,
            )
          : report;
    }
    if (found.apiId != null) return found;
    return IncomingReportItem.sample(
      referenceId: referenceId,
      status: found.status == _previewStatus ? openedStatus : found.status,
      from: found,
    );
  }
}

/// What the server said about a change it refused, or null when the change
/// simply couldn't be confirmed.
String? refusedMessage(Object error) =>
    error is ApiException &&
        const [400, 403, 404, 409, 502].contains(error.statusCode)
    ? error.message
    : null;

/// The line an officer reads under a citizen's name.
String citizenContactLine(IncomingReportItem report) => report.citizenIsGuest
    ? 'Guest report, no phone number'
    : citizenPhoneOf(report) ?? 'No phone number';

String? citizenPhoneOf(IncomingReportItem report) {
  final phone = report.citizenPhone?.trim() ?? '';
  return report.citizenIsGuest || !RegExp(r'\d').hasMatch(phone) ? null : phone;
}

/// Who sent a report. Only officers see this card.
class CitizenCard extends StatelessWidget {
  const CitizenCard(this.report, {super.key, this.title = 'Citizen'});

  /// With the rule about using it.
  const CitizenCard.full(this.report, {super.key})
    : title = 'Citizen information';

  final IncomingReportItem report;
  final String title;

  @override
  Widget build(BuildContext context) {
    final full = title != 'Citizen';
    final theme = Theme.of(context);
    return PaneCard(
      icon: AppIcons.citizen,
      title: title,
      children: [
        PanePerson(
          name: report.citizenName ?? 'Reporter',
          phone: citizenPhoneOf(report),
          lines: [
            citizenContactLine(report),
            if (full && report.citizenLowTrust) 'Low-trust account',
          ],
        ),
        if (full)
          Row(
            children: [
              Flexible(
                child: Text(
                  'Use for official verification only.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const CompactInfo(
                title: 'Contact details',
                message:
                    "Maintenance teams and ministry supervisors can't see the "
                    "citizen's contact details.",
              ),
            ],
          ),
      ],
    );
  }
}

/// Said once a report was turned down.
class ReportRejected extends StatelessWidget {
  const ReportRejected({
    super.key,
    required this.referenceId,
    required this.onLeave,
  });

  final String referenceId;
  final VoidCallback? onLeave;

  @override
  Widget build(BuildContext context) => ReportDone(
    title: 'Report rejected',
    message: 'The reporter has been told why.',
    reference: 'Report $referenceId',
    actions: [ReportAction('Back to incoming reports', onPressed: onLeave)],
  );
}
