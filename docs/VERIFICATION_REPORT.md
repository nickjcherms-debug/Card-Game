# Feature Verification Report — v1.0.0 (Milestone 1)

Date: 2026-12-01. This report separates what was **actually executed** from what is **prepared but not yet run**.

## Build environment used
The work was done in a Linux cloud workspace whose network allowlist **blocked** the Flutter SDK download
host, pub.dev, Google Maven and the Android SDK. Consequently:

| Item | Status |
|---|---|
| Dart SDK 3.14.2 (conda-forge build) | Installed and used |
| Flutter framework 3.50.1 source (GitHub) | Used for static type-checking of all UI code |
| Flutter engine / `flutter` tool | **Not available** — the app was not run here |
| Android SDK / Gradle / APK build | **Not available** — moved to GitHub Actions (`.github/workflows/build.yml`) |
| macOS / Xcode | Not available — iOS compile check runs on GitHub's macOS runner, unsigned |

## Executed and passing ✅

### Rules-engine tests — `dart run tool/run_engine_tests.dart` → **87 passed, 0 failed**
| Area | Examples of what is checked |
|---|---|
| Blackjack | soft/hard totals, 3:2 & 6:5 payouts, dealer blackjack (only original bet lost), blackjack push, insurance win/loss, pushes, bust before dealer, S17 vs H17, double (one card, bet doubled), double restrictions, split aces one card + 21 ≠ blackjack, re-split aces rule, 4-hand split limit, surrender, no surrender after split, no DAS, Hi-Lo count incl. hole card on reveal |
| Basic strategy | computed chart = published multi-deck charts (12 v 4 S, 11 v A H/D by rule, 16/15 v 10 surrender, A7 v 2 S/Ds, pairs rules, 4,4 DAS-only), dealer bust ≈ 42% vs 6 |
| Blackjack simulation | 10,000 rounds with basic strategy: chip accounting exact every round; long-run result within plausible house-edge range |
| Hearts | 2♣ leads, follow suit enforced, no points on trick 1, hearts not led until broken, pass direction & cycle, moon scoring (+26 others) and optional −26 variant, **100 complete AI games** (26 points per hand, all cards played, game ends ≥100, tie-aware winners), advanced AI legal play, advanced AI takes fewer points than beginners over 40 hands |
| Spades | spades can't be led until broken, only-spades exception, trump wins/breaks spades, contract/bags/set/nil scoring, failed-nil tricks count as bags, 10-bag penalty, **100 complete AI games** (13 tricks per hand, winner determined), advanced AI, bid estimator |
| Poker evaluator | all 9 categories, wheel (A-5) straight, steel wheel, no wrap-around, flush > straight, kickers, two-pair tie-breaks, exact ties, best 5 of 7, AA ≈ 85% equity, 9 flush outs |
| Hold'em betting | blinds & first actor, heads-up button/SB rule, big-blind option, min-raise enforcement, fold → uncontested pot, **short all-in does not reopen raising**, side pots (main pot = 3×100), split pot when board plays, **500 AI hands** with chip conservation |
| Gin Rummy | meld search & deadwood, set-vs-run conflict resolution, ace low only, knock scoring with lay-offs, undercut/lay-off, **200 complete AI games** (52 cards conserved every turn, knock ≤10) |
| Lesson content | unique ids; every playable game has beginner/intermediate/advanced lessons; every demo card parses; every question has a valid answer & explanation; practice links valid |

### Static analysis — `dart analyze` (Flutter 3.50.1 sources + `flutter_lints`)
**0 errors, 0 warnings.** 17 infos, all the same notice: Flutter 3.47+ marks `package:flutter/material.dart` as
deprecated in favour of the new `material_ui` package. It still works in 3.50; migration is planned.
The widget tests (`test/widget_test.dart`) also type-check cleanly.

### AI response time (Dart VM, this machine)
Advanced Hearts 4.5 ms avg / 65 ms max per move; advanced Spades 3 ms / 36 ms; advanced Hold'em (6 players) 18 ms / 55 ms.
Lower-end phones may be several times slower — still well under a second.

## Prepared, runs in GitHub Actions (not yet executed) ⏳
| Check | Where |
|---|---|
| `flutter analyze`, engine tests | `test` job |
| Widget smoke tests: home/library/progress/settings, all 5 tables, lesson flow, all drills at **390×844, 844×390 (landscape), 360×640, 820×1180 (tablet)** — fails on any exception or layout overflow | `test` job |
| Signed release APK + SHA-256 + `apksigner verify` | `android` job |
| Web/PWA build + GitHub Pages deploy | `web`, `deploy-pages` jobs |
| iOS compile (`--no-codesign`) + Xcode project artifact | `ios` job |

## Not done in this milestone ❌
- **No APK, web build or IPA was produced in this session** (toolchain blocked, see above).
- **No interactive testing on real devices or simulators.** The first-time-user checklist (find a game, start a lesson,
  finish a tutorial, play a full game, resume later) is designed into the UI and covered by the widget tests, but has
  not been observed with real users.
- In-progress games are not saved/resumed (chip bankroll and all progress statistics are).
- Native iOS signing/distribution (requires an Apple account).
- Games in the "second" and "advanced" groups (Euchre, Five-Card Draw, Crazy Eights, Go Fish, Baccarat, Solitaire,
  FreeCell, Bridge, Pinochle, Omaha, Seven-Card Stud, …) are listed but **not playable**.

## Safety & privacy checks (by design review)
- No real-money features, purchases, deposits, prizes, ads, analytics or tracking SDKs; chips labelled pretend throughout.
- Network use only for the optional AI tutor, only after explicit consent; sends the engine's player-visible state + question
  (no name, no opponents' hidden cards). API key stays on device and is excluded from backups.
- Computer opponents never read hidden cards (verified by code review; advanced AIs sample hidden hands).
- No signing secrets in the repository (`.gitignore` blocks `*.jks`, `key.properties`).
