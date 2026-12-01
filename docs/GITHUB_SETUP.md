# Free cloud builds with GitHub (no installs on your PC)

GitHub Actions builds the app for you on GitHub's servers. It is free for **public** repositories
(also free for private ones within the monthly minute allowance, but GitHub Pages hosting of the
web app requires a public repo on a free account). The code contains no secrets; your signing key
is stored as an encrypted *repository secret* that is never shown publicly.

## 1. Create the repository
1. Sign in at github.com (create a free account if needed).
2. Click **+ → New repository**. Name it `card-game-academy`. Choose **Public**. Do **not** add a README. Create.
3. On the empty repo page click **uploading an existing file**.
4. Unzip `card-game-academy-source-v1.0.0.zip` on your PC and drag **the contents of the folder**
   (including the hidden `.github` folder — on Windows enable *View → Show → Hidden items*) into the upload box.
   GitHub accepts up to 100 files per upload; if it complains, upload `lib/` in a second commit.
5. Click **Commit changes**.

> Tip: GitHub Desktop (free, Windows) makes later updates easier: *File → Add local repository*, then *Push*.

## 2. Add the signing key secrets
**Settings → Secrets and variables → Actions → New repository secret**. Create these four
(values are in `SIGNING-KEY-README.txt`, which you received separately):

| Name | Value |
|---|---|
| `CGA_KEYSTORE_BASE64` | entire contents of `keystore-base64.txt` |
| `CGA_KEYSTORE_PASSWORD` | the store password |
| `CGA_KEY_ALIAS` | `cga-release` |
| `CGA_KEY_PASSWORD` | the key password (same as store password) |

Without these secrets the build still works but the APK is debug-signed.

## 3. Turn on GitHub Pages
**Settings → Pages → Build and deployment → Source: GitHub Actions.**

## 4. Run the build
**Actions → Build & Test → Run workflow** (it also runs automatically on every push to `main`).
About 10–20 minutes later:

- **Android APK**: open the finished run → *Artifacts* → `android-apk` (zip containing the APK,
  `SHA256SUMS.txt` and `signature.txt`, which shows the signing certificate's SHA-256 — it should be
  `83:52:39:7B:C8:A8:F0:84:DB:92:B2:F2:AA:0B:87:1B:21:64:89:DA:35:C5:C0:BA:49:E4:ED:04:A9:C5:24:77`).
- **Web app**: `https://<your-username>.github.io/card-game-academy/`
- **iOS**: the `ios` job proves the app compiles for iOS and uploads the generated Xcode project
  (unsigned — see `IOS_BUILD.md`).

## 5. Make a versioned release (optional)
**Releases → Draft a new release → Choose a tag → type `v1.0.0` → Create new tag → Publish.**
The workflow attaches the signed APK and checksums to the release.

## If a job fails
- `test` job: the *Rules-engine tests* step must pass. The widget-test step reports layout problems.
  Copy the red error lines and share them — they show exactly which file and line to fix.
- `android` job: check the four secrets are spelled exactly as above.
