# Building on Windows 11 (optional)

All tools below are free.

1. **Git for Windows** — https://git-scm.com/download/win
2. **Flutter SDK 3.50.x (stable)** — https://docs.flutter.dev/get-started/install/windows
   Extract to e.g. `C:\dev\flutter` and add `C:\dev\flutter\bin` to *PATH*.
3. **Android Studio** — https://developer.android.com/studio . In *SDK Manager* install the latest
   Android SDK Platform, *Android SDK Command-line Tools* and *Build-Tools*. Accept licences:
   `flutter doctor --android-licenses`
4. **VS Code** (optional) with the *Flutter* extension.
5. Check everything: `flutter doctor` (the iOS/Xcode line will always be ✗ on Windows — expected).

## Build
```powershell
cd card-game-academy
powershell -ExecutionPolicy Bypass -File scripts\prepare_platforms.ps1   # creates android/ios/web scaffolding
flutter pub get
dart run tool/run_engine_tests.dart      # rules-engine tests
flutter test test/widget_test.dart       # UI smoke tests
flutter run                              # run on an emulator or a USB-connected phone
```

### Signed release APK
Create `android\key.properties` (never commit it — it is in `.gitignore`):
```
storePassword=<password>
keyPassword=<password>
keyAlias=cga-release
storeFile=C:/Users/<you>/keys/card-game-academy-release.jks
```
Then:
```powershell
flutter build apk --release
certutil -hashfile build\app\outputs\flutter-apk\app-release.apk SHA256
```
The APK is at `build\app\outputs\flutter-apk\app-release.apk`.

### Web/PWA
```powershell
flutter build web --release --no-web-resources-cdn --base-href /card-game-academy/
```
Output: `build\web` (must be served over HTTPS — see `PWA_INSTALL.md`).
