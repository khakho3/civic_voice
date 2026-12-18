/// App versions follow Semantic Versioning 2.0.0: major.minor.patch with no
/// leading zeros, an optional -prerelease and an optional +build, which is
/// ignored. 1.10.0 is newer than 1.9.0, and 1.4.0-beta.2 is older than 1.4.0.
class AppVersion {
  const AppVersion(this.core, [this.prerelease = const []]);

  final List<int> core;
  final List<String> prerelease;

  bool get isRelease => prerelease.isEmpty;

  /// Negative when this is older than [other], zero when equal.
  int compareTo(AppVersion other) {
    for (var i = 0; i < 3; i++) {
      if (core[i] != other.core[i]) return core[i] - other.core[i];
    }
    if (isRelease || other.isRelease) {
      return (isRelease ? 1 : 0) - (other.isRelease ? 1 : 0);
    }
    final shared = prerelease.length < other.prerelease.length
        ? prerelease.length
        : other.prerelease.length;
    for (var i = 0; i < shared; i++) {
      final byId = _compareIds(prerelease[i], other.prerelease[i]);
      if (byId != 0) return byId;
    }
    return prerelease.length - other.prerelease.length;
  }

  static int _compareIds(String a, String b) {
    final aNumber = int.tryParse(a);
    final bNumber = int.tryParse(b);
    if (aNumber != null && bNumber != null) return aNumber - bNumber;
    if (aNumber != null) return -1;
    if (bNumber != null) return 1;
    return a.compareTo(b);
  }
}

const _number = r'(0|[1-9]\d{0,8})';
const _preId = r'(?:0|[1-9]\d{0,8}|\d*[a-zA-Z-][0-9a-zA-Z-]*)';
final _semver = RegExp(
  '^$_number\\.$_number\\.$_number'
  '(?:-($_preId(?:\\.$_preId)*))?'
  r'(?:\+[0-9a-zA-Z-]+(?:\.[0-9a-zA-Z-]+)*)?$',
);

/// Null when [value] isn't a semver version.
AppVersion? parseAppVersion(String? value) {
  if (value == null) return null;
  final text = value.trim();
  if (text.length > 64) return null;
  final match = _semver.firstMatch(text);
  if (match == null) return null;
  return AppVersion([
    for (var i = 1; i <= 3; i++) int.parse(match.group(i)!),
  ], match.group(4)?.split('.') ?? const []);
}

/// A minimum has to be a plain release, like 1.4.0.
AppVersion? parseMinimumVersion(String? value) {
  final version = parseAppVersion(value);
  if (version == null || !version.isRelease) return null;
  if (value!.contains('+')) return null;
  return version;
}

/// True when [installed] is older than [minimum]. Unreadable versions on
/// either side never block, so a bad setting can't lock everyone out.
bool appUpdateRequired({required String? installed, required String? minimum}) {
  final have = parseAppVersion(installed);
  final need = parseAppVersion(minimum);
  if (have == null || need == null) return false;
  return have.compareTo(need) < 0;
}
