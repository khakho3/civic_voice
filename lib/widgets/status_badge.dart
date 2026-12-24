import 'package:flutter/material.dart';

import '../models/report_status.dart';
import 'compact_records.dart';

/// Text-only report status badge. The label carries the meaning (and is
/// what screen readers announce). Text uses the theme's readable status ink
/// for that hue rather than the hue itself, which is too faint on the tag.
class ReportStatusBadge extends StatelessWidget {
  const ReportStatusBadge({super.key, required this.status, this.maxLines = 1});

  final ReportStatus status;
  final int maxLines;

  @override
  Widget build(BuildContext context) => ReportStatusPill(
    label: status.label,
    color: status.color,
    maxLines: maxLines,
  );
}

/// [ReportStatusBadge] with a role's own word for a stage, such as a crew's
/// "Completed" for a resolved report.
class ReportStatusPill extends StatelessWidget {
  const ReportStatusPill({
    super.key,
    required this.label,
    required this.color,
    this.maxLines = 1,
  });

  final String label;
  final Color color;
  final int maxLines;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Status: $label',
    excludeSemantics: true,
    child: CompactTag(label, ink: color, maxLines: maxLines),
  );
}
