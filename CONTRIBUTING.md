# Contributing

This page is the agreement for everyone who changes the code: people and their AI agents alike.
Francis (@FranzAfun) is the lead. He assigns tasks, reviews and merges every pull request, and is the
only person who releases to `main` and publishes.

The rules for the code are in [AGENTS.md](AGENTS.md). This page is about the process.

## 1. Before you start

- Set up your computer ([docs/SETUP.md](docs/SETUP.md)).
- Read [AGENTS.md](AGENTS.md).
- Read your task: the issue and the brief (target branch, scope, how it will be checked).
- Anything unclear: ask in the issue. Don't guess.

## 2. Branches

```text
main      released code only. Francis only.
develop   where reviewed work comes together. Pull requests go here, unless the task says otherwise.
  feature/<big-feature>            (sometimes) a shared branch for one big feature; the task names it
    feature/<big-feature>-<part>   your branch: one task, one pull request
```

- `develop` was called `test` until December 2026.
- Start from the latest target branch.
- Name it `<type>/<area>-<short-description>`: lowercase, dashes, no names of people or tools.
- Types: `feature/`, `fix/`, `refactor/`, `docs/`, `test/`, `chore/`, `hotfix/` (Francis only, from
  `main`), `finish/` (Francis finishing someone's PR).
- One task, one branch, one PR. Anything else you notice goes in a new issue.
- Never push `main` or `develop`: the push guard refuses it (installed by `dart run tool/install_git_hooks.dart`). Push your own branch
  with `git push -u origin HEAD`.
- A merged branch is finished: delete it.
- Stay up to date, at least daily and before you open or update a PR:
  `git fetch origin; git merge origin/develop`.
- Merge, never rebase: shared history is never rewritten.

## 3. While you work

- Do only your task. Small, necessary touches outside it are fine with a one-line reason.
- Make small Conventional Commits.
- Packages: get them with `flutter pub get`. Adding one needs Francis's OK in the issue first.
  A newer Flutter may rewrite `pubspec.lock`: don't commit that.
- The API is not part of this repository. If the task needs an API change, say so in the issue.
- New settings go in the build command (`--dart-define`), documented in docs/SETUP.md, and in the deploy steps.
- Data: made-up people only, in code, tests and screenshots.
- You answer for what your AI agent writes. Name the agent in the PR.

## 4. Scope: how out-of-scope work is caught, and how nobody is wrongly blamed

The brief's scope block lists the paths that may change. `dart run tool/check_scope.dart --task docs/tasks/<task>.md` puts every changed file in one
of four groups:

| Group | Meaning | What you do |
| --- | --- | --- |
| In scope | Listed by the task (including protected paths the task allows) | Nothing |
| Outside the task's paths | Not listed | One line each in the PR: why it was needed |
| Needs Francis's OK | A protected path the task doesn't allow | Ask in the issue first; explain it in the PR |
| Must be undone | Adds or changes a file that is never committed (`.env`, keys) | Take it out, and tell Francis if it held a real value |

The report also lists packages added or changed, a lock file changed on its own, lines that look private (file and line only), changes to the app ID or Firebase files and a size warning for very large branches.

Fairness:

- A flag is a question, not a verdict.
- You only answer for your own commits. The report compares with the freshly fetched target and names
  whose commits changed each flagged file.
- A wrong scope list is the task's fault, not yours.
- Significant work outside the task moves to its own branch and issue. No blame, just one task per PR.

Protected: native folders and build files, packages, the repository tools, app start, shared code, shared widgets and models, branding, sign-in and API access, push, public links, the design system, repository set-up and the rules. The full list with reasons is in [tool/protected-paths.json](tool/protected-paths.json).

## 5. Pull requests

- Before you open one:
   - the target branch is merged in,
   - `flutter analyze` shows nothing new and `flutter test` ends with no failures,
   - the scope report is run and every flag answered,
   - you used the screens in every state, on small and large phones (and a tablet if it matters), light and dark.
- Open it against the task's target branch, never `main`, and fill in the whole template.
- The template's "Changelog" part: one plain line a user would understand, or "None". Francis copies it into
  [CHANGELOG.md](CHANGELOG.md) when he merges, so don't change that file yourself.
- Security fixes are described by what is better now, never by the weakness: "Sign-in checks are stricter", not
  what could be done before. That goes for branch names, commits, pull requests, review comments and the
  changelog. Think you found a weakness? Tell Francis privately, not in an issue.
- Open it as a draft while you work; mark it Ready for review when the list is done.
- After review: fix on the same branch and reply to every comment.
- There is no CI for the checks: they are the ones you run and report, and the ones the reviewer runs again.
  The only GitHub Action publishes a release (section 8).

## 6. Review, merging and credit

- Two review rounds, then we finish it: a `finish/<their-branch>` from their latest commit and a new
  PR titled "<title> (finished)" saying "Finishes #N". Their PR is closed with "Finished in #M,
  thanks".
- Credit always stays. Every commit keeps its author. A `Co-authored-by` line is only needed when
  someone's work is copied into another person's commit.
- Nobody pushes to another person's branch.
- Merging is "Create a merge commit". Never squash or rebase: every commit on your branch goes into
  `develop` as it is, so keep them small and well named.
- Rules freeze for open PRs: a PR is judged by the rules as they were when it was opened. Francis
  applies later rules at merge. Exceptions: security, data safety, contrast (AA) and build breaks.
- Francis copies the deploy steps into the release runbook.
- Release records name contributors, with their PR numbers.

## 7. Conflicts

- To keep them rare:
  - small PRs,
  - merge `develop` daily,
  - don't reformat code you aren't changing,
  - make the smallest possible change to shared files,
  - deploy steps go in the PR. Francis keeps the release runbook.
- When you resolve one:
  - Decide by the task and the existing behaviour. Keep both sides' intent, and never delete the
    other side's tests.
  - Lock file (`pubspec.lock`): take develop's, run `flutter pub get` (or add your one package again), and commit.
  - Protected files: stop and ask.
  - Say in the PR what conflicted and what you kept.

## 8. Versions, releases and hotfixes (Francis)

**Versions**

- `major.feature.fix`, such as 2.1.3. The last number goes up when a release only fixes things, the middle one
  when it adds something, the first one for a rebuild or a change that older versions can't follow. When a number
  goes up, the ones after it go back to 0.
- The number after the `+` is the Android build number. It goes up by one for every build that is uploaded or
  handed out, also when the version stays the same. It never starts again and is never used twice.
- Each CivicVoice repository has its own version and moves on its own. This one launches as 2.0.0+6.
- The version changes only at a release, never in a feature or fix pull request.

**Releases**

1. Review and test `develop` locally.
2. One `chore(release): x.y.z` pull request into `develop` changes:
   - `pubspec.yaml`: `version: 2.0.0+6`,
   - "Current version" in the README,
   - [CHANGELOG.md](CHANGELOG.md): "Unreleased" becomes `## [x.y.z] - YYYY-MM-DD`, with a new empty "Unreleased"
     above it.
3. `git switch main; git pull; git merge --ff-only develop; ALLOW_MAIN_PUSH=1 git push origin main`.
4. Publishing is a separate step, and Francis does it.
5. Once it is live, tag that commit on `main`: `git tag -a vx.y.z -m "x.y.z"; git push origin vx.y.z` (without
   the build number). The Action in `.github/workflows/release.yml` then publishes the GitHub Release with that
   version's part of the changelog. It refuses a tag that isn't on `main`, doesn't match the version, or has nothing in the changelog.
   A version is tagged once: a mistake gets a new version.

**Hotfixes and the rest**

- Hotfix: `hotfix/<short>` from `main`, merged into `main`, then `git switch develop; git merge main`.
  `develop` always contains `main`.
- Never open a pull request from `develop` to `main`.
- Before handing out a task, make sure `develop` contains `main` and is pushed.

## 9. Never

- Push `main`, `develop` or someone else's branch.
- Commit `.env` files, passwords, keys, tokens or real people's data, anywhere (chats with AI tools
  included).
- Bump versions.
- Add a package or change a protected path without an OK.
- Point local work or tests at the live API.
