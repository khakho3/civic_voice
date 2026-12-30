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
7. Run the DEV app: follow "Every day" below. Sign in with a made-up account.

## Every day: build, try it, open the PR

1. `git pull`, `flutter pub get`, then make your change on your own branch.
2. Ask Francis which API address to use for testing. The live one is refused.
3. Connect a phone, or start the emulator. `flutter devices` must list it.
   - **Cable:** turn on USB debugging (Settings > Developer options), plug the phone in and accept the question
     on its screen.
   - **Wireless (Android 11 or later):** phone and computer on the same Wi-Fi.
     1. Phone: Settings > Developer options > Wireless debugging, turn it on, then tap "Pair device with
        pairing code".
     2. Computer: `adb pair <address:port>` with the address in that pairing box, then type the code.
     3. Computer: `adb connect <address:port>` with the address on the main Wireless debugging screen. Its
        port is a different one.

     Pairing is needed once per computer. Step 3 is needed again when the phone doesn't show up; its port
     changes.
   - Developer options are hidden until you tap Settings > About phone > Build number seven times.
   - `adb` is not found: it is in the Android SDK's `platform-tools` folder.
4. Run the DEV app with that address, on a phone or the emulator:

   ```sh
   flutter run --flavor dev --dart-define=API_BASE_URL=<address>
   ```

   Only when the API runs on this same computer:
   - Emulator: the address is `http://10.0.2.2:4000`.
   - Phone, by cable or wireless: run `adb reverse tcp:4000 tcp:4000` first, and again after the phone was
     disconnected. The address is `http://127.0.0.1:4000`.
5. Try your change in "Civic Voice DEV". Press `r` in the terminal to see a code change at once.
6. Run the checks in "Before every pull request", then open the PR into `develop`.

## Two apps from one folder (Android)

| | DEV app | Live app |
| --- | --- | --- |
| Build with | `--flavor dev` | `--flavor live` |
| Name on the phone | Civic Voice DEV | Civic Voice |
| Icon | Dark, with a DEV label | The normal one |
| App ID | `com.franzafun.civicvoice.dev` | `com.franzafun.civicvoice` |
| Firebase | DEV project, from your own file | Live project |
| API | A test one, always given | The live one |
| Plain HTTP | Allowed | Blocked |

- They install side by side and don't share a sign-in or data.
- You work with the DEV app. Only Francis builds the live one.
- A build stops with a message when it has no `--flavor`, or when a DEV build has no Firebase file, no
  `API_BASE_URL`, or the live API's address.
- For a smooth app on a phone, add `--profile`.
- Android Studio: Run > Edit Configurations. Build flavor: `dev`. Additional run args:
  `--dart-define=API_BASE_URL=<address>`.
- Links shared from the DEV app, and its Privacy Notice, open the live site. For shared links, add
  `--dart-define=PUBLIC_SITE_URL=<your local web address>`.
- Android 7 shows the normal icon for the DEV app too. The name still tells them apart.
- iPhone: there is no DEV app yet. An iPhone build is always the live app and has never been tried.

## Signing a live release (Francis)

`--flavor live --release` is signed with the upload key and stops without it. Everything else, the DEV app and debug
or profile builds, uses the debug key and needs none of this.

Create `android/key.properties` (git-ignored) with these three lines:

```properties
storeFile=<path to the upload key, with forward slashes>
storePassword=<password>
keyAlias=upload
```

- The key and this file never go in the repository, a chat or a screenshot. Keep a second copy of the key somewhere
  safe.
- On Windows too, write the path with `/`. A backslash is dropped, so write one in the password as two.
- The key is a PKCS12 key store, so the one password opens both the store and the key.
- Maps in a build signed with this key work once the Google Maps key allows `com.franzafun.civicvoice` with the
  upload key's SHA-1. Installs from Google Play carry Google's own signing key, so that SHA-1 is needed too.
- The live app on a phone was signed with another key: Android refuses the update
  (`INSTALL_FAILED_UPDATE_INCOMPATIBLE`). Uninstall it once, then install.

## Before every pull request

```sh
flutter analyze
flutter test --concurrency=4
dart run tool/check_scope.dart --task docs/tasks/<task>.md
```

## Problems and fixes

- `pubspec.lock` changed although you added nothing: a newer Flutter edited it. Don't commit it.
- About 275 tests fail: you are on Flutter 3.44. Use 3.47.x.
- The map is blank: the Maps key is missing or not allowed for the DEV app ID.
- "Can't reach CivicVoice" on a phone: the API isn't running, the phone isn't on the right Wi-Fi, or `adb reverse`
  has to be run again.
- `INSTALL_FAILED_UPDATE_INCOMPATIBLE`: the DEV app on the phone was built on another computer. Uninstall
  "Civic Voice DEV", never the live app, and run again.
- "No matching client found": your Firebase file is not the DEV one. Ask Francis for it again.

## Safety, always

- Made-up people only.
- Always use `--flavor dev` and pass `API_BASE_URL` for local work.
- Never commit keys, `key.properties`, keystores, Firebase files you were given, or symbols folders.
