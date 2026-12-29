<!-- CONTRIBUTING.md section 5. Fill in every section; write "None" where nothing applies. Delete these comments. -->

## What

<!-- One or two sentences: what changes for the people who use CivicVoice. -->

## Task

<!-- Closes #<issue>. Brief: docs/tasks/<file>.md. Target branch: develop (or the one the task names). -->

## How to test

<!-- Exact steps Francis can follow: which role to sign in as, the screen, what to do, what to see.
     One list per state you changed (loading, empty, error, offline, full). -->

## Checks I ran

<!-- Paste the end lines. -->

- `flutter analyze`:
- `flutter test --concurrency=4`: pass ... fail ... skipped ...
- Tried on (phone sizes; Android or iPhone):

## Scope report

<!-- Paste the full output of: dart run tool/check_scope.dart --task docs/tasks/<file>.md -->

```text

```

## Outside the task's scope

<!-- One line per flagged file: why it was needed. Protected files: say where Francis agreed (issue comment).
     "None" if the report flagged nothing. -->

## Does the web app need the same change?

## Changelog

<!-- One plain line for CHANGELOG.md, as a user would say it, or "None".
     Security fixes: say what is better now, never what the weakness was. -->

## Deploy steps

<!-- New build settings (names, never values), new permissions and anything a release needs.
     Francis copies the deploy steps into the release runbook. -->

## Conflicts resolved

<!-- File, what you kept and why. "None" if there were none. -->

## Agent

<!-- Which AI agent helped, if any, or "None". -->

## Screenshots (optional)

## Checklist

- [ ] Targets the task's branch (usually `develop`, never `main`) and has the latest of it merged in
- [ ] Only the task's work; every flag in the scope report answered above
- [ ] No new package or permission without Francis's OK; the lock file changed only if a package did
- [ ] New build settings are in docs/SETUP.md and in Deploy steps
- [ ] No secrets, keys or real people's data (code, tests, screenshots, this text)
- [ ] UI rules from AGENTS.md; AA contrast in light and dark; works on small and large phones
- [ ] Tests added or updated for the behaviour
- [ ] Docs updated where behaviour changed
