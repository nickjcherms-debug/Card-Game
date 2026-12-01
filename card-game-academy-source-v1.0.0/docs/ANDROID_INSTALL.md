# Installing on Android (phone or tablet)

1. On the Android device, open **Google Drive** → `Card-Game-Academy/releases/android/` →
   tap `card-game-academy-v1.0.0.apk` → **Download** (or open with *Package installer*).
2. Android will ask to allow installs from this source: **Settings → Install unknown apps →
   Drive (or Files/Chrome) → Allow from this source**. You can turn this off again afterwards.
3. Tap **Install**, then **Open**. Google Play Protect may show a warning because the app is not from the
   Play Store; choose *More details → Install anyway* if you trust this file.

## Verify the file (optional)
Compare the APK's SHA-256 with `checksums/SHA256SUMS.txt`. On Windows:
`certutil -hashfile card-game-academy-v1.0.0.apk SHA256`

## Upgrading
Install the new APK over the old one. Your progress is kept **as long as both versions were signed with
the same release key**. Never uninstall first unless the installer refuses — uninstalling erases local progress
(use *Settings → Back up progress* first).

Requirements: Android 7.0 or newer is expected to work (exact minimum follows the Flutter version used to build).
