import '../models/report_draft.dart';

/// Which reports the duplicate check showed for a draft, per account, kept in
/// memory until the report is sent. The API applies the duplicate penalty only
/// when one of these turns out to be the original (API #20).
final Map<String, ({String draftKey, List<String> ids})> _shownByAccount = {};

String _draftKey(ReportDraft draft) =>
    '${draft.title.trim()}|${draft.latitude}|${draft.longitude}';

void rememberShown(String account, ReportDraft draft, List<String> ids) {
  _shownByAccount[account] = (draftKey: _draftKey(draft), ids: ids);
}

/// The ids shown for this same draft, or none if the draft changed since.
List<String> shownDuplicateIds(String account, ReportDraft draft) {
  final shown = _shownByAccount[account];
  if (shown == null || shown.draftKey != _draftKey(draft)) return const [];
  return shown.ids.take(5).toList();
}

void forgetShown(String account) => _shownByAccount.remove(account);
