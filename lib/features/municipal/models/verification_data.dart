/// Checklist keys in the order the screen shows them. Must match the API's
/// `reportVerification.js`. The first [requiredVerificationChecks] complete
/// verification; `citizenContacted` is optional.
const reportVerificationKeys = [
  'issueConfirmed',
  'photosReviewed',
  'locationValidated',
  'notDuplicate',
  'citizenContacted',
];
const requiredVerificationChecks = 4;

/// What each check is called and what it means, in the order of
/// [reportVerificationKeys].
const reportVerificationLabels = [
  ('Issue confirmed', 'the description matches the photos'),
  ('Photos reviewed', 'they show the reported issue'),
  ('Location validated', 'the pin matches the landmarks'),
  ('Not duplicate', 'no open report covers the same issue'),
  ('Citizen contacted', 'for follow-up questions'),
];

/// Why a report is rejected. The server weighs the reporter's next reports by
/// it; the reporter only sees the written reason.
enum QuickRejectionReason {
  duplicateReport('Duplicate report', 'DUPLICATE_REPORT'),
  falseReport('False report', 'FALSE_REPORT'),
  insufficientEvidence('Insufficient evidence', 'INSUFFICIENT_EVIDENCE');

  const QuickRejectionReason(this.label, this.apiValue);

  final String label;
  final String apiValue;
}
