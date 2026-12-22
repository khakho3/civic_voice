import '../../../widgets/compact_records.dart';
import '../models/admin_audit.dart';
import '../models/admin_system_activity_data.dart';

CompactTone auditTone(ActivitySeverity severity) => switch (severity) {
  ActivitySeverity.critical => CompactTone.error,
  ActivitySeverity.alert => CompactTone.warning,
  ActivitySeverity.standard => CompactTone.info,
  ActivitySeverity.info => CompactTone.neutral,
};

/// Severity and, when it did not succeed, the outcome. Success gets no tag,
/// so an outcome nobody recorded has to say so.
List<CompactTag> _severityAndOutcome(AuditEvent event) => [
  CompactTag(event.item.severity.label, tone: auditTone(event.item.severity)),
  if (event.outcome == 'FAILED' || event.outcome == 'DENIED')
    CompactTag(auditOutcomes[event.outcome]!, tone: CompactTone.error),
  if (event.outcome == 'UNKNOWN') const CompactTag('Outcome unknown'),
];

/// Tags on a list row.
List<CompactTag> auditEventTags(AuditEvent event) => [
  ..._severityAndOutcome(event),
  if (event.requiresFollowUp)
    const CompactTag('Follow-up', tone: CompactTone.warning),
];

/// Tags on the detail page's summary, which names the category instead.
List<CompactTag> auditSummaryTags(AuditEvent event) => [
  ..._severityAndOutcome(event),
  CompactTag(auditCategories[event.category]!),
];
