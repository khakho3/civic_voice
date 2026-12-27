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
5. Ask Francis for the development Firebase settings and a Google Maps key. Put the Maps key in
   `android/local.properties` as `GOOGLE_MAPS_API_KEY=<key>` (git-ignored), or pass it with
   `--dart-define`. Don't commit changed Firebase files.
6. Start your local API, then run the app with its address. **Without `API_BASE_URL` the app talks to
   the live API.**

   Emulator:

   ```sh
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:4000
   ```

   Phone on USB:

   ```sh
   adb reverse tcp:4000 tcp:4000
   flutter run --dart-define=API_BASE_URL=http://127.0.0.1:4000
   ```

7. Sign in with a made-up account.

## Before every pull request

```sh
flutter analyze
flutter test --concurrency=4
dart run tool/check_scope.dart --task docs/tasks/<task>.md
```

## Every day

`git pull`, `flutter pub get`, run with the API address.

## Problems and fixes

- `pubspec.lock` changed although you added nothing: a newer Flutter edited it. Don't commit it.
- About 275 tests fail: you are on Flutter 3.44. Use 3.47.x.
- The map is blank: the Maps key is missing or not allowed for your build.

## Safety, always

- Made-up people only.
- Always pass `API_BASE_URL` for local work.
- Never commit keys, `key.properties`, keystores or symbols folders.
