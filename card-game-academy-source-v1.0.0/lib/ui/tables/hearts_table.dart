import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../core/game.dart';
import '../../games/hearts/hearts_ai.dart';
import '../../games/hearts/hearts_engine.dart';
import '../widgets/common.dart';
import 'trick_layout.dart';

class HeartsTable extends StatefulWidget {
  const HeartsTable({super.key});
  @override
  State<HeartsTable> createState() => _HeartsTableState();
}

class _HeartsTableState extends State<HeartsTable> {
  late HeartsEngine engine;
  late List<HeartsAi?> ais;
  final Set<PlayingCard> selected = {};
  Trick? shownTrick;
  int? shownWinner;
  bool busy = false;
  String message = '';
  bool _init = false;
  bool _recorded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    _newGame();
  }

  void _newGame() {
    final app = AppScope.read(context);
    final opts = (app.settings.gameOptions['hearts'] as Map?)?.cast<String, dynamic>() ?? {};
    engine = HeartsEngine(
      rules: HeartsRules(
        endScore: (opts['endScore'] as num?)?.toInt() ?? 100,
        moon: (opts['moonChoose'] as bool? ?? false) ? MoonScoring.chooseBest : MoonScoring.addToOthers,
        queenBreaksHearts: opts['queenBreaks'] as bool? ?? false,
      ),
    );
    final d = app.settings.difficulty;
    ais = [null, HeartsAi(d), HeartsAi(d), HeartsAi(d)];
    _recorded = false;
    _startHand();
  }

  void _startHand() {
    for (final a in ais) {
      a?.passedTo.clear();
    }
    engine.startHand();
    selected.clear();
    shownTrick = null;
    if (engine.phase == HeartsPhase.passing) {
      message = 'Choose 3 cards to pass ${engine.passDirection.label.toLowerCase()}.';
    } else {
      message = 'No passing this hand.';
      _afterStateChange();
    }
    setState(() {});
  }

  double get cardW => tableCardWidth(context);

  void _tapCard(PlayingCard c) {
    if (busy) return;
    if (engine.phase == HeartsPhase.passing) {
      setState(() {
        if (!selected.remove(c) && selected.length < 3) selected.add(c);
      });
      return;
    }
    if (engine.phase == HeartsPhase.playing && engine.currentPlayer == 0) {
      _play(0, c);
    }
  }

  void _confirmPass() {
    if (selected.length != 3) return;
    final off = engine.passDirection.offset;
    final mine = selected.toList();
    for (var p = 1; p < 4; p++) {
      final cards = ais[p]!.choosePass(engine, p);
      ais[p]!.passedTo[(p + off) % 4] = cards;
      engine.selectPass(p, cards);
    }
    engine.selectPass(0, mine);
    final got = engine.received[0];
    setState(() {
      selected
        ..clear()
        ..addAll(got);
      message = 'You received ${got.map((c) => c.short).join(' ')}. ${engine.currentPlayer == 0 ? 'Lead the 2♣.' : ''}';
    });
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => selected.clear());
    });
    _afterStateChange();
  }

  Future<void> _play(int p, PlayingCard c) async {
    final completed = engine.play(p, c);
    if (completed) {
      setState(() {
        shownTrick = engine.lastTrick;
        shownWinner = engine.lastTrick!.winner();
        final pts = engine.lastTrick!.cards.fold<int>(0, (s, x) => s + heartsPoints(x));
        message = '${engine.names[shownWinner!]} won the trick${pts > 0 ? ' (+$pts point${pts == 1 ? '' : 's'})' : ''}.';
      });
      busy = true;
      await botPause(context, factor: 1.6);
      if (!mounted) return;
      busy = false;
      setState(() {
        shownTrick = null;
        shownWinner = null;
      });
    } else {
      setState(() {});
    }
    _afterStateChange();
  }

  Future<void> _afterStateChange() async {
    if (engine.phase == HeartsPhase.playing && engine.currentPlayer != 0) {
      if (busy) return;
      busy = true;
      await botPause(context);
      if (!mounted) return;
      busy = false;
      final p = engine.currentPlayer;
      final card = ais[p]!.choosePlay(engine, p);
      await _play(p, card);
      return;
    }
    if (engine.phase == HeartsPhase.playing && engine.currentPlayer == 0) {
      setState(
        () => message = engine.trick!.isEmpty
            ? (engine.trickNumber == 0 ? 'Lead the 2♣.' : 'Your lead.')
            : 'Your turn — follow ${engine.trick!.ledSuit!.label.toLowerCase()} if you can.',
      );
    }
    if (engine.phase == HeartsPhase.handOver || engine.phase == HeartsPhase.gameOver) {
      final pts = engine.handPoints;
      setState(() {
        message = engine.moonShooter != null
            ? '${engine.names[engine.moonShooter!]} shot the moon!'
            : 'Hand over: ${[for (var i = 0; i < 4; i++) '${engine.names[i]} +${pts[i]}'].join(', ')}';
      });
      if (engine.phase == HeartsPhase.gameOver && !_recorded) {
        _recorded = true;
        final won = engine.winners.contains(0);
        AppScope.read(context).recordGame(
          'hearts',
          won: won,
          summary: won ? 'Won at Hearts (${engine.scores[0]} pts)' : 'Hearts game (${engine.scores[0]} pts)',
        );
        await showResult(
          context,
          won ? 'You win!' : 'Game over',
          'Final scores (lowest wins):\n${[for (var i = 0; i < 4; i++) '${engine.names[i]}: ${engine.scores[i]}'].join('\n')}',
        );
      }
    }
  }

  void _coach() {
    String hint;
    if (engine.phase == HeartsPhase.passing) {
      final suggestion = HeartsAi.passHeuristic(engine.hands[0]);
      hint =
          'A good pass here: ${suggestion.map((c) => c.short).join(' ')}.\n\n'
          'Pass the Queen of Spades and high spades (A♠ K♠) unless you hold many spades, pass high hearts, '
          'and try to empty a short suit so you can discard later. Keep low spades and the 2♣.';
    } else if (engine.phase == HeartsPhase.playing && engine.currentPlayer == 0) {
      hint = heartsHint(engine, 0);
    } else {
      hint =
          'Avoid taking hearts (1 point each) and the Queen of Spades (13 points). Lowest score wins when someone reaches ${engine.rules.endScore}.';
    }
    showCoach(context, gameName: 'Hearts', offlineHint: hint, stateForAi: () => engine.describeForPlayer(0));
  }

  void _rules() {
    showResult(context, 'Hearts rules', engine.rules.describe().replaceAll(' · ', '\n'));
  }

  @override
  Widget build(BuildContext context) {
    final legal = engine.phase == HeartsPhase.passing
        ? engine.hands[0].toSet()
        : (engine.currentPlayer == 0 && !busy ? engine.legalFor(0).toSet() : <PlayingCard>{});
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hearts'),
        actions: [
          IconButton(tooltip: 'Coach', icon: const Icon(Icons.lightbulb_outline), onPressed: _coach),
          IconButton(tooltip: 'Rules', icon: const Icon(Icons.info_outline), onPressed: _rules),
        ],
      ),
      body: FeltTable(
        child: SafeArea(
          child: TableViewport(
            minHeight: 540,
            child: Column(
              children: [
                TableMessage(message),
                Text(
                  'Hand ${engine.handNumber + 1} · Hearts ${engine.heartsBroken ? 'broken' : 'not broken'} · Game to ${engine.rules.endScore}',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
                Expanded(
                  child: FourSeatTable(
                    names: engine.names,
                    details: [for (var i = 0; i < 4; i++) '${engine.scores[i]} (+${engine.handPoints[i]})'],
                    handCounts: [for (var i = 0; i < 4; i++) i == 0 ? 0 : engine.hands[i].length],
                    current: engine.phase == HeartsPhase.playing ? engine.currentPlayer : -1,
                    trick: shownTrick ?? engine.trick,
                    highlightWinner: shownWinner,
                    myHand: engine.hands[0],
                    legal: legal,
                    selected: selected,
                    onPlay: _tapCard,
                    cardWidth: cardW,
                  ),
                ),
                _controls(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls() {
    Widget child;
    if (engine.phase == HeartsPhase.passing) {
      child = TableButton(
        'Pass ${engine.passDirection.label} (${selected.length}/3)',
        primary: true,
        icon: Icons.swap_horiz,
        onPressed: selected.length == 3 ? _confirmPass : null,
      );
    } else if (engine.phase == HeartsPhase.handOver) {
      child = TableButton('Next hand', primary: true, icon: Icons.skip_next, onPressed: _startHand);
    } else if (engine.phase == HeartsPhase.gameOver) {
      child = TableButton('New game', primary: true, icon: Icons.replay, onPressed: _newGame);
    } else {
      child = Text(
        engine.currentPlayer == 0 ? 'Tap a bright card to play it.' : 'Waiting for ${engine.names[engine.currentPlayer]}…',
        style: const TextStyle(color: Colors.white70),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      color: Colors.black.withValues(alpha: 0.3),
      child: Center(child: child),
    );
  }
}

/// Difficulty label helper used by setup screens.
String difficultyBlurb(Difficulty d) => d.blurb;
