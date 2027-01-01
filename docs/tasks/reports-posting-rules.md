# Posting rules and flagging a report

**Target branch:** `develop`
**Branch to create:** `claude/project-thread-0i6wd6`
**Issue:** none (agreed with Francis on 1 January 2027)
**Assigned to:** Claude · **Reviewer:** Francis

## Why

Google Play asks every app that shows what other people write for posting rules and a way to flag content. Its
listing rules also want it clear that CivicVoice is not a government app.

## What to build

1. Nearby Reports: "Flag as inappropriate" under a report. Pick what is wrong and send. The report leaves the list.
2. "Is this already reported?": "Flag" on every report that isn't the person's own.
3. Check and send: "By sending, you agree to the posting rules." The rules open in a sheet.
4. About: "CivicVoice is independent. It is not a government app." and a Posting rules row.
5. Help Desk: these requests are labelled "Flagged report".
6. Public pages (Super Admin): a report can also be hidden while it waits for its review.

## Scope: the paths you may change

```scope
lib/features/citizen/
lib/features/help/models/help.dart
lib/features/admin/widgets/public_pages_panel.dart
lib/features/authentication/screens/about_screen.dart
lib/services/api_client.dart
test/
docs/tasks/reports-posting-rules.md
```

## Out of bounds

The Privacy Notice, sign-up, and what officers see.

## Rules that matter most here

Same words, order and icons as the web. No helper text by default. The line above Send report stays, because
people must accept the rules before they post.

## Done when (acceptance)

- [ ] Guests and citizens can flag someone else's report, never their own
- [ ] A refusal keeps the choice and says why
- [ ] The rules open without losing the draft
- [ ] Phone and wide screens, light and dark
- [ ] Tests cover each of the above

## Questions and answers

- Why "Flag" and not "Report"? In CivicVoice a report is the issue someone sends.
