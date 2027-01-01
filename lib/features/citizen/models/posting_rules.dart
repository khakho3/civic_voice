/// The posting rules everyone agrees to when they send a report, and what
/// someone can say is wrong with another person's report. The web shows the
/// same words (src/content/postingRules.js), and the API knows the reasons by
/// their key. Change them together.
const postingRules = [
  'Report real problems in public places.',
  'No insults, hate or threats.',
  'Nothing sexual or violent.',
  'Leave out people’s names, phone numbers, number plates and faces.',
  'No ads, jokes or false reports.',
];

const postingRulesBroken =
    'We can hide a report that breaks these rules and switch off the account that sent it. If you see one, flag it.';

enum FlagReason {
  offensive('OFFENSIVE', 'Hateful or insulting'),
  explicit('EXPLICIT', 'Sexual or violent'),
  private('PRIVATE', 'Shows private details'),
  spam('SPAM', 'Spam or not a real problem'),
  other('OTHER', 'Something else');

  const FlagReason(this.key, this.label);

  /// What the API calls it.
  final String key;
  final String label;
}

const flaggedThanks = 'Thanks. We’ll check this report.';
