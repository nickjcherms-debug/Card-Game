# Card Game Academy

A cross-platform Flutter app that teaches classic card games with interactive lessons,
practice drills, a built-in offline coach, computer opponents and an optional online AI tutor.

**All ages · offline-first · pretend chips only (no real money, purchases, ads or tracking).**

## Status — Milestone 1 (v1.0.0)

| Game | Playable | Lessons (Beg / Int / Adv) | Drills | Computer opponents |
|---|---|---|---|---|
| Blackjack | ✅ | ✅ ✅ ✅ (+ counting) | Strategy drill, rule-matched chart, Hi-Lo counting | Dealer by table rules |
| Hearts | ✅ | ✅ ✅ ✅ | — | Beginner / Intermediate / Advanced |
| Texas Hold'em (no-limit) | ✅ | ✅ ✅ ✅ | Hand ranking, pot odds & outs | Beginner / Intermediate / Advanced |
| Spades | ✅ | ✅ ✅ ✅ | — | Beginner / Intermediate / Advanced |
| Gin Rummy | ✅ | ✅ ✅ ✅ | — | Beginner / Intermediate / Advanced |
| 18 more games (Euchre, Bridge, Solitaire, …) | ❌ listed as *Coming later* | — | — | — |

Games are only marked playable once their rules engine is implemented and tested.
See [`docs/VERIFICATION_REPORT.md`](docs/VERIFICATION_REPORT.md) for exactly what has been verified.

## Highlights

- **Rules engines in pure Dart** (`lib/core`, `lib/games/*`) — independent of the UI and tested on the plain Dart VM
  (`dart run tool/run_engine_tests.dart`: 87 tests incl. 10,000 blackjack rounds, 100 Hearts games, 100 Spades games, 500 Hold'em hands, 200 Gin games).
- **Blackjack basic strategy is calculated, not copied**: an exact infinite-deck expected-value model produces the chart
  for whatever table rules you choose (H17/S17, 3:2 vs 6:5, double rules, DAS, surrender). Its output matches published multi-deck charts.
- **Fair opponents**: computer players never see hidden cards. Advanced Hearts/Spades players sample possible deals consistent
  with public information; poker bots estimate equity against random hands.
- **Offline coach** on every table (rule-grounded hints with reasons and probabilities). **Optional Gemini tutor** with your own key,
  explicit consent, grounded on the engine's view of the game (never opponents' hidden cards).
- **Accessibility**: large text, high-contrast cards, four-colour deck, reduced motion, simple table mode, screen-reader labels,
  tap-only controls (no drag required).
- **Local profiles & progress**: multiple learners, lesson mastery, practice accuracy, recommendations, backup/restore.

## Build

The easiest path needs **no software on your PC**: push this folder to a GitHub repository and GitHub Actions builds the
signed APK, the web app (published to GitHub Pages) and an iOS compile check. See [`docs/GITHUB_SETUP.md`](docs/GITHUB_SETUP.md).

To build locally on Windows 11, see [`docs/WINDOWS_SETUP.md`](docs/WINDOWS_SETUP.md).

| Doc | Purpose |
|---|---|
| [GITHUB_SETUP.md](docs/GITHUB_SETUP.md) | Free cloud builds, signing secrets, GitHub Pages |
| [WINDOWS_SETUP.md](docs/WINDOWS_SETUP.md) | Local Flutter/Android toolchain on Windows 11 |
| [ANDROID_INSTALL.md](docs/ANDROID_INSTALL.md) | Installing/upgrading the APK from Google Drive |
| [PWA_INSTALL.md](docs/PWA_INSTALL.md) | Adding the web app to an iPhone/iPad Home Screen |
| [IOS_BUILD.md](docs/IOS_BUILD.md) | Native iOS requirements and honest limitations |
| [ARCHITECTURE.md](docs/ARCHITECTURE.md) | Code structure and how to add a game |
| [VERIFICATION_REPORT.md](docs/VERIFICATION_REPORT.md) | What was tested, results, known gaps |

## Dependencies

Flutter SDK (BSD-3), `shared_preferences` (BSD-3, local storage), `http` (BSD-3, optional AI tutor only),
`flutter_lints` (dev). All card art and icons are original vector drawings created for this project.
