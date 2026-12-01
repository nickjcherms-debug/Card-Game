import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../games/gin_rummy/gin_ai.dart';
import '../../games/gin_rummy/gin_engine.dart';
import '../cards/card_widget.dart';
import '../widgets/common.dart';

class GinTable extends StatefulWidget {
  const GinTable({super.key});
  @override
  State<GinTable> createState() => _GinTableState();
}

class _GinTableState extends State<GinTable> {
  late GinEngine engine;
  late GinAi ai;
  PlayingCard? selected;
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
    final opts = (app.settings.gameOptions['gin'] as Map?)?.cast<String, dynamic>() ?? {};
    engine = GinEngine(rules: GinRules(targetScore: (opts['target'] as num?)?.toInt() ?? 100));
    ai = GinAi(app.settings.difficulty);
    _recorded = false;
    _startHand();
  }

  void _startHand() {
    engine.startHand();
    selected = null;
    message = engine.current == 0
        ? 'You may take the upcard (${engine.topDiscard!.short}) or pass.'
        : 'Computer is deciding on the upcard…';
    setState(() {});
    _runBot();
  }

  double get cardW => tableCardWidth(context);

  Future<void> _runBot() async {
    while (mounted && engine.current == 1 && _inPlay) {
      if (busy) return;
      busy = true;
      await botPause(context, factor: 1.2);
      if (!mounted) return;
      busy = false;
      final m = ai.playTurn(engine);
      setState(() => message = m);
    }
    _afterChange();
  }

  bool get _inPlay => engine.phase == GinPhase.upcardOffer || engine.phase == GinPhase.draw || engine.phase == GinPhase.discard;

  Future<void> _afterChange() async {
    if (!mounted) return;
    if (engine.phase == GinPhase.handOver || engine.phase == GinPhase.gameOver) {
      final r = engine.lastResult!;
      setState(() => message = r.summary(engine.names));
      await _showHandResult(r);
      if (engine.phase == GinPhase.gameOver && !_recorded && mounted) {
        _recorded = true;
        final totals = engine.finalTotals();
        final won = engine.gameWinner == 0;
        AppScope.read(context).recordGame('gin', won: won, summary: '${won ? 'Won' : 'Lost'} Gin Rummy ${totals[0]}–${totals[1]}');
        await showResult(
          context,
          won ? 'You win the game!' : 'Computer wins the game',
          'Points: You ${engine.scores[0]}, Computer ${engine.scores[1]}\n'
          'With bonuses (game +${engine.rules.gameBonus}, +${engine.rules.boxBonus} per hand won): You ${totals[0]}, Computer ${totals[1]}',
        );
      }
      return;
    }
    if (engine.current == 0) {
      setState(() {
        message = switch (engine.phase) {
          GinPhase.upcardOffer => 'Take the upcard (${engine.topDiscard!.short}) or pass?',
          GinPhase.draw => 'Draw from the stock or take the ${engine.topDiscard?.short ?? ''} from the discard pile.',
          GinPhase.discard => 'Select a card to discard${_canKnockAny ? ' — or knock!' : '.'}',
          _ => message,
        };
      });
    }
  }

  bool get _canKnockAny => engine.phase == GinPhase.discard && engine.hands[0].any(engine.canKnockWith);

  Future<void> _showHandResult(GinHandResult r) {
    final theme = Theme.of(context);
    Widget meldRow(String title, List<Meld> melds, List<PlayingCard> dead) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final m in melds)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final c in m.cards)
                    Padding(
                      padding: const EdgeInsets.all(1),
                      child: PlayingCardView(card: c, width: 30),
                    ),
                ],
              ),
          ],
        ),
        if (dead.isNotEmpty) Text('Deadwood: ${dead.map((c) => c.short).join(' ')} = ${dead.fold<int>(0, (s, c) => s + ginValue(c))}'),
      ],
    );
    return showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(r.voided ? 'Hand is a draw' : (r.gin ? 'GIN!' : (r.undercut ? 'Undercut!' : 'Knock'))),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(r.summary(engine.names)),
              if (!r.voided) ...[
                const SizedBox(height: 12),
                meldRow('${engine.names[r.knocker]} (knocker)', r.knockerArrangement.melds, r.knockerArrangement.deadwood),
                const SizedBox(height: 12),
                meldRow(engine.names[1 - r.knocker], r.defenderLayoff!.ownMelds, r.defenderLayoff!.deadwood),
                if (r.defenderLayoff!.laidOff.isNotEmpty) Text('Laid off: ${r.defenderLayoff!.laidOff.map((c) => c.short).join(' ')}'),
              ],
              const SizedBox(height: 12),
              Text('Score: You ${engine.scores[0]} · Computer ${engine.scores[1]}'),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
  }

  void _human(void Function() f) {
    if (busy || engine.current != 0) return;
    setState(f);
    _runBot();
  }

  void _coach() {
    showCoach(context, gameName: 'Gin Rummy', offlineHint: ginHint(engine, 0), stateForAi: () => engine.describeForPlayer(0));
  }

  @override
  Widget build(BuildContext context) {
    final hand = engine.hands[0];
    final arr = bestArrangement(hand);
    final melded = {for (final m in arr.melds) ...m.cards};
    // Show melds first (grouped), then deadwood sorted.
    final ordered = <PlayingCard>[for (final m in arr.melds) ...m.cards, ...sortForDisplay(arr.deadwood, aceLow: true).reversed];
    final myTurn = engine.current == 0 && !busy;
    final reveal = engine.phase == GinPhase.handOver || engine.phase == GinPhase.gameOver;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gin Rummy'),
        actions: [
          IconButton(tooltip: 'Coach', icon: const Icon(Icons.lightbulb_outline), onPressed: _coach),
          IconButton(
            tooltip: 'Rules',
            icon: const Icon(Icons.info_outline),
            onPressed: () => showResult(context, 'Gin Rummy rules', engine.rules.describe().replaceAll(' · ', '\n')),
          ),
        ],
      ),
      body: FeltTable(
        child: SafeArea(
          child: TableViewport(
            minHeight: 540,
            child: Column(
              children: [
                TableMessage(message),
                SeatTag(name: 'Computer', detail: '${engine.scores[1]} pts', active: engine.current == 1 && _inPlay),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: CardRow(
                    cards: reveal ? sortForDisplay(engine.hands[1], aceLow: true) : List.filled(engine.hands[1].length, null),
                    cardWidth: cardW * 0.8,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PlayingCardView(
                                faceUp: false,
                                width: cardW,
                                onTap: myTurn && engine.phase == GinPhase.draw ? () => _human(engine.drawFromStock) : null,
                              ),
                              const SizedBox(height: 4),
                              Text('Stock ${engine.stock.length}', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                          const SizedBox(width: 24),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (engine.topDiscard != null)
                                PlayingCardView(
                                  card: engine.topDiscard,
                                  width: cardW,
                                  highlight: myTurn && (engine.phase == GinPhase.draw || engine.phase == GinPhase.upcardOffer)
                                      ? tableGold
                                      : null,
                                  onTap: myTurn && engine.phase == GinPhase.draw ? () => _human(engine.drawFromDiscard) : null,
                                )
                              else
                                SizedBox(width: cardW, height: cardW * 1.4),
                              const SizedBox(height: 4),
                              const Text('Discard', style: TextStyle(color: Colors.white70, fontSize: 12)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                SeatTag(
                  name: 'You',
                  detail:
                      '${engine.scores[0]} pts · deadwood ${arr.deadwoodValue}${arr.melds.isNotEmpty ? ' · ${arr.melds.length} meld${arr.melds.length == 1 ? '' : 's'}' : ''}',
                  active: engine.current == 0 && _inPlay,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: _HandWithMelds(
                    cards: ordered,
                    melded: melded,
                    selected: selected,
                    cardWidth: cardW,
                    onTap: myTurn && engine.phase == GinPhase.discard
                        ? (c) => setState(() => selected = engine.canDiscard(c) ? (selected == c ? null : c) : selected)
                        : null,
                  ),
                ),
                _controls(myTurn),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _controls(bool myTurn) {
    Widget child;
    if (engine.phase == GinPhase.handOver) {
      child = TableButton('Next hand', primary: true, icon: Icons.skip_next, onPressed: _startHand);
    } else if (engine.phase == GinPhase.gameOver) {
      child = TableButton('New game', primary: true, icon: Icons.replay, onPressed: _newGame);
    } else if (myTurn && engine.phase == GinPhase.upcardOffer) {
      child = Wrap(
        spacing: 10,
        children: [
          TableButton('Take ${engine.topDiscard!.short}', primary: true, onPressed: () => _human(engine.takeUpcard)),
          TableButton('Pass', onPressed: () => _human(engine.passUpcard)),
        ],
      );
    } else if (myTurn && engine.phase == GinPhase.draw) {
      child = Wrap(
        spacing: 10,
        children: [
          TableButton('Draw from stock', primary: true, onPressed: () => _human(engine.drawFromStock)),
          TableButton(
            'Take ${engine.topDiscard?.short ?? ''}',
            onPressed: engine.topDiscard == null ? null : () => _human(engine.drawFromDiscard),
          ),
        ],
      );
    } else if (myTurn && engine.phase == GinPhase.discard) {
      final s = selected;
      final knockOk = s != null && engine.canKnockWith(s);
      final dw = s != null ? engine.deadwoodAfterDiscard(s) : null;
      child = Wrap(
        spacing: 10,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: [
          TableButton(
            s == null ? 'Select a card' : 'Discard ${s.short}',
            primary: true,
            onPressed: s == null
                ? null
                : () {
                    _human(() {
                      engine.discard(s);
                      selected = null;
                    });
                  },
          ),
          TableButton(
            dw == 0 ? 'GIN!' : 'Knock${dw != null ? ' ($dw)' : ''}',
            onPressed: knockOk
                ? () {
                    _human(() {
                      engine.knock(s);
                      selected = null;
                    });
                  }
                : null,
          ),
        ],
      );
    } else {
      child = const Text('Computer is playing…', style: TextStyle(color: Colors.white70));
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      color: Colors.black.withValues(alpha: 0.3),
      child: Center(child: child),
    );
  }
}

class _HandWithMelds extends StatelessWidget {
  const _HandWithMelds({required this.cards, required this.melded, required this.selected, required this.cardWidth, this.onTap});
  final List<PlayingCard> cards;
  final Set<PlayingCard> melded;
  final PlayingCard? selected;
  final double cardWidth;
  final void Function(PlayingCard)? onTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final n = cards.length;
        var w = cardWidth;
        var step = n <= 1 ? 0.0 : (box.maxWidth - w) / (n - 1);
        if (step > w + 2) step = w + 2;
        if (step < w * 0.3) {
          w = (box.maxWidth / (1 + (n - 1) * 0.35)).clamp(30, cardWidth);
          step = (box.maxWidth - w) / (n - 1);
        }
        final total = w + step * (n - 1);
        return SizedBox(
          height: w * 1.4 + w * 0.3 + 6,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < n; i++)
                Positioned(
                  left: (box.maxWidth - total) / 2 + i * step,
                  top: w * 0.3,
                  child: Column(
                    children: [
                      PlayingCardView(
                        card: cards[i],
                        width: w,
                        selected: selected == cards[i],
                        onTap: onTap == null ? null : () => onTap!(cards[i]),
                      ),
                      Container(
                        width: w * 0.6,
                        height: 4,
                        margin: const EdgeInsets.only(top: 2),
                        color: melded.contains(cards[i]) ? Colors.lightGreenAccent : Colors.transparent,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
