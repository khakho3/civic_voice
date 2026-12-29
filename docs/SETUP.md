# Setting up the app locally

## Steps

1. Install Flutter 3.47.x, Git, and Android Studio with an emulator. On Flutter 3.44 many tests fail for
   no real reason.
2. Get the code and switch to `develop`:

   ```sh
   git clone https://github.com/khakho3/civic_voice.git
   cd civic_voice
   git switch develop
   ```

3. Get the packages: `flutter pub get`.
4. Turn on the push guard: `dart run tool/install_git_hooks.dart`.
5. Ask Francis for the DEV Firebase file. Save it as `android/app/src/dev/google-services.json`. Git ignores
   it there; never put it anywhere else.
6. Ask Francis for a Google Maps key. Put it in `android/local.properties` as `GOOGLE_MAPS_API_KEY=<key>`
   (git-ignored).
7. Start your local API, then run the **DEV** app with the API's address.

   Emulator:

   ```sh
   flutter run --flavor dev --dart-define=API_BASE_URL=http://10.0.2.2:4000
   ```

   Phone on USB:

   ```sh
   adb reverse tcp:4000 tcp:4000
   flutter run --flavor dev --dart-define=API_BASE_URL=http://127.0.0.1:4000
   ```

   Phone on the same Wi-Fi: use your computer's own address, `http://<address>:4000`.

8. Sign in with a made-up account.

## Two apps from one folder (Android)

| | DEV app | Live app |
| --- | --- | --- |
| Build with | `--flavor dev` | `--flavor live` |
| Name on the phone | Civic Voice DEV | Civic Voice |
| Icon | Dark, with a DEV label | The normal one |
| App ID | `com.franzafun.civicvoice.dev` | `com.franzafun.civicvoice` |
| Firebase | DEV project, from your own file | Live project |
| API | Your local one, always given | The live one |
| Plain HTTP | Allowed | Blocked |

- They install side by side and don't share a sign-in or data.
- You work with the DEV app. Only Francis builds the live one.
- A build stops with a message when it has no `--flavor`, or when a DEV build has no Firebase file, no
  `API_BASE_URL`, or the live API's address.
- For a smooth app on a phone, add `--profile`.
- Android Studio: Run > Edit Configurations. Build flavor: `dev`. Additional run args:
  `--dart-define=API_BASE_URL=http://10.0.2.2:4000`.
- Links shared from the DEV app, and its Privacy Notice, open the live site. For shared links, add
  `--dart-define=PUBLIC_SITE_URL=<your local web address>`.
- Android 7 shows the normal icon for the DEV app too. The name still tells them apart.
- iPhone: there is no DEV app yet. An iPhone build is always the live app and has never been tried.

## Before every pull request

```sh
flutter analyze
flutter test --concurrency=4
dart run tool/check_scope.dart --task docs/tasks/<task>.md
```

## Every day

`git pull`, `flutter pub get`, run the DEV app with the API address.

## Problems and fixes

- `pubspec.lock` changed although you added nothing: a newer Flutter edited it. Don't commit it.
- About 275 tests fail: you are on Flutter 3.44. Use 3.47.x.
- The map is blank: the Maps key is missing or not allowed for the DEV app ID.
- "No matching client found": your Firebase file is not the DEV one. Ask Francis for it again.

## Safety, always

- Made-up people only.
- Always use `--flavor dev` and pass `API_BASE_URL` for local work.
- Never commit keys, `key.properties`, keystores, Firebase files you were given, or symbols folders.
