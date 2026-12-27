import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/check_scope.dart';

const _config = {
  'large': {'files': 40, 'lines': 1500},
  'lockFiles': ['pubspec.lock'],
  'packageFiles': ['pubspec.yaml'],
  'looksPrivate': true,
  'localFiles': ['lib/firebase_options.dart'],
  'appId': 'com.franzafun.civicvoice',
  'appIdFile': 'android/app/build.gradle.kts',
  'neverCommit': ['.env', '.env.*', '!.env.example', 'key.properties', '*.jks'],
  'protected': [
    {
      'paths': ['lib/main.dart', 'lib/core/'],
      'reason': 'Shared code.',
    },
  ],
};

/// A throwaway repository with "develop" as the target and a task branch on it.
class _Repo {
  _Repo() : dir = Directory.systemTemp.createTempSync('cv-scope-') {
    addTearDown(() => dir.deleteSync(recursive: true));
    git(['init', '-q', '-b', 'develop']);
    git(['config', 'user.name', 'Genny Amadapah']);
    git(['config', 'user.email', 'genny@example.com']);
    git(['config', 'commit.gpgsign', 'false']);
    write('tool/protected-paths.json', jsonEncode(_config));
    write('pubspec.yaml', 'dependencies:\n  http: ^1.0.0\n');
    write('pubspec.lock', 'a\n');
    write('android/app/build.gradle.kts', 'applicationId = "com.franzafun.civicvoice"\n');
    write('lib/main.dart', 'main\n');
    write('lib/features/x/a.dart', 'a\n');
    write(
      'docs/tasks/x.md',
      '# Task\r\n\r\n**Target branch:** `develop`\r\n\r\n```scope\r\nlib/features/x/\r\n```\r\n',
    );
    commit('base');
    git(['switch', '-qc', 'feature/x']);
  }

  final Directory dir;

  void git(List<String> args) {
    final result = Process.runSync('git', args, workingDirectory: dir.path);
    if (result.exitCode != 0) throw StateError('${result.stderr}');
  }

  void write(String name, String text) {
    File('${dir.path}/$name')
      ..createSync(recursive: true)
      ..writeAsStringSync(text);
  }

  void commit(String message) {
    git(['add', '-A']);
    git(['commit', '-qm', message]);
  }

  ScopeReport run([List<String> args = const ['--task', 'docs/tasks/x.md']]) =>
      checkScope([...args, '--base', 'develop', '--no-fetch'], cwd: dir.path);
}

List<String> _paths(List<Change> changes) => [for (final change in changes) change.path]..sort();

void main() {
  test('every changed file lands in one of the four groups, from a Windows brief', () {
    final repo = _Repo()
      ..write('lib/features/x/a.dart', 'b\n')
      ..write('README.md', 'hello\n')
      ..write('lib/main.dart', 'main again\n')
      ..write('.env', 'X=1\n')
      ..write('android/key.properties', 'x\n');
    repo.commit('work');
    final report = repo.run();
    expect(_paths(report.inScope), ['lib/features/x/a.dart']);
    expect(_paths(report.outside), ['README.md']);
    expect(_paths(report.needsOk), ['lib/main.dart']);
    expect(_paths(report.mustUndo), ['.env', 'android/key.properties']);
    expect(report.needsOk.single.authors, ['Genny Amadapah']);
  });

  test('a renamed or deleted protected file needs an OK', () {
    final renamed = _Repo()..git(['mv', 'lib/main.dart', 'lib/features/x/main.dart']);
    renamed.commit('rename');
    expect(renamed.run().needsOk.single.status, 'R');

    final deleted = _Repo()..git(['rm', '-q', 'lib/main.dart']);
    deleted.commit('delete');
    expect(_paths(deleted.run().needsOk), ['lib/main.dart']);
  });

  test('work merged in from develop does not count', () {
    final repo = _Repo()..write('lib/features/x/a.dart', 'mine\n');
    repo.commit('mine');
    repo.git(['switch', '-q', 'develop']);
    repo.write('lib/main.dart', 'theirs\n');
    repo.commit('theirs');
    repo.git(['switch', '-q', 'feature/x']);
    repo.git(['merge', '-q', '--no-edit', 'develop']);
    final report = repo.run();
    expect(_paths(report.inScope), ['lib/features/x/a.dart']);
    expect(report.needsOk, isEmpty);
  });

  test('packages, a lock file on its own, the app ID and private lines are reported', () {
    final repo = _Repo()
      ..write('pubspec.lock', 'b\n')
      ..write('lib/firebase_options.dart', 'x\n')
      ..write('android/app/build.gradle.kts', 'applicationId = "com.example.other"\n')
      // Built in pieces, so this file does not flag itself.
      ..write('lib/features/x/a.dart', 'a\nconst host = "${['192', '168', '1', '20'].join('.')}";\n');
    repo.commit('lock');
    final first = repo.run();
    expect(first.notes, contains('pubspec.lock changed on its own'));
    expect(first.notes.join('\n'), contains('lib/firebase_options.dart changed'));
    expect(first.notes.join('\n'), contains('The app ID'));
    expect(first.privateLines, ['lib/features/x/a.dart:2']);

    repo.write('pubspec.yaml', 'dependencies:\n  http: ^1.0.0\n  intl: ^0.20.0\n');
    repo.commit('package');
    final second = repo.run();
    expect(second.packages, ['pubspec.yaml: added intl (dependencies)']);
    expect(second.notes, isNot(contains('pubspec.lock changed on its own')));
  });

  test('a missing brief, a brief without a scope block and no scope at all are errors', () {
    final repo = _Repo()..write('docs/tasks/empty.md', '# Task\n');
    Matcher says(String words) => throwsA(isA<ScopeError>().having((e) => e.message, 'message', contains(words)));
    expect(() => repo.run(['--task', 'docs/tasks/none.md']), says('not found'));
    expect(() => repo.run(['--task', 'docs/tasks/empty.md']), says('No scope block'));
    expect(() => repo.run([]), says('--task'));
  });

  test('private-looking text is spotted, public text is not', () {
    final mail = ['someone', 'mail.test'].join('@');
    expect(looksPrivate(mail), isTrue);
    expect(looksPrivate('C:${r'\'}Users'), isTrue);
    for (final fine in ['http://10.0.2.2:4000', 'genny@example.com', 'civicvoice@eraaxis.com', 'logo@2x.png']) {
      expect(looksPrivate(fine), isFalse, reason: fine);
    }
    expect(readBrief('Target branch: feature/big\n').target, 'feature/big');
  });
}
