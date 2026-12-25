import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/admin_audit.dart';
import '../models/admin_system_activity_data.dart';
import 'admin_activity_repository.dart';
import 'admin_read_failure.dart';
import 'admin_resource.dart';

/// System Activity's server-side filters, counts and pages.
///
/// The screen and its filter sheet both listen to this, so a choice made in
/// the sheet updates the list and the "Show 128 events" count together.
class AdminActivityFeed extends ChangeNotifier {
  AdminActivityFeed(this.repository) : _initialOwner = repository.owner() {
    AdminActivityRepository.sessionChanges.addListener(notifyListeners);
    // Opening the tab again starts from what it last showed.
    if (repository.lastPage case final page?) _show(page);
    _create();
  }

  final AdminActivityRepository repository;
  final String? _initialOwner;

  /// Exact-match filters sent as they are: category, severity, outcome,
  /// actorId, action and subjectId.
  final Map<String, String> _values = {};
  String _search = '';
  String? inputError;
  ActivityTimeRange range = ActivityTimeRange.allTime;
  bool customDates = false;
  DateTime? from, until;

  late AdminResource<AuditPage> _head;
  AdminResource<AuditPage>? _more;
  AuditPage? _verified;
  String? _verifiedOwner, _nextCursor;
  final List<AuditEvent> _appended = [];
  final Set<String> _usedCursors = {};
  final Map<String, String> _actors = {}, _actions = {};
  bool _disposed = false;

  String get search => _search;
  String value(String key) => _values[key] ?? '';

  bool get denied {
    final owner = repository.owner();
    return owner == null ||
        owner != _initialOwner ||
        _head.failure == AdminReadFailure.unauthorized ||
        _more?.failure == AdminReadFailure.unauthorized;
  }

  bool get loading => _head.loading;
  bool get failed => _head.error != null;
  AdminReadFailure? get failure => _head.failure;
  bool get loadingMore => _more?.loading ?? false;
  bool get moreFailed => _more?.error != null;

  /// The newest confirmed page for the current filters. A failed refresh
  /// keeps the last one; a changed filter drops it, so a count or a row never
  /// belongs to a different question.
  AuditPage? get page {
    if (denied) return null;
    return _verifiedOwner == repository.owner() ? _verified : null;
  }

  List<AuditEvent> get events =>
      page == null ? const [] : [...page!.events, ..._appended];

  bool get hasMore =>
      page != null &&
      _nextCursor != null &&
      !_usedCursors.contains(_nextCursor);

  /// People and events seen so far. The API filters by exact id and action
  /// but has no list of them, so the choices come from loaded events. An
  /// applied choice always stays in the list.
  Map<String, String> get actorChoices => _withApplied(_actors, 'actorId');
  Map<String, String> get actionChoices => _withApplied(_actions, 'action');

  Map<String, String> _withApplied(Map<String, String> seen, String key) {
    final applied = value(key);
    return {
      ...seen,
      if (applied.isNotEmpty && !seen.containsKey(applied)) applied: applied,
    };
  }

  bool get timeApplied => customDates
      ? from != null || until != null
      : range != ActivityTimeRange.allTime;

  /// Filters chosen in the sheet, not counting search and category, which
  /// stay visible on the page.
  int get sheetFilterCount => [
    timeApplied,
    for (final key in ['outcome', 'severity', 'actorId', 'action', 'subjectId'])
      value(key).isNotEmpty,
  ].where((applied) => applied).length;

  bool get anyFilter =>
      sheetFilterCount > 0 ||
      _search.isNotEmpty ||
      value('category').isNotEmpty;

  bool get datesInvalid =>
      customDates && from != null && until != null && !from!.isBefore(until!);

  void setSearch(String value) {
    final text = value.trim();
    if (text.length > 200) {
      _search = value;
      inputError =
          'Search supports up to 200 characters. Results use the last valid search.';
      notifyListeners();
      return;
    }
    _change(() {
      inputError = null;
      _search = text;
      _values.remove('q');
      if (text.isNotEmpty) _values['q'] = text;
    });
  }

  void setValue(String key, String value) {
    final text = value.trim();
    if (text == this.value(key)) return;
    _change(() {
      if (text.isEmpty) {
        _values.remove(key);
      } else {
        _values[key] = text;
      }
    });
  }

  void setRange(ActivityTimeRange value) => _change(() {
    range = value;
    customDates = false;
    from = until = null;
  });

  /// Shows the two date fields. Nothing is asked of the server until one of
  /// them has a value.
  void chooseCustom() {
    if (customDates) return;
    final wasLimited = timeApplied;
    customDates = true;
    range = ActivityTimeRange.allTime;
    if (wasLimited) {
      _change(() {});
    } else {
      notifyListeners();
    }
  }

  void setDates({DateTime? from, DateTime? until}) {
    this.from = from;
    this.until = until;
    customDates = true;
    range = ActivityTimeRange.allTime;
    if (datesInvalid) {
      notifyListeners();
    } else {
      _change(() {});
    }
  }

  void clearTime() => setRange(ActivityTimeRange.allTime);

  /// Clears the sheet's filters; search and category stay.
  void resetSheet() => _change(_clearSheet);

  void clearAll() => _change(() {
    _clearSheet();
    _values.clear();
    _search = '';
    inputError = null;
  });

  void _clearSheet() {
    for (final key in [
      'outcome',
      'severity',
      'actorId',
      'action',
      'subjectId',
    ]) {
      _values.remove(key);
    }
    range = ActivityTimeRange.allTime;
    customDates = false;
    from = until = null;
  }

  void _change(VoidCallback change) {
    change();
    _verified = null;
    _verifiedOwner = null;
    _dropMore();
    _create();
    notifyListeners();
  }

  void _dropMore() {
    _more?.dispose();
    _more = null;
    _appended.clear();
    _usedCursors.clear();
    _nextCursor = null;
  }

  // The API's ISO contract accepts millisecond precision only.
  static String _instant(DateTime value) => DateTime.fromMillisecondsSinceEpoch(
    value.millisecondsSinceEpoch,
    isUtc: true,
  ).toIso8601String();

  Map<String, String> _window() => {
    if (range.window != null)
      'from': _instant(repository.now().subtract(range.window!)),
    if (from != null) 'from': _instant(from!),
    if (until != null) 'to': _instant(until!),
  };

  // Every page of one result set must share its window, or a rolling "24
  // hours" would move between pages.
  Map<String, String> _query = const {};
  bool _hasHead = false;

  Future<void> _create() {
    if (_hasHead) _head.dispose();
    _hasHead = true;
    _query = {..._values, ..._window()};
    final head = _head = repository.page(_query);
    head.addListener(() => _onHead(head));
    return head.load();
  }

  void _onHead(AdminResource<AuditPage> head) {
    if (_disposed || !identical(head, _head)) return;
    final data = head.data;
    if (data != null && !head.loading) {
      _dropMore();
      _show(data);
      if (!anyFilter) repository.rememberPage(data);
    }
    notifyListeners();
  }

  void _show(AuditPage data) {
    _verified = data;
    _verifiedOwner = repository.owner();
    _nextCursor = data.nextCursor;
    _remember(data.events);
  }

  void _remember(List<AuditEvent> events) {
    for (final event in events) {
      final id = event.fields['actorId'], name = event.fields['actorName'];
      if (id != null && id.isNotEmpty) {
        _actors.putIfAbsent(id, () => name?.trim() ?? id);
      }
      _actions.putIfAbsent(event.action, () => event.item.title);
    }
  }

  /// Reads as many pages as are open again, quietly, because something was
  /// recorded meanwhile.
  Future<void> check() async {
    final head = _head, open = 1 + _usedCursors.length;
    if (busy || head.data == null || open > livePagesMax) return;
    final query = {..._values, ..._window()};
    final pages = await readPagesAgain(
      open,
      (cursor) => repository.page({...query, 'cursor': ?cursor}),
      (page) => page.nextCursor,
    );
    if (pages == null) return;
    if (_disposed || !identical(head, _head) || busy) {
      for (final page in pages) {
        page.dispose();
      }
      return;
    }
    final next = _head = pages.first;
    head.dispose();
    next.addListener(() => _onHead(next));
    _query = query;
    _dropMore();
    _show(next.data!);
    if (!anyFilter) repository.rememberPage(next.data!);
    final known = {for (final event in next.data!.events) event.id};
    for (final page in pages.skip(1)) {
      _usedCursors.add(_nextCursor!);
      _nextCursor = page.data!.nextCursor;
      _appended.addAll(page.data!.events.where((e) => known.add(e.id)));
      _remember(page.data!.events);
      page.dispose();
    }
    notifyListeners();
  }

  /// A page is on its way.
  bool get busy => loading || loadingMore;

  Future<void> retry() => _head.load();

  Future<void> refresh() => _create();

  Future<void> loadMore() async {
    if (!hasMore || loadingMore || loading) return;
    final cursor = _nextCursor!;
    _more?.dispose();
    final more = _more = repository.page({..._query, 'cursor': cursor});
    more.addListener(notifyListeners);
    await more.load();
    if (_disposed || !identical(more, _more) || more.data == null) return;
    final known = {for (final event in events) event.id};
    _appended.addAll(more.data!.events.where((e) => !known.contains(e.id)));
    _usedCursors.add(cursor);
    _nextCursor = more.data!.nextCursor;
    _remember(more.data!.events);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    AdminActivityRepository.sessionChanges.removeListener(notifyListeners);
    _head.dispose();
    _more?.dispose();
    super.dispose();
  }
}
