# Native iOS — what is and is not possible from Windows

The Flutter code is fully cross-platform, and the CI workflow's `ios` job compiles the app for iOS
on a free GitHub macOS runner (`flutter build ios --release --no-codesign`) and uploads the generated
Xcode project. **No signed IPA has been produced**, because signing requires an Apple account and
Apple's certificates — that cannot be done from Windows or for free on GitHub.

## Options
| Option | Cost | Notes |
|---|---|---|
| **PWA (recommended)** | Free | See `PWA_INSTALL.md`. Works on iPhone and iPad today. |
| Xcode + free Apple ID ("Personal Team") on a Mac | Free (needs access to a Mac) | Install to your own devices via USB. The app stops opening after **7 days** and must be re-installed; small limit on the number of apps. |
| Apple Developer Program | Annual fee | Year-long signing, TestFlight for family testers, App Store. |

## Building on a Mac (when one is available)
```bash
./scripts/prepare_platforms.sh
open ios/Runner.xcworkspace
```
In Xcode: *Runner → Signing & Capabilities → Team* (choose your Apple ID), set a unique
*Bundle Identifier* (e.g. `com.yourname.cardgameacademy`), connect the iPhone, select it and press **Run**.
The project already supports iPhone and iPad, portrait and landscape, and safe areas.

## Important
- An `.ipa` placed in Google Drive is **not** installable by tapping it — iOS only installs apps signed for
  that device or distributed by Apple.
- Do not use tools that bypass Apple's signing; they can compromise the device.
