import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../core/game.dart';
import '../../games/spades/spades_ai.dart';
import '../../games/spades/spades_engine.dart';
import '../widgets/common.dart';
import 'trick_layout.dart';

class SpadesTable extends StatefulWidget {
  const SpadesTable({super.key});
  @override
  State<SpadesTable> createState() => _SpadesTableState();
}

class _SpadesTableState extends State<SpadesTable> {
  late SpadesEngine engine;
  late List<SpadesAi?> ais;
  Trick? shownTrick;
  int? shownWinner;
  bool busy = false;
  String message = '';
  int myBid = 3;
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
    final opts = (app.settings.gameOptions['spades'] as Map?)?.cast<String, dynamic>() ?? {};
    engine = SpadesEngine(
      rules: SpadesRules(winScore: (opts['winScore'] as num?)?.toInt() ?? 500, allowNil: opts['nil'] as bool? ?? true),
      names: const ['You', 'West', 'Partner', 'East'],
    );
    final d = app.settings.difficulty;
    ais = [null, SpadesAi(d), SpadesAi(d), SpadesAi(d)];
    _recorded = false;
    _startHand();
  }

  void _startHand() {
    engine.startHand();
    myBid = estimateTricks(engine.hands[0]).round().clamp(1, 13);
    message = 'Bidding. ${engine.names[engine.currentPlayer]} bids first.';
    setState(() {});
    _runBots();
  }

  double get cardW => tableCardWidth(context);

  Future<void> _runBots() async {
    while (mounted && engine.currentPlayer != 0 && (engine.phase == SpadesPhase.bidding || engine.phase == SpadesPhase.playing)) {
      if (busy) return;
      busy = true;
      final ctx = context;
      if (!ctx.mounted) return;
      await botPause(ctx);
      if (!mounted) return;
      busy = false;
      final p = engine.currentPlayer;
      if (engine.phase == SpadesPhase.bidding) {
        final b = ais[p]!.chooseBid(engine, p);
        engine.bid(p, b);
        setState(() => message = '${engine.names[p]} bids ${b == 0 ? 'NIL' : b}.');
      } else {
        await _play(p, ais[p]!.choosePlay(engine, p), fromBot: true);
      }
    }
    _onHumanTurnOrEnd();
  }

  Future<void> _play(int p, PlayingCard c, {bool fromBot = false}) async {
    final done = engine.play(p, c);
    if (done) {
      setState(() {
        shownTrick = engine.lastTrick;
        shownWinner = engine.lastTrick!.winner(trump: Suit.spades);
        message = '${engine.names[shownWinner!]} won the trick.';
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
    if (!fromBot) _runBots();
  }

  Future<void> _onHumanTurnOrEnd() async {
    if (!mounted) return;
    if (engine.phase == SpadesPhase.bidding && engine.currentPlayer == 0) {
      setState(() => message = 'Your bid. Partner bid ${engine.bids[2] == null ? '—' : (engine.bids[2] == 0 ? 'NIL' : engine.bids[2])}.');
    } else if (engine.phase == SpadesPhase.playing && engine.currentPlayer == 0) {
      setState(() => message = engine.trick!.isEmpty ? 'Your lead.' : 'Your turn.');
    } else if (engine.phase == SpadesPhase.handOver || engine.phase == SpadesPhase.gameOver) {
      setState(() => message = engine.lastHandScore!.notes.join(' · '));
      if (engine.phase == SpadesPhase.gameOver && !_recorded) {
        _recorded = true;
        final won = engine.winningTeam == 0;
        AppScope.read(
          context,
        ).recordGame('spades', won: won, summary: '${won ? 'Won' : 'Lost'} Spades ${engine.teamScores[0]}–${engine.teamScores[1]}');
        await showResult(
          context,
          won ? 'Your team wins!' : 'Opponents win',
          'Final score: your team ${engine.teamScores[0]}, opponents ${engine.teamScores[1]}.',
        );
      }
    }
  }

  void _submitBid() {
    engine.bid(0, myBid);
    setState(() => message = 'You bid ${myBid == 0 ? 'NIL' : myBid}.');
    _runBots();
  }

  void _tap(PlayingCard c) {
    if (busy || engine.phase != SpadesPhase.playing || engine.currentPlayer != 0) return;
    _play(0, c);
  }

  void _coach() {
    final hint = engine.phase == SpadesPhase.bidding
        ? spadesBidHint(engine.hands[0])
        : (engine.phase == SpadesPhase.playing && engine.currentPlayer == 0
              ? spadesPlayHint(engine, 0)
              : 'Your team needs to win at least the number of tricks you and your partner bid. Spades are always trump.');
    showCoach(context, gameName: 'Spades', offlineHint: hint, stateForAi: () => engine.describeForPlayer(0));
  }

  String _bidLabel(int p) {
    final b = engine.bids[p];
    final bid = b == null ? '–' : (b == 0 ? 'Nil' : '$b');
    return 'bid $bid · won ${engine.tricksWon[p]}';
  }

  @override
  Widget build(BuildContext context) {
    final legal = engine.phase == SpadesPhase.playing && engine.currentPlayer == 0 && !busy ? engine.legalFor(0).toSet() : <PlayingCard>{};
    return Scaffold(
      appBar: AppBar(
        title: const Text('Spades'),
        actions: [
          IconButton(tooltip: 'Coach', icon: const Icon(Icons.lightbulb_outline), onPressed: _coach),
          IconButton(
            tooltip: 'Rules',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showResult(context, 'Spades rules', engine.rules.describe().replaceAll(' · ', '\n')),
          ),
        ],
      ),
      body: FeltTable(
        child: SafeArea(
          child: TableViewport(
            minHeight: 560,
            child: Column(
              children: [
                TableMessage(message),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      Text(
                        'Your team: ${engine.teamScores[0]} (bags ${engine.teamBags[0]})',
                        style: const TextStyle(color: tableGold, fontWeight: FontWeight.w700),
                      ),
                      Text(
                        'Opponents: ${engine.teamScores[1]} (bags ${engine.teamBags[1]})',
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: FourSeatTable(
                    names: engine.names,
                    details: [for (var i = 0; i < 4; i++) _bidLabel(i)],
                    handCounts: [for (var i = 0; i < 4; i++) i == 0 ? 0 : engine.hands[i].length],
                    current: (engine.phase == SpadesPhase.playing || engine.phase == SpadesPhase.bidding) ? engine.currentPlayer : -1,
                    trick: shownTrick ?? engine.trick,
                    highlightWinner: shownWinner,
                    myHand: engine.hands[0],
                    legal: legal,
                    onPlay: _tap,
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
    if (engine.phase == SpadesPhase.bidding && engine.currentPlayer == 0) {
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton.filledTonal(
                tooltip: 'Lower bid',
                onPressed: myBid > (engine.rules.allowNil ? 0 : 1) ? () => setState(() => myBid--) : null,
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 90,
                child: Text(
                  myBid == 0 ? 'NIL' : '$myBid',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.w800),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Raise bid',
                onPressed: myBid < 13 ? () => setState(() => myBid++) : null,
                icon: const Icon(Icons.add),
              ),
              const SizedBox(width: 12),
              TableButton('Bid', primary: true, onPressed: _submitBid),
            ],
          ),
          Text(
            'Suggested: about ${estimateTricks(engine.hands[0]).toStringAsFixed(1)} tricks',
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      );
    } else if (engine.phase == SpadesPhase.handOver) {
      child = TableButton('Next hand', primary: true, icon: Icons.skip_next, onPressed: _startHand);
    } else if (engine.phase == SpadesPhase.gameOver) {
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

String difficultyName(Difficulty d) => d.label;
