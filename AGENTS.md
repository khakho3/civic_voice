# AGENTS.md

**This repository is public: everything in it, history and commit messages included, can be read by
anyone.**

This is the CivicVoice mobile app, where people report public problems (roads, water, light) and
district assemblies deal with them. Roles: Citizen, Municipal, Maintenance, Ministry and Admin. It is
Flutter (Dart 3.12 or later) with Firebase for sign-in and push and Google Maps, and it talks to the
CivicVoice API. A web app shows the same product in the browser. Screens and logic are in
`lib/features/<role>/`, shared code in `lib/core`, `lib/widgets`, `lib/services` and `lib/models`, tests
in `test/`, tools in `tool/`, notes in `docs/`.

These rules apply to every agent and every person. Start every task by reading your task brief
([docs/tasks/](docs/tasks/README.md)) and its issue, [CONTRIBUTING.md](CONTRIBUTING.md), then the code
you will change and the code next to it. If the task, the code and these rules disagree, stop and ask
in the issue or PR; don't invent an answer.

## 0. Talking to Francis

- Be concise but clear. Lead with the result. Short bullets, plain words, no preamble.
- Talk straight: if something is wrong, say so with the reason.
- Never guess; ask.
- Details go in files, not in long chat replies.
- Every work report ends with what changed (files), how to test (exact steps) and what's next.

## 1. Working on a task

- Work only on your assigned branch. Never on `main` or `develop`, never on someone else's branch.
- Do only the task, inside its scope paths. Anything else needs a one-line reason in the PR. Protected
  paths need Francis's OK first.
- Make small Conventional Commits (`feat`, `fix`, `refactor`, `docs`, `test`, `chore`).
- Before you say done, run `flutter analyze`, `flutter test --concurrency=4` and
  `dart run tool/check_scope.dart --task docs/tasks/<task>.md`. Fix what fails. Never silence a lint
  rule or skip a test.
- Use the screens you changed.
- Security fixes: say what is better now, never what the weakness was, also in commit messages
  ([CONTRIBUTING.md](CONTRIBUTING.md), section 5).
- Fill in the whole PR template, including the scope report, the deploy steps and the agent's name.
- Stop anything you left running. Delete your own temp files and logs.

## 2. The non-negotiables

Reviews cite these by number.

### Safety and data

1. No secrets or real people anywhere: code, tests, fixtures, logs, docs, screenshots, PRs, issues,
   prompts.
2. Made-up people only: Genny Amadapah, genny@example.com, 024 123 4567. The older test numbers
   0240000000 and 0200000000 are fine too. Synthetic accounts get `@example.invalid` addresses.
3. Work with a local API or fakes. No real SMS, push or AI calls. Never production keys.
4. Real user data never goes into a coding agent or a chat with an AI tool. The only AI that sees any
   of it is the AI helper in the product, and only what rule 11 allows.

### The product

5. The API decides: roles, areas, status changes, the assembly, categories, limits. A client shows the
   answer and never works out its own. Hiding a button is not security.
6. A report's assembly comes from its pin, by the API. No client asks for it or guesses.
7. Who sees what: the public page and the share text never carry a name, phone number or typed
   address. A reporter's contact details are for the staff handling the report (Municipal officers and
   Admins). Maintenance and Ministry never see them.
8. Report pages stay out of search engines, by "noindex", not by blocking them in robots.txt.
9. Don't promise what isn't true. The Privacy Notice (one text, in the web repository) says what is
   collected, kept and sent. A change to any of that changes the notice in the same release, with
   Francis's OK.
10. Never describe CivicVoice as a government app.
11. Gideon, the AI helper, suggests and people decide. It is never sent the reporter's name, phone
    number, photos or position, and every screen works without it. A person's own category choice
    always wins.
12. Web and app match: same words, order, icons and steps. A screen change says in its PR what the web
    app needs.
13. What Francis has accepted wins over Figma. A conflict is a question for him, not a quiet change.
14. AA contrast in light and dark, measured. Reduced motion respected. Long explanations go behind the
    info icon.
15. Photos: at least 2 on a report, 3 to 5 on finished work. Location is read on the device and sent as
    its own fields.

### This repository

16. Local work uses the DEV app: `--flavor dev --dart-define=API_BASE_URL=...`. **`--flavor live`, and
    any build that isn't Android, talks to the live API unless that address is given.** Widget tests
    point `ApiClient.baseUrl` at an address that can't answer.
17. [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) is the design source. Colours, type, spacing, radius,
    motion and elevation come from the tokens in `lib/core/theme`; no raw values in widgets. A missing
    token is raised, not invented.
18. Icons are Lucide, through `AppIcons`. Type is Inter, through the theme. Images are named in
    `AppAssets`, never as a path in a widget.
19. Use the shared pieces in `lib/widgets` and `lib/core/widgets`, don't re-make them:
    `showAppMessage`, `ChoiceRow`, `showConfirmDialog`, `showCivicBottomSheet`, `InfoButton`,
    `ReportStatusBadge`, `BusyIndicator`, `SearchFilterList`.
20. Every screen handles the states it can be in: loading, empty, error, success, offline, slow or
    "server can't be reached", permission and disabled.
21. Accessibility: WCAG 2.2 AA, 48 px touch targets, a label on every icon-only control, system text
    size respected. Check widths 320, 375 and 428, and a tablet where the screen has a wide layout.
22. A new permission needs Francis's OK and a plain reason on screen. `READ_MEDIA_IMAGES` was removed on
    purpose.
23. The app ID `com.franzafun.civicvoice` never changes. The DEV app is the same ID with `.dev`.
24. Signing keys, passwords and symbols folders never enter the repository.
25. Never add or remove a navigation destination without Francis's OK.

### Code quality

26. Meaningful names. Small widgets with one job. UI kept apart from business logic. Reuse instead of
    copying. Imports organised. `flutter analyze` shows nothing new.

### Words on screens

27. New work has no helper text by default: no small explaining lines under fields, cards, buttons, headings
    or choices. Labels, layout and good defaults make the screen clear. Existing screens are not stripped
    for this.
    - A problem is explained in its error message, when it happens, in one short sentence.
    - A hint stays only if most people would get it wrong without it, or if it is about cost, privacy or
      something that can't be undone. A few words at most.
    - Background detail that is really needed goes behind the info icon, mostly on admin and staff screens.
    - Before finishing, reread every line on the screen and remove what the person doesn't need. If a hint
      stays, the PR says which one and why.

## 3. Where the truth lives

| Need | Read |
| --- | --- |
| What it is, stack, version | [README.md](README.md) |
| Code map | [ARCHITECTURE.md](ARCHITECTURE.md) |
| Design | [docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md) |
| Local set-up | [docs/SETUP.md](docs/SETUP.md) |
| Process | [CONTRIBUTING.md](CONTRIBUTING.md) |
| Versions and what changed | [CONTRIBUTING.md](CONTRIBUTING.md), section 8, and [CHANGELOG.md](CHANGELOG.md) |
| Tasks | [docs/tasks/](docs/tasks/README.md) |
| Reviews | [docs/REVIEWING.md](docs/REVIEWING.md) |
| Protected paths | [tool/protected-paths.json](tool/protected-paths.json) |

Dated notes and team hand-offs in docs/ are history, not rules. Where they disagree with this file,
this file wins.

## 4. Architecture in one breath

`lib/main.dart` starts Firebase, the theme and the named routes; a screen in
`lib/features/<role>/screens` reads through that feature's service, which calls
`lib/services/api_client.dart`, the one door to the API with the sign-in token. Gotchas: the API
address is fixed at build time; a newer Flutter may rewrite `pubspec.lock`; Flutter before 3.47 fails
many tests for no real reason.

## 5. Commands

```sh
flutter pub get
dart run tool/install_git_hooks.dart    # once per clone: the push guard
flutter analyze
flutter test --concurrency=4
dart run tool/check_scope.dart --task docs/tasks/<task>.md
flutter run --flavor dev --dart-define=API_BASE_URL=http://10.0.2.2:4000
```

## 6. Done means

- It matches the task's "Done when".
- Every state is handled, with AA contrast in both themes.
- Tests are written and passing, and `flutter analyze` shows nothing new.
- The scope report is answered and the deploy steps are listed.
- Docs are updated where behaviour changed.
- You used it on a device or emulator.

## 7. When asked to review a PR

Follow [docs/REVIEWING.md](docs/REVIEWING.md). Don't merge, approve, push or post unless Francis says so
for that PR.
