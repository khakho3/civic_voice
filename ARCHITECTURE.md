# Architecture

## Purpose

The mobile client for CivicVoice. It shows what the API decides, and matches the web app screen for
screen.

## Project structure

```text
lib/
  main.dart     start-up, named routes, app-wide gates
  features/     one folder per area: authentication, citizen, municipal, maintenance,
                ministry, admin (screens, widgets, models, services)
  core/         theme tokens, constants, navigation, a few shared widgets
  widgets/      shared pieces used across features
  services/     API client, sign-in, push, live updates, caching
  models/       shared data models
  utils/        small helpers
assets/         branding and fonts
test/           widget and service tests
tool/           repository tools
```

## Screens and routing

Named routes, registered in `lib/main.dart`. Each role has its own dashboard and navigation; wide
screens use a sidebar and side-by-side list and detail.

## The screen, service and data pattern

A screen reads through its feature's service; services call `ApiClient`, which adds the token and turns
refusals into plain messages. Models come from `models/` or the feature's own `models/`.

## Sign-in and protection

Firebase holds the session after the API has checked the password. An optional biometric lock and an idle
sign-out protect an open app, and some screens are hidden from screenshots and the app switcher. The API
checks every request.

## Starting up and staying current

The app handles being offline or unable to reach the server at start, a maintenance notice from the API
and a minimum app version. While open, live updates say "this changed" and the screen reads it again.

## Reporting

A report has photos taken or picked on the device, a pin on the map, a title and a description. The
assembly comes from the API. Unfinished drafts stay on the phone.

## Notifications

Push through Firebase Cloud Messaging; the in-app inbox is read from the API.

## Theme

Tokens in `lib/core/theme`, light and dark. The design source is
[docs/DESIGN_SYSTEM.md](docs/DESIGN_SYSTEM.md).

## Conventions

Feature-first folders. Tests in `test/`, run with `flutter test --concurrency=4`. Update this file in the
same PR whenever behaviour changes.
