import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../games/holdem/hand_evaluator.dart';
import '../../games/holdem/holdem_ai.dart';
import '../../games/holdem/holdem_engine.dart';
import '../cards/card_widget.dart';
import '../widgets/common.dart';

class HoldemTable extends StatefulWidget {
  const HoldemTable({super.key});
  @override
  State<HoldemTable> createState() => _HoldemTableState();
}

const _botNames = ['Ava', 'Ben', 'Cleo', 'Dev', 'Eli'];

class _HoldemTableState extends State<HoldemTable> {
  late HoldemEngine engine;
  late List<HoldemAi?> ais;
  final rng = GameRng();
  bool busy = false;
  String message = '';
  double raiseTo = 0;
  bool _init = false;
  bool _recorded = false;
  int opponents = 3;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final opts = (AppScope.read(context).settings.gameOptions['holdem'] as Map?)?.cast<String, dynamic>() ?? {};
    opponents = ((opts['opponents'] as num?)?.toInt() ?? 3).clamp(1, 5);
    _newGame();
  }

  void _newGame() {
    final d = AppScope.read(context).settings.difficulty;
    final players = [
      PokerPlayer('You', 1000, isHuman: true),
      for (var i = 0; i < opponents; i++) PokerPlayer(_botNames[i], 1000, style: [-0.6, 0.5, 0.0, 0.8, -0.3][i]),
    ];
    engine = HoldemEngine(players: players, smallBlind: 5, bigBlind: 10);
    ais = [null, for (var i = 0; i < opponents; i++) HoldemAi(d)];
    _recorded = false;
    _nextHand();
  }

  void _nextHand() {
    if (engine.gameOver) return;
    engine.startHand();
    message = 'New hand. Blinds 5/10.';
    setState(() {});
    _runBots();
  }

  Future<void> _runBots() async {
    while (mounted && !engine.handOver && engine.current != 0) {
      if (busy) return;
      busy = true;
      await botPause(context);
      if (!mounted) return;
      busy = false;
      final seat = engine.current;
      final d = ais[seat]!.decide(engine);
      final p = engine.players[seat];
      final toCall = engine.toCallFor(seat);
      engine.act(d.action);
      setState(() => message = '${p.name}: ${d.action.label(toCall: toCall)}');
    }
    _afterAction();
  }

  void _afterAction() {
    if (!mounted) return;
    if (engine.handOver) {
      final res = engine.results
          .map((r) {
            final names = r.winners.map((w) => engine.players[w].name).join(' & ');
            return '$names win${r.winners.length == 1 ? 's' : ''} ${r.amount}${r.hand != null ? ' with ${r.hand!.description}' : ''}';
          })
          .join('. ');
      setState(() => message = res);
      if (engine.gameOver && !_recorded) {
        _recorded = true;
        final won = engine.players[0].stack > 0;
        AppScope.read(context).recordGame('holdem', won: won, summary: won ? 'Won the Hold\'em table' : 'Busted at Hold\'em');
        showResult(
          context,
          won ? 'You won every chip!' : 'Out of chips',
          won ? 'You eliminated all computer players.' : 'Your pretend chips ran out. Start a new game to try again.',
        );
      }
    } else if (engine.current == 0) {
      final toCall = engine.toCallFor(0);
      raiseTo = engine.minRaiseTo(0).clamp(0, engine.maxRaiseTo(0)).toDouble();
      setState(() => message = toCall > 0 ? 'Your turn: $toCall to call. Pot ${engine.pot}.' : 'Your turn. Pot ${engine.pot}.');
    }
  }

  void _humanAct(PokerAction a) {
    if (engine.current != 0 || busy) return;
    engine.act(a);
    setState(() {});
    _runBots();
  }

  double get cardW => tableCardWidth(context);

  void _coach() {
    final hint = engine.current == 0 && !engine.handOver
        ? holdemHint(engine, 0, rng)
        : 'Make the best five-card hand from your two cards and the five shared cards. Use pot odds: '
              'call when your chance to win is greater than (amount to call) ÷ (pot + amount to call).';
    showCoach(context, gameName: 'Texas Hold\'em', offlineHint: hint, stateForAi: () => engine.describeForPlayer(0));
  }

  void _history() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (_) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Hand ${engine.handNumber} history', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          for (final l in engine.log)
            ListTile(
              dense: true,
              leading: Text(l.street.name, style: const TextStyle(fontSize: 11)),
              title: Text(l.text),
            ),
          if (engine.handOver)
            for (var i = 1; i < engine.players.length; i++)
              if (engine.players[i].hole.isNotEmpty && !engine.players[i].folded)
                ListTile(
                  dense: true,
                  title: Text('${engine.players[i].name} showed ${engine.players[i].hole.map((c) => c.short).join(' ')}'),
                ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final me = engine.players[0];
    final myHand = engine.currentHand(0);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Texas Hold\'em'),
        actions: [
          IconButton(tooltip: 'Coach', icon: const Icon(Icons.lightbulb_outline), onPressed: _coach),
          IconButton(tooltip: 'Hand history', icon: const Icon(Icons.history), onPressed: _history),
        ],
      ),
      body: FeltTable(
        child: SafeArea(
          child: TableViewport(
            minHeight: 600,
            child: Column(
              children: [
                TableMessage(message),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    alignment: WrapAlignment.center,
                    children: [for (var i = 1; i < engine.players.length; i++) _botSeat(i)],
                  ),
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Pot ', style: TextStyle(color: Colors.white70)),
                              ChipBadge(engine.pot + (engine.handOver ? 0 : 0), size: 20, color: const Color(0xFF6A1B9A)),
                            ],
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            width: cardW * 0.9 * 5 + 24,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                for (var i = 0; i < 5; i++)
                                  Padding(
                                    padding: const EdgeInsets.all(2),
                                    child: i < engine.board.length
                                        ? PlayingCardView(card: engine.board[i], width: cardW * 0.9)
                                        : Container(
                                            width: cardW * 0.9,
                                            height: cardW * 0.9 * 1.4,
                                            decoration: BoxDecoration(
                                              border: Border.all(color: Colors.white24),
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                          ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            engine.street == Street.showdown ? 'Showdown' : engine.street.name.toUpperCase(),
                            style: const TextStyle(color: Colors.white54, letterSpacing: 2, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SeatTag(
                  name: 'You${engine.button == 0 ? ' (D)' : ''}',
                  detail: '${me.stack} chips${myHand != null ? ' · ${myHand.description}' : ''}',
                  active: engine.current == 0,
                ),
                CardRow(cards: me.hole, cardWidth: cardW * 1.1),
                _controls(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _botSeat(int i) {
    final p = engine.players[i];
    final showCards = engine.handOver && engine.street == Street.showdown && !p.folded && p.hole.isNotEmpty;
    HandValue? hv;
    if (showCards && engine.board.length == 5) hv = evaluateBest([...p.hole, ...engine.board]);
    final out = p.stack <= 0 && p.hole.isEmpty;
    return Opacity(
      opacity: p.folded || out ? 0.5 : 1,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: engine.current == i ? tableGold.withValues(alpha: 0.3) : Colors.black26,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: engine.current == i ? tableGold : Colors.white24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${p.name}${engine.button == i ? ' (D)' : ''}', style: const TextStyle(fontWeight: FontWeight.w700)),
            Text(out ? 'Out' : '${p.stack}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
            const SizedBox(height: 2),
            if (p.hole.isNotEmpty)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final c in p.hole)
                    Padding(
                      padding: const EdgeInsets.all(1),
                      child: PlayingCardView(card: c, faceUp: showCards, width: cardW * 0.5),
                    ),
                ],
              ),
            Text(hv?.description ?? (p.lastAction ?? ''), style: const TextStyle(fontSize: 11, color: tableGold)),
          ],
        ),
      ),
    );
  }

  Widget _controls() {
    Widget child;
    if (engine.handOver) {
      child = engine.gameOver
          ? TableButton('New game', primary: true, icon: Icons.replay, onPressed: _newGame)
          : TableButton('Next hand', primary: true, icon: Icons.skip_next, onPressed: _nextHand);
    } else if (engine.current == 0 && !busy) {
      final types = engine.legalTypes();
      final toCall = engine.toCallFor(0);
      final canSize = types.contains(PokerActionType.raise) || types.contains(PokerActionType.bet);
      final minR = engine.minRaiseTo(0).toDouble();
      final maxR = engine.maxRaiseTo(0).toDouble();
      child = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (canSize && maxR > minR)
            Row(
              children: [
                Text(
                  '${raiseTo.round()}',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
                ),
                Expanded(
                  child: Slider(
                    value: raiseTo.clamp(minR, maxR),
                    min: minR,
                    max: maxR,
                    divisions: ((maxR - minR) / engine.bigBlind).round().clamp(1, 500),
                    label: '${raiseTo.round()}',
                    onChanged: (v) => setState(() => raiseTo = v),
                  ),
                ),
              ],
            ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              if (types.contains(PokerActionType.fold))
                TableButton('Fold', onPressed: () => _humanAct(const PokerAction(PokerActionType.fold))),
              if (types.contains(PokerActionType.check))
                TableButton('Check', primary: true, onPressed: () => _humanAct(const PokerAction(PokerActionType.check))),
              if (types.contains(PokerActionType.call))
                TableButton('Call $toCall', primary: true, onPressed: () => _humanAct(const PokerAction(PokerActionType.call))),
              if (canSize)
                TableButton(
                  types.contains(PokerActionType.bet) ? 'Bet ${raiseTo.round()}' : 'Raise to ${raiseTo.round()}',
                  onPressed: () => _humanAct(
                    PokerAction(
                      types.contains(PokerActionType.bet) ? PokerActionType.bet : PokerActionType.raise,
                      raiseTo.round().clamp(minR.round(), maxR.round()),
                    ),
                  ),
                ),
              if (types.contains(PokerActionType.allIn))
                TableButton('All-in', onPressed: () => _humanAct(const PokerAction(PokerActionType.allIn))),
            ],
          ),
        ],
      );
    } else {
      child = const SizedBox(
        height: 48,
        child: Center(
          child: Text('Waiting for other players…', style: TextStyle(color: Colors.white70)),
        ),
      );
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      color: Colors.black.withValues(alpha: 0.3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          child,
          const Text('Pretend chips only — no real money', style: TextStyle(color: Colors.white38, fontSize: 10)),
        ],
      ),
    );
  }
}

/// Convenience for other screens.
List<PlayingCard> holeOf(HoldemEngine e, int seat) => e.players[seat].hole;
