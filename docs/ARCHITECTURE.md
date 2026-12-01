# Architecture

```
lib/
  core/            cards.dart (cards, decks, seeded RNG, shuffling), game.dart (GameInfo, Difficulty,
                   TurnBasedEngine interface, Trick, follow-suit helper, CardTracker)
  games/<game>/    *_engine.dart  – pure-Dart rules engine (no Flutter imports)
                   *_ai.dart      – computer opponents + offline coaching text
                   blackjack_strategy.dart – exact EV basic-strategy calculator
                   hand_evaluator.dart     – poker evaluator, Monte Carlo equity, outs
  learning/        lesson_model.dart, lessons_*.dart (content as data), curriculum.dart
  tutor/           ai_tutor.dart – optional online provider (Gemini) behind TutorProvider
  storage/         store.dart – versioned JSON in shared_preferences + migrations
  app/             app_state.dart (profiles, progress, settings, recommendations), catalog.dart
  ui/              cards/ (vector card widgets), tables/ (one per game), screens/, widgets/
test/engine/       dependency-free specs run by tool/run_engine_tests.dart
test/widget_test.dart  Flutter widget smoke tests at several screen sizes
```

## Principles
- **Rules are never in widgets.** Tables call engine methods (`legalFor`, `play`, `act`, `bid`, …) and only render state.
- **Engines are deterministic given a seed** (`GameRng(seed)`), so any game can be replayed in tests.
- **Hidden information is respected.** `describeForPlayer(p)` returns only what player *p* may see; it is the only
  game state ever sent to the online tutor. AIs receive the engine but only read public state plus their own hand
  (advanced AIs sample hidden hands consistent with known voids/passes).
- **House rules are explicit** (`BlackjackRules`, `HeartsRules`, `SpadesRules`, `GinRules`) and shown to the player.

## Adding a game
1. Add `GameInfo` to `app/catalog.dart` with `status: GameStatus.planned`.
2. Create `lib/games/<id>/<id>_engine.dart` using `Deck`, `GameRng`, `Trick` and `followSuitOptions` where they fit
   (do not reuse another game's rules class — e.g. Euchre needs its own bower ranking via `Trick.winner(rankOf:)`).
3. Write specs in `test/engine/` (legal moves, scoring, end conditions, full AI simulations) and register them in
   `tool/run_engine_tests.dart`.
4. Add an AI (`_ai.dart`) with three difficulties and a hint function.
5. Add lessons (beginner/intermediate/advanced) in `lib/learning/`.
6. Add a table widget in `lib/ui/tables/` and register it in `ui/screens/navigation.dart`.
7. Only then switch the catalog status to `GameStatus.playable`.

## Data
`shared_preferences` key `cga.data` holds one JSON document `{schemaVersion, profiles[], active, settings}`.
`LocalStore.migrate` upgrades older documents. Backups use the same JSON without the AI key.
