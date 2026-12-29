# Reviewing a pull request

For Francis and his reviewing agent. Contributors are welcome to read it: it is exactly how their work
is checked. There is no CI, so the review is the check: the reviewer runs everything again and compares
the result with the task, not only with the PR text.

## The reviewing agent's job and limits

- It reviews, runs the checks and drafts the review from [templates/review.md](templates/review.md).
- It does not merge, approve, push or post unless Francis says so for that PR.
- It gives Francis the draft and a recommendation: merge / changes / finish / split.
- It works on a clean checkout, with SMS, push and AI cut off, and never uses production data.

## Steps

1. Read the task first (issue and brief: target, scope, acceptance), then the PR.
2. Check out the PR and bring in the target branch:
   - `gh pr checkout <N>`
   - `git rev-parse --short HEAD`: the review names this head.
   - `git fetch origin; git merge origin/<target>`, locally only, never pushed. A conflict here is a
     change to request.
   - Drop the local copy afterwards.
3. Run the scope report: `dart run tool/check_scope.dart --task docs/tasks/<task>.md` (add `--base origin/<target>` for a feature branch). For each
   flag, read the PR's answer and decide: fine / needs Francis / move it to its own PR. "Must be
   undone" is always a change requested. Only flag a person for files their own commits changed.
4. Run the checks.
   Run `flutter pub get`, `flutter analyze` and `flutter test --concurrency=4`. When native code,
   packages or build files changed, also build the Android app (`flutter build apk --debug --flavor dev --dart-define=API_BASE_URL=http://10.0.2.2:4000`).
5. Read the diff against [AGENTS.md](../AGENTS.md) and the task. Look hardest at:
   - anything that works out a role, area, status or category that the API should decide,
   - shared widgets re-made by hand,
   - colours outside the theme, and contrast in light and dark,
   - offline, slow and "server can't be reached" states,
   - permissions, the app ID, signing files and anything private,
   - whether the web app needs the same change.
6. Use the screens: every state the PR touches, on small and large phones, light and dark.
7. Write the review from the template: thanks and what's good, the round number, what was checked
   (commit, commands, counts), numbered changes (file, problem, fix, test), answers to their
   questions, items for later. Keep the points few and targeted: a risk, a rule or a clearly better
   approach, not style nits. Save the draft under `reports/reviews/pr-<N>-round-<k>.md` (git-ignored).
8. Francis decides: post it (`gh pr review <N> --request-changes --body-file ...` or `--comment`), or
   merge.

## Decisions

| Situation | Do |
| --- | --- |
| Checks pass, matches the task, flags explained | Merge |
| Fixable problems, round 1 or 2 | Request changes, with a numbered list |
| Still gaps after round 2 | Finish it |
| Significant work outside the task | Ask to move it to its own branch and issue; review the rest |
| Protected path the task didn't allow, without asking | Stop; Francis decides first |
| Changes an existing migration, adds secrets or real data | Changes requested, always |

Rules freeze, as in [CONTRIBUTING.md](../CONTRIBUTING.md) section 6.

## Merging

- `gh pr merge <N> --merge`. Never `--squash` or `--rebase`: everyone's commits stay as they made them.
- Delete the branch.
- Francis copies the deploy steps into the release runbook.
- Francis copies the changelog line under "Unreleased" in [CHANGELOG.md](../CHANGELOG.md).

## Finishing a PR after round 2

```sh
gh pr checkout <N>
git switch -c finish/<their-branch>
# fixes, in small commits
git push -u origin HEAD
gh pr create --base <target> --title "<their title> (finished)" --body "Finishes #<N>. ..."
gh pr close <N> --comment "Finished in #<M>, thanks!"
```

Never push to their branch. Never rewrite their commits.
