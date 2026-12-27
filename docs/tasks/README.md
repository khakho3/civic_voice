# Tasks

- Each piece of work has a GitHub issue: short, saying what, who, the target branch and a link to the
  brief.
- Anything bigger than a small fix also has a brief, `docs/tasks/<area>-<short-name>.md`, made from
  [../templates/task.md](../templates/task.md).
- The brief is the source of truth: what to build, the target branch, the scope block (read by
  `tool/check_scope.dart`), what is out of bounds, and when it is done.
- Small tasks keep the same sections in the issue, and run the scope report with `--allow`.
- Francis writes and changes briefs; they are protected paths.
- Questions go in the issue. The answer is then written into the brief's "Questions and answers".
- A brief stays after its work is merged, as the record of what was asked.
