# CLAUDE.md

Claude Code: **read [AGENTS.md](AGENTS.md) before anything else.** It is the one set of rules for every
agent and contributor in this repository; nothing here replaces it.

Extra for Claude Code:

- Work only on the branch you were given; never commit to `main` or `develop`, never push unless asked.
- Before reporting done, run `flutter analyze`, `flutter test --concurrency=4` and `dart run tool/check_scope.dart --task docs/tasks/<task>.md`, and end with a "How to test" block.
- Asked to review a pull request: [docs/REVIEWING.md](docs/REVIEWING.md) and
  [docs/templates/review.md](docs/templates/review.md).
