<!--
Task brief template (docs/tasks/README.md). Copy to docs/tasks/<area>-<short-name>.md, fill it in and
delete these comments. The "Target branch" line and the scope block are read by tool/check_scope.dart.
-->

# <Task title>

**Target branch:** `develop`
**Branch to create:** `feature/<area>-<short-description>`
**Issue:** #<N>
**Assigned to:** <name> · **Reviewer:** Francis

## Why

<One paragraph: the problem, who has it, what changes for them.>

## What to build

<Numbered list of behaviour, screen by screen. Plain words.
Big tasks: decisions already taken (with dates), then a milestones table: milestone | what | PR.>

## Scope: the paths you may change

Anything else is "outside the task's paths" in the scope report: fine with a one-line reason, or ask
first if it's more than a small touch. Protected paths listed here are allowed for this task.

```scope
lib/features/<area>/
test/<area>_test.dart
```

## Out of bounds

<What this task must not change, even if it looks related.>

## Rules that matter most here

<Links to the AGENTS.md rules and existing code to copy patterns from.>

## Done when (acceptance)

- [ ] <Observable behaviour 1>
- [ ] <States: loading, empty, error, offline, full; small and large phones; light and dark>
- [ ] <What the web app needs, if anything>
- [ ] Tests: <what must be covered>
- [ ] Deploy steps written in the PR

## Questions and answers

<Filled in as they come up, so the next person reads the decision.>
