import 'admin_overview.dart';

/// A failed account deletion, on the one alert raised for it.
class AdminAlertDeletion {
  const AdminAlertDeletion({
    required this.accountId,
    required this.status,
    this.left,
    this.lastAttemptAt,
    this.finishedAt,
  });

  final String accountId;

  /// FAILED, DONE or CANCELLED (the account was kept).
  final String status;

  /// DATA or SIGN_IN while FAILED, otherwise null.
  final String? left;
  final DateTime? lastAttemptAt;
  final DateTime? finishedAt;

  bool get unfinished => status == 'FAILED';

  /// Null when [raw] is absent, as on every other alert.
  static AdminAlertDeletion? parse(Object? raw) {
    if (raw == null) return null;
    if (raw is! Map ||
        raw['accountId'] is! String ||
        !const ['FAILED', 'DONE', 'CANCELLED'].contains(raw['status']) ||
        (raw['status'] == 'FAILED') !=
            const ['DATA', 'SIGN_IN'].contains(raw['left'])) {
      throw const FormatException('Invalid account deletion');
    }
    final failed = raw['status'] == 'FAILED';
    final tried = raw['lastAttemptAt'];
    return AdminAlertDeletion(
      accountId: raw['accountId'] as String,
      status: raw['status'] as String,
      left: raw['left'] as String?,
      lastAttemptAt: tried == null ? null : adminInstant(tried),
      finishedAt: failed ? null : adminInstant(raw['finishedAt']),
    );
  }
}
