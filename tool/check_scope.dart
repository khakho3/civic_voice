// The scope report: every file a branch changed, against its task brief and the
// protected paths (CONTRIBUTING.md, "Scope"). It only reports and changes nothing.
//
//   dart run tool/check_scope.dart --task docs/tasks/<task>.md
//   dart run tool/check_scope.dart --allow "lib/features/x/,docs/y.md"
//   dart run tool/check_scope.dart --base origin/feature/<big> --task ...
//   --no-fetch   work offline
//   --strict     exit 1 on "must be undone" or "needs Francis's OK"
//
// What may not change, and what is protected, is in tool/protected-paths.json.
import 'dart:convert';
import 'dart:io';

const configPath = 'tool/protected-paths.json';

class ScopeError implements Exception {
  ScopeError(this.message);
  final String message;
  @override
  String toString() => message;
}

class Options {
  final List<String> allow = [];
  String? task;
  String? base;
  bool fetch = true;
  bool strict = false;
}

Options parseArgs(List<String> args) {
  final options = Options();
  var i = 0;
  String value(String name) {
    i += 1;
    if (i >= args.length || args[i].startsWith('--')) {
      throw ScopeError('$name needs a value');
    }
    return args[i];
  }

  for (; i < args.length; i += 1) {
    switch (args[i]) {
      case '--task':
        options.task = value('--task');
      case '--allow':
        options.allow.addAll(
          value('--allow').split(',').map((item) => item.trim()).where((item) => item.isNotEmpty),
        );
      case '--base':
        options.base = value('--base');
      case '--no-fetch':
        options.fetch = false;
      case '--strict':
        options.strict = true;
      default:
        throw ScopeError('Unknown option: ${args[i]}');
    }
  }
  return options;
}

String _normalise(String text) => text.replaceFirst('\uFEFF', '').replaceAll(RegExp(r'\r\n?'), '\n');

/// The paths in the brief's ```scope block, and its "Target branch:" line.
({List<String>? scope, String? target}) readBrief(String text) {
  final scope = <String>[];
  var inside = false;
  var found = false;
  String? target;
  for (final line in _normalise(text).split('\n')) {
    if (inside) {
      if (line.trim().startsWith('```')) {
        inside = false;
      } else if (line.trim().isNotEmpty && !line.trim().startsWith('#')) {
        scope.add(line.trim());
      }
    } else if (RegExp(r'^\s*```scope\s*$').hasMatch(line)) {
      inside = true;
      found = true;
    } else {
      final match = RegExp(r'^\*{0,2}Target branch:\*{0,2}\s*`?([A-Za-z0-9._/-]+)`?').firstMatch(line.trim());
      target ??= match?.group(1);
    }
  }
  return (scope: found ? scope : null, target: target);
}

// "*" stays inside one folder, "**" crosses folders, a trailing "/" means
// everything inside.
RegExp _toRegExp(String pattern) {
  final body = pattern.endsWith('/') ? '$pattern**' : pattern;
  final source = body.splitMapJoin(
    RegExp(r'\*\*/|\*\*|\*'),
    onMatch: (match) => switch (match.group(0)) {
      '**/' => '(?:.*/)?',
      '**' => '.*',
      _ => '[^/]*',
    },
    onNonMatch: RegExp.escape,
  );
  return RegExp('^$source\$');
}

bool matches(String file, List<String> patterns) => patterns.any((pattern) => _toRegExp(pattern).hasMatch(file));

// A "never commit" pattern with no "/" matches the file name in any folder.
// One that starts with "!" is an exception.
bool isNeverCommit(String file, List<String> patterns) {
  final name = file.substring(file.lastIndexOf('/') + 1);
  bool hit(String pattern) => _toRegExp(pattern).hasMatch(pattern.contains('/') ? file : name);
  if (patterns.any((p) => p.startsWith('!') && hit(p.substring(1)))) return false;
  return patterns.any((p) => !p.startsWith('!') && hit(p));
}

final _privatePatterns = [
  RegExp(r'\b192\.168\.\d{1,3}\.\d{1,3}\b'),
  RegExp(r'\b10\.(?!0\.2\.2\b)\d{1,3}\.\d{1,3}\.\d{1,3}\b'),
  RegExp(r'\b172\.(?:1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3}\b'),
  RegExp(r'(?<![A-Za-z0-9])[A-Z]:(?:\\|/(?!/))'),
  RegExp(r'/Users/'),
];
final _email = RegExp(r'[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(?:\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}');
final _imageName = RegExp(r'\.(png|jpe?g|webp|gif|svg)$', caseSensitive: false);
final _publicEmail = RegExp(r'@example\.(com|invalid)$|^civicvoice@eraaxis\.com$', caseSensitive: false);

bool looksPrivate(String text) {
  if (_privatePatterns.any((pattern) => pattern.hasMatch(text))) return true;
  return _email.allMatches(text).any((match) {
    final email = match.group(0)!;
    return !_imageName.hasMatch(email) && !_publicEmail.hasMatch(email);
  });
}

class Change {
  Change(this.status, this.path, [this.oldPath]);
  final String status;
  final String path;
  final String? oldPath;
  List<String> reasons = [];
  List<String> authors = [];
}

class ScopeReport {
  ScopeReport(this.base, this.strict);
  final String base;
  final bool strict;
  final List<Change> inScope = [];
  final List<Change> outside = [];
  final List<Change> needsOk = [];
  final List<Change> mustUndo = [];
  final List<String> packages = [];
  final List<String> privateLines = [];
  final List<String> notes = [];
}

class _Git {
  _Git(this.root);
  final String root;

  ProcessResult _run(List<String> args) => Process.runSync(
    'git',
    ['-c', 'core.quotepath=off', ...args],
    workingDirectory: root,
    stdoutEncoding: utf8,
    stderrEncoding: utf8,
  );

  bool succeeds(List<String> args) => _run(args).exitCode == 0;

  String call(List<String> args) {
    final result = _run(args);
    if (result.exitCode != 0) {
      throw ScopeError('git ${args.first} failed: ${(result.stderr as String).trim()}');
    }
    return result.stdout as String;
  }

  String? show(String ref, String file) {
    final result = _run(['show', '$ref:$file']);
    return result.exitCode == 0 ? result.stdout as String : null;
  }
}

List<Change> _changedFiles(_Git git, String from) {
  final parts = git.call(['diff', '--name-status', '-M', '-z', from, 'HEAD']).split('\u0000')
    ..removeWhere((part) => part.isEmpty);
  final changes = <Change>[];
  for (var i = 0; i < parts.length;) {
    final status = parts[i][0];
    if (status == 'R' || status == 'C') {
      changes.add(Change(status, parts[i + 2], parts[i + 1]));
      i += 3;
    } else {
      changes.add(Change(status, parts[i + 1]));
      i += 2;
    }
  }
  return changes;
}

/// Added lines as "file:line" for those that look private.
List<String> _privateAdds(_Git git, String from) {
  final out = <String>[];
  String? file;
  var line = 0;
  var inHunk = false;
  for (final row in git.call(['diff', '-U0', '-M', '--no-color', '--no-ext-diff', from, 'HEAD']).split('\n')) {
    if (row.startsWith('diff --git ')) {
      file = null;
      inHunk = false;
    } else if (!inHunk && row.startsWith('+++ ')) {
      file = row == '+++ /dev/null' ? null : row.substring(6).replaceFirst(RegExp(r'\t$'), '');
    } else if (row.startsWith('@@ ')) {
      line = int.parse(RegExp(r'\+(\d+)').firstMatch(row)!.group(1)!);
      inHunk = true;
    } else if (inHunk && row.startsWith('+')) {
      if (file != null && looksPrivate(row.substring(1))) out.add('$file:$line');
      line += 1;
    }
  }
  return out;
}

/// The entries under each dependency section of a pubspec, without a YAML
/// package: "name" to its value and any indented lines.
Map<String, Map<String, String>> _dependencies(String? pubspec) {
  const groups = ['dependencies', 'dev_dependencies', 'dependency_overrides'];
  final out = {for (final group in groups) group: <String, String>{}};
  String? group;
  String? name;
  for (final line in _normalise(pubspec ?? '').split('\n')) {
    if (line.trim().isEmpty || line.trim().startsWith('#')) continue;
    if (!line.startsWith(' ')) {
      final key = line.split(':').first;
      group = groups.contains(key) ? key : null;
      name = null;
    } else if (group != null) {
      final match = RegExp(r'^  ([A-Za-z0-9_]+):(.*)$').firstMatch(line);
      if (match != null) {
        name = match.group(1);
        out[group]![name!] = match.group(2)!.trim();
      } else if (name != null) {
        out[group]![name] = '${out[group]![name]} ${line.trim()}';
      }
    }
  }
  return out;
}

List<String> _packageChanges(_Git git, String from, String file) {
  final before = _dependencies(git.show(from, file));
  final after = _dependencies(git.show('HEAD', file));
  final notes = <String>[];
  for (final group in before.keys) {
    final a = before[group]!;
    final b = after[group]!;
    for (final name in {...a.keys, ...b.keys}) {
      if (a[name] == b[name]) continue;
      final what = !a.containsKey(name) ? 'added' : (!b.containsKey(name) ? 'removed' : 'changed');
      notes.add('$file: $what $name ($group)');
    }
  }
  return notes;
}

List<String> _strings(Object? value) => [for (final item in (value as List<dynamic>?) ?? []) item as String];

ScopeReport checkScope(List<String> args, {required String cwd}) {
  final options = parseArgs(args);
  if (options.task == null && options.allow.isEmpty) {
    throw ScopeError('Say what may change: --task docs/tasks/<task>.md, or --allow "path/,other/file"');
  }
  final root = _Git(cwd).call(['rev-parse', '--show-toplevel']).trim();
  final git = _Git(root);

  final scope = [...options.allow];
  String? target;
  final task = options.task;
  if (task != null) {
    final file = File(File(task).isAbsolute ? task : '$cwd/$task');
    if (!file.existsSync()) throw ScopeError('Task brief not found: $task');
    final brief = readBrief(file.readAsStringSync());
    if (brief.scope == null || brief.scope!.isEmpty) {
      throw ScopeError('No scope block in $task. Add one: a ```scope block, one path per line');
    }
    scope.addAll(brief.scope!);
    target = brief.target;
  }

  final base = options.base ?? 'origin/${target ?? 'develop'}';
  final report = ScopeReport(base, options.strict);
  if (options.fetch && base.startsWith('origin/')) {
    if (!git.succeeds(['fetch', '--quiet', 'origin', base.substring('origin/'.length)])) {
      report.notes.add('Could not fetch $base. Comparing with the copy already here, which may be old');
    }
  }
  if (!git.succeeds(['rev-parse', '--verify', '--quiet', '$base^{commit}'])) {
    throw ScopeError('Target branch $base not found. Fetch it, or name another with --base');
  }
  final from = git.call(['merge-base', base, 'HEAD']).trim();

  final configText = git.show(base, configPath) ?? File('$root/$configPath').readAsStringSync();
  final config = jsonDecode(configText) as Map<String, dynamic>;
  final protected = (config['protected'] as List<dynamic>).cast<Map<String, dynamic>>();
  final neverCommit = _strings(config['neverCommit']);

  final changes = _changedFiles(git, from);
  for (final change in changes) {
    final paths = [if (change.status == 'R') change.oldPath!, change.path];
    if (change.status != 'D' && isNeverCommit(change.path, neverCommit)) {
      change.reasons = ['this kind of file is never committed'];
      report.mustUndo.add(change);
    } else if (paths.every((path) => matches(path, scope))) {
      report.inScope.add(change);
    } else {
      change.reasons = {
        for (final path in paths.where((path) => !matches(path, scope)))
          for (final entry in protected)
            if (matches(path, _strings(entry['paths']))) entry['reason'] as String,
      }.toList();
      (change.reasons.isEmpty ? report.outside : report.needsOk).add(change);
    }
  }
  for (final change in [...report.outside, ...report.needsOk, ...report.mustUndo]) {
    final names = git.call([
      'log', '--no-merges', '--format=%an', '$base..HEAD', '--', change.path,
      if (change.oldPath != null) change.oldPath!,
    ]);
    change.authors = names.split('\n').where((name) => name.isNotEmpty).toSet().toList();
  }

  final changed = {for (final change in changes) change.path};
  String folder(String file) => file.substring(0, file.lastIndexOf('/') + 1);
  String nameOf(String file) => file.substring(folder(file).length);
  final packageFiles = _strings(config['packageFiles']);
  for (final file in changed) {
    if (packageFiles.contains(nameOf(file))) report.packages.addAll(_packageChanges(git, from, file));
    if (_strings(config['lockFiles']).contains(nameOf(file)) &&
        !packageFiles.any((name) => changed.contains('${folder(file)}$name'))) {
      report.notes.add('$file changed on its own');
    }
  }

  for (final file in changed) {
    if (matches(file, _strings(config['localFiles']))) {
      report.notes.add('$file changed: local development settings often end up here');
    }
  }
  final appId = config['appId'] as String?;
  final gradle = config['appIdFile'] as String?;
  if (appId != null && gradle != null) {
    final found = RegExp(r'applicationId\s*=?\s*"([^"]+)"').firstMatch(git.show('HEAD', gradle) ?? '')?.group(1);
    if (found != appId) report.notes.add('The app ID in $gradle is not $appId');
  }

  var lines = 0;
  for (final row in git.call(['diff', '--numstat', from, 'HEAD']).split('\n')) {
    for (final count in row.split('\t').take(2)) {
      lines += int.tryParse(count) ?? 0;
    }
  }
  final large = config['large'] as Map<String, dynamic>?;
  if (large != null && (changes.length > (large['files'] as int) || lines > (large['lines'] as int))) {
    report.notes.add('Large branch: ${changes.length} files, $lines lines. Can it be split?');
  }

  if (config['looksPrivate'] == true) report.privateLines.addAll(_privateAdds(git, from));

  final uncommitted = git.call(['status', '--porcelain']).split('\n').where((row) => row.isNotEmpty).length;
  if (uncommitted > 0) report.notes.add('$uncommitted uncommitted file(s) are not counted');
  if (!git.succeeds(['config', '--get', 'core.hooksPath'])) {
    report.notes.add('The push guard is not installed: dart run tool/install_git_hooks.dart');
  }
  return report;
}

String formatReport(ScopeReport report) {
  final out = <String>['Scope report against ${report.base}', ''];
  void show(String title, List<Change> items, {bool detail = true}) {
    out.add('$title (${items.length})');
    for (final item in items) {
      final name = item.status == 'R' ? '${item.oldPath} -> ${item.path}' : item.path;
      final who = detail && item.authors.isNotEmpty ? ' [${item.authors.join(', ')}]' : '';
      out.add('  ${item.status} $name$who');
      if (detail) out.addAll([for (final reason in item.reasons) '      $reason']);
    }
    out.add('');
  }

  show('Must be undone', report.mustUndo);
  show("Needs Francis's OK", report.needsOk);
  show("Outside the task's paths", report.outside);
  show('In scope', report.inScope, detail: false);
  void list(String title, List<String> items) {
    if (items.isEmpty) return;
    out.addAll([title, for (final item in items) '  $item', '']);
  }

  list('Packages', report.packages);
  list('Looks private (file:line)', report.privateLines);
  list('Notes', report.notes);
  out.add('A flag is a question, not a verdict.');
  return out.join('\n');
}

void main(List<String> args) {
  try {
    final report = checkScope(args, cwd: Directory.current.path);
    stdout.writeln(formatReport(report));
    if (report.strict && (report.mustUndo.isNotEmpty || report.needsOk.isNotEmpty)) exitCode = 1;
  } on ScopeError catch (error) {
    stderr.writeln('check_scope: ${error.message}');
    exitCode = 1;
  }
}
