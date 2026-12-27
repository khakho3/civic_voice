// Points this clone's Git hooks at .githooks (the push guard in CONTRIBUTING.md).
// Run it once after cloning: `dart run tool/install_git_hooks.dart`. It never
// fails: in CI, without Git or outside a clone it does nothing.
import 'dart:io';

void main() {
  final root = File.fromUri(Platform.script).parent.parent.path;
  final skip =
      Platform.environment.containsKey('CI') ||
      FileSystemEntity.typeSync('$root/.git') == FileSystemEntityType.notFound ||
      !Directory('$root/.githooks').existsSync();
  if (skip) return;
  try {
    final result = Process.runSync('git', ['config', 'core.hooksPath', '.githooks'], workingDirectory: root);
    if (result.exitCode == 0) stdout.writeln('Push guard installed.');
  } on ProcessException {
    // No Git on this machine: nothing to install.
  }
}
