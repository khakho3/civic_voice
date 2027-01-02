# CivicVoice

![Platform](https://img.shields.io/badge/Platform-Android-3DDC84)
![Flutter](https://img.shields.io/badge/Flutter-3.x-54C5F8)

CivicVoice is a Flutter-based civic issue reporting platform for Ghana. It connects citizens, municipal authorities, maintenance teams, and government agencies through a transparent, accountable digital pipeline — from issue submission to resolution.

Current version: 2.1.0+7

The app talks to the CivicVoice API at [`https://api.civicvoice.eraaxis.com`](https://api.civicvoice.eraaxis.com). The API is hosted on AWS and all application traffic uses HTTPS.

---

## Vision

> To become Ghana's trusted digital platform for reporting, tracking, and resolving civic issues by connecting citizens, municipal authorities, and government agencies through transparent and accountable service delivery.

## Mission

> CivicVoice empowers citizens to report community issues quickly and accurately using mobile technology while enabling municipal authorities and government agencies to manage, track, and resolve those issues through a centralized digital platform.

---

## Project Overview

CivicVoice allows citizens to report civic issues including:

- Potholes and damaged roads
- Flooding and blocked drains
- Broken streetlights
- Waste disposal and sanitation issues
- Water leaks
- Damaged public infrastructure

Each report captures location (GPS), photographic evidence, a description, and a category. Reports move through a defined workflow — submission, verification, assignment, progress updates, and resolution — with status visibility for the reporting citizen at every stage.

---

## Technology Stack

| Layer | Technology |
|---|---|
| UI Framework | Flutter 3.x (Dart) |
| Authentication | Firebase Authentication |
| Backend API | Node.js / Express |
| Database | PostgreSQL / Prisma |
| API Hosting | AWS (`api.civicvoice.eraaxis.com`) |
| File Uploads | Backend-managed report and profile uploads |
| Push Notifications | Firebase Cloud Messaging |
| Location Services | Geolocator |
| Maps | Google Maps Flutter |
| Design & Prototyping | Figma / Stitch |
| Version Control | GitHub |

---

## Design System

The application is built on the **Civic Glass** design language — a custom system that draws from Apple HIG, Microsoft Fluent, Material 3, Linear, Vercel, and Government UX Principles. It is optimised for readability, accessibility, and civic trust.

- **Accessibility target:** WCAG 2.2 AA minimum, AAA as goal
- **Responsive breakpoints:** 320px · 375px · 428px · 768px

---

## User Roles

| Role | Description |
|---|---|
| Guest Citizen | Reports issues without registration (CR-001) |
| Registered Citizen | Full reporting, tracking, and profile management |
| Municipal Officer | Reviews, verifies, and assigns incoming reports |
| Maintenance Team | Receives task assignments and submits resolution evidence |
| Ministry Supervisor | Views aggregated analytics and regional performance reports |
| System Administrator | System-wide user management, account provisioning, and role assignment |

---

## Modules

All six modules have been integrated into the release application.

### Issue 01 — Authentication & Profile
Splash, Welcome, Login, Registration, Forgot Password, and Profile screens. Only Citizens self-register; all other roles are provisioned by an Admin.

### Issue 02 — Citizen Reporting
Dashboard, Create Report, Category Selection, Location Selection, Photo Upload, Preview, Success, My Reports, and Report Details screens. Supports guest reporting without prior registration.

### Issue 03 — Municipal Officer Module
Dashboard, Incoming Reports, Report Review, Verify/Reject, Assign Team, Active Reports, Report Progress, Resolved Reports, and Profile screens. Includes full audit logging. Citizen contact information is accessible only to Officers.

### Issue 04 — Maintenance Team Module
Dashboard, Assigned Tasks, Task Details, Update Progress, Upload Evidence, Task Completed, and Profile screens. Photo evidence is required before a task can be marked complete. Citizen PII is not visible to this role.

### Issue 05 — Ministry Supervisor Module
Analytics Overview, Regional Breakdown, Category Trends, Response Time Reports, Export Data, and Ministry Profile screens. This role sees aggregated data only — no citizen PII is accessible.

### Issue 06 — System Administrator Module
Admin Dashboard, User Management, Create Account, Edit Account, Deactivate Account, Role Assignment, Audit Log, and Admin Profile screens. All non-citizen accounts (Municipal Officer, Maintenance Team, Ministry Supervisor) are provisioned by this role.

---

## Repository Structure

The code map is in [ARCHITECTURE.md](ARCHITECTURE.md).

---

## Branch Strategy

| Branch | Purpose |
|---|---|
| `main` | Released code only |
| `develop` | Where reviewed work comes together |
| `<type>/<area>-<short-description>` | One task, one pull request into `develop` |

`develop` was called `test` until December 2026. The full agreement is in [CONTRIBUTING.md](CONTRIBUTING.md).

---

## Smoke check

`flutter test test/smoke_test.dart` takes a few seconds: do sign-in and create account open, and does
each role still reach its Home? Sign-in is faked and nothing leaves your computer.

## Getting Started

Full steps: [docs/SETUP.md](docs/SETUP.md). In short:

```bash
flutter pub get
dart run tool/install_git_hooks.dart
flutter run --flavor dev --dart-define=API_BASE_URL=http://10.0.2.2:4000
```

`--flavor dev` is the DEV app, which installs next to the live one and always needs the address of a test API (ask Francis).

### Build the Android APK

Francis makes release builds, from `main` only. They are signed with the upload key ([docs/SETUP.md](docs/SETUP.md), "Signing a live release") and stop without it:

```bash
git switch main
flutter pub get
flutter analyze
flutter test --concurrency=4
flutter build appbundle --release --flavor live --split-debug-info=../civic_voice_symbols/<version>
flutter build apk --release --flavor live --split-per-abi --split-debug-info=../civic_voice_symbols/<version>
```

- **Google Play** takes the app bundle, `build/app/outputs/bundle/liveRelease/app-live-release.aab`, and sends each phone only its own part.
- **Handing out an APK directly:** use `build/app/outputs/flutter-apk/app-arm64-v8a-live-release.apk` (nearly every phone) or `app-armeabi-v7a-live-release.apk` (older 32-bit phones). Leave out `--split-per-abi` for one larger APK that runs on all of them, `app-live-release.apk`.
- **Keep the symbols folder.** `--split-debug-info` makes the app smaller by moving Dart's debug names out of it. Without that folder a crash report from this exact build can't be read (`flutter symbolize -i <stack trace file> -d <the .symbols file for that phone type>`). Keep one folder per released version, outside this repository, and never commit it.

---

## Contributing

Read [AGENTS.md](AGENTS.md) (the rules) and [CONTRIBUTING.md](CONTRIBUTING.md) (the process). Pull
requests go to `develop`, never to `main`.

---

## Authors

- Hassan Abdul Aziz ([@khakho3](https://github.com/khakho3))
- Francis Afun Kekeli ([@FranzAfun](https://github.com/FranzAfun))
- Abdul Latif Osman Sani ([@latifsani7](https://github.com/latifsani7))
- Kingsben Ofosu Amoako ([@Kingsben](https://github.com/Kingsben))
- Anorful Kingsley ([@kingsley-anord](https://github.com/kingsley-anord))

---

## License

This project was developed as part of a university coursework project.
