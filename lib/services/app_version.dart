/// Plain major.minor.patch app versions, compared as numbers so 1.10.0 is
/// newer than 1.9.0. A build suffix (1.4.0+12) is ignored.
List<int>? parseAppVersion(String? value) {
  if (value == null) return null;
  final match = RegExp(
    r'^(\d{1,4})\.(\d{1,4})\.(\d{1,4})$',
  ).firstMatch(value.trim().split('+').first);
  if (match == null) return null;
  return [for (var i = 1; i <= 3; i++) int.parse(match.group(i)!)];
}

/// True when [installed] is older than [minimum]. Unreadable versions on
/// either side never block, so a bad setting can't lock everyone out.
bool appUpdateRequired({required String? installed, required String? minimum}) {
  final have = parseAppVersion(installed);
  final need = parseAppVersion(minimum);
  if (have == null || need == null) return false;
  for (var i = 0; i < 3; i++) {
    if (have[i] != need[i]) return have[i] < need[i];
  }
  return false;
}
