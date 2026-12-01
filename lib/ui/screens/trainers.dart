import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../games/blackjack/blackjack_engine.dart';
import '../../games/blackjack/blackjack_strategy.dart';
import '../../games/holdem/hand_evaluator.dart';
import '../cards/card_widget.dart';
import '../widgets/common.dart';

// ============================================================
// Blackjack basic-strategy trainer + rule-matched chart
// ============================================================

enum _Focus { all, hard, soft, pairs }

class BlackjackStrategyTrainer extends StatefulWidget {
  const BlackjackStrategyTrainer({super.key});
  @override
  State<BlackjackStrategyTrainer> createState() => _BlackjackStrategyTrainerState();
}

class _BlackjackStrategyTrainerState extends State<BlackjackStrategyTrainer> {
  final rng = GameRng();
  late BlackjackRules rules;
  late BasicStrategy strategy;
  _Focus focus = _Focus.all;
  late List<PlayingCard> hand;
  late PlayingCard up;
  StrategyAdvice? advice;
  BjAction? picked;
  int streak = 0, right = 0, total = 0;
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    rules = BlackjackRules.fromJson((AppScope.read(context).settings.gameOptions['blackjack'] as Map?)?.cast<String, dynamic>());
    strategy = BasicStrategy(rules);
    _deal();
  }

  PlayingCard _rand({Rank? rank}) => PlayingCard(rank ?? Rank.values[rng.nextInt(13)], Suit.values[rng.nextInt(4)]);

  void _deal() {
    var f = focus;
    if (f == _Focus.all) f = [_Focus.hard, _Focus.hard, _Focus.soft, _Focus.pairs][rng.nextInt(4)];
    switch (f) {
      case _Focus.pairs:
        final r = Rank.values[rng.nextInt(13)];
        hand = [_rand(rank: r), _rand(rank: r)];
      case _Focus.soft:
        hand = [_rand(rank: Rank.ace), _rand(rank: Rank.values[rng.nextInt(8)])]; // A,2 .. A,9
      default:
        do {
          hand = [_rand(), _rand()];
        } while (hand.any((c) => c.rank == Rank.ace) || bjValue(hand[0]) == bjValue(hand[1]) || bjTotal(hand).total >= 20);
    }
    up = _rand();
    advice = strategy.advise(
      cards: hand,
      dealerUp: up,
      canDouble:
          rules.doubleRule == DoubleRule.any ||
          (!bjTotal(hand).soft &&
              bjTotal(hand).total >= (rules.doubleRule == DoubleRule.nineToEleven ? 9 : 10) &&
              bjTotal(hand).total <= 11),
      canSplit: bjValue(hand[0]) == bjValue(hand[1]),
      canSurrender: rules.lateSurrender,
    );
    picked = null;
    setState(() {});
  }

  String get _skill {
    if (bjValue(hand[0]) == bjValue(hand[1])) return 'bj.pairs';
    return bjTotal(hand).soft ? 'bj.soft' : 'bj.hard';
  }

  void _pick(BjAction a) {
    if (picked != null) return;
    final ok = a == advice!.best || (advice!.evOf(a) - advice!.options.first.ev).abs() < 1e-9;
    setState(() {
      picked = a;
      total++;
      if (ok) {
        right++;
        streak++;
      } else {
        streak = 0;
      }
    });
    AppScope.read(context).recordSkill(_skill, ok);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Blackjack Strategy'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Drill'),
              Tab(text: 'Chart'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _drill(context),
            StrategyChartView(strategy: strategy),
          ],
        ),
      ),
    );
  }

  Widget _drill(BuildContext context) {
    final theme = Theme.of(context);
    final t = bjTotal(hand);
    final a = advice!;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SegmentedButton<_Focus>(
          segments: const [
            ButtonSegment(value: _Focus.all, label: Text('Mixed')),
            ButtonSegment(value: _Focus.hard, label: Text('Hard')),
            ButtonSegment(value: _Focus.soft, label: Text('Soft')),
            ButtonSegment(value: _Focus.pairs, label: Text('Pairs')),
          ],
          selected: {focus},
          showSelectedIcon: false,
          onSelectionChanged: (v) {
            focus = v.first;
            _deal();
          },
        ),
        const SizedBox(height: 12),
        Text('Score $right / $total · streak $streak', textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: feltGreen, borderRadius: BorderRadius.circular(16)),
          child: Column(
            children: [
              const Text('Dealer shows', style: TextStyle(color: Colors.white70)),
              PlayingCardView(card: up, width: 70),
              const SizedBox(height: 14),
              CardRow(cards: hand, cardWidth: 70, maxOverlap: 0.3),
              Text(
                'You: ${t.soft ? 'soft ' : ''}${t.total}',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text('What is the best play?', style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final o in [BjAction.hit, BjAction.stand, BjAction.double, BjAction.split, BjAction.surrender])
              if (a.options.any((x) => x.action == o))
                FilledButton.tonal(
                  onPressed: picked == null ? () => _pick(o) : null,
                  style: FilledButton.styleFrom(minimumSize: const Size(90, 48)),
                  child: Text(o.label),
                ),
          ],
        ),
        if (picked != null) ...[
          const SizedBox(height: 12),
          Card(
            color: picked == a.best ? Colors.green.withValues(alpha: 0.15) : Colors.orange.withValues(alpha: 0.15),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(picked == a.best ? 'Correct — ${a.best.label}!' : 'Best play: ${a.best.label}', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(explainAdvice(a, cards: hand, dealerUp: up, s: strategy)),
                  const SizedBox(height: 8),
                  Text('Expected value per 1 chip bet:', style: theme.textTheme.labelLarge),
                  for (final o in a.options)
                    Text(
                      '  ${o.action.label}: ${o.ev >= 0 ? '+' : ''}${(o.ev * 100).toStringAsFixed(1)}%${o.action == picked ? '  ← your choice' : ''}',
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(onPressed: _deal, icon: const Icon(Icons.navigate_next), label: const Text('Next hand')),
        ],
        const SizedBox(height: 12),
        Text('Rules: ${rules.describe()}', style: theme.textTheme.bodySmall),
      ],
    );
  }
}

/// Colour-coded basic strategy chart calculated for the selected rules.
class StrategyChartView extends StatelessWidget {
  const StrategyChartView({super.key, required this.strategy});
  final BasicStrategy strategy;

  static Color colorFor(String code) => switch (code) {
    'H' => const Color(0xFFE0E0E0),
    'S' => const Color(0xFFFFE082),
    'D' || 'Ds' => const Color(0xFF81C784),
    'P' => const Color(0xFF64B5F6),
    _ => const Color(0xFFEF9A9A),
  };

  Widget _table(BuildContext context, String title, List<ChartRow> rows) {
    final ups = BasicStrategy.upcards.map((u) => u == 1 ? 'A' : '$u').toList();
    TableRow header() => TableRow(
      children: [
        const SizedBox(),
        for (final u in ups)
          Padding(
            padding: const EdgeInsets.all(3),
            child: Text(
              u,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Table(
          border: TableBorder.all(color: Colors.black12),
          columnWidths: const {0: FixedColumnWidth(52)},
          children: [
            header(),
            for (final r in rows)
              TableRow(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(3),
                    child: Text(r.label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                  for (final c in r.codes)
                    Semantics(
                      label: chartCodeMeaning(c),
                      child: Container(
                        color: colorFor(c),
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        child: Text(
                          c,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.black, fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                ],
              ),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        Text('Columns: dealer upcard. Calculated for: ${strategy.rules.describe()}', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 8),
        _table(context, 'Hard totals', strategy.hardChart()),
        _table(context, 'Soft totals', strategy.softChart()),
        _table(context, 'Pairs', strategy.pairChart()),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            for (final c in ['H', 'S', 'D', 'Ds', 'P', 'Rh', 'Rs', 'Rp'])
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 22,
                    height: 16,
                    color: colorFor(c),
                    alignment: Alignment.center,
                    child: Text(c, style: const TextStyle(fontSize: 10, color: Colors.black)),
                  ),
                  const SizedBox(width: 4),
                  Text(chartCodeMeaning(c), style: const TextStyle(fontSize: 12)),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

// ============================================================
// Hi-Lo counting drill
// ============================================================

class CountingTrainer extends StatefulWidget {
  const CountingTrainer({super.key});
  @override
  State<CountingTrainer> createState() => _CountingTrainerState();
}

class _CountingTrainerState extends State<CountingTrainer> {
  final rng = GameRng();
  List<PlayingCard> seq = [];
  int shown = -1;
  int length = 10;
  int speedMs = 1200;
  Timer? timer;
  final answer = TextEditingController();
  String? feedback;

  int get trueRunning => seq.fold(0, (s, c) => s + hiLoTag(c));

  void _start() {
    timer?.cancel();
    final deck = Deck.standard(rng: rng);
    seq = deck.drawMany(length);
    shown = 0;
    feedback = null;
    answer.clear();
    setState(() {});
    timer = Timer.periodic(Duration(milliseconds: speedMs), (t) {
      if (!mounted) return t.cancel();
      setState(() => shown++);
      if (shown >= seq.length) t.cancel();
    });
  }

  void _check() {
    final v = int.tryParse(answer.text.trim().replaceAll('+', '').replaceAll('−', '-'));
    if (v == null) return;
    final ok = v == trueRunning;
    AppScope.read(context).recordSkill('bj.count', ok);
    setState(
      () => feedback = ok
          ? 'Correct! The running count is ${_fmt(trueRunning)}.'
          : 'The running count is ${_fmt(trueRunning)}. Cards: ${seq.map((c) => '${c.short}(${_fmt(hiLoTag(c))})').join(' ')}',
    );
  }

  String _fmt(int v) => v > 0 ? '+$v' : '$v';

  @override
  void dispose() {
    timer?.cancel();
    answer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = shown >= seq.length && seq.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Counting Drill')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Hi-Lo: 2–6 = +1 · 7–9 = 0 · 10–A = −1. Keep a running total as the cards appear.'),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('Cards: '),
              DropdownButton<int>(
                value: length,
                items: [
                  for (final n in [6, 10, 15, 20]) DropdownMenuItem(value: n, child: Text('$n')),
                ],
                onChanged: (v) => setState(() => length = v!),
              ),
              const SizedBox(width: 16),
              const Text('Speed: '),
              DropdownButton<int>(
                value: speedMs,
                items: const [
                  DropdownMenuItem(value: 1800, child: Text('Slow')),
                  DropdownMenuItem(value: 1200, child: Text('Medium')),
                  DropdownMenuItem(value: 700, child: Text('Fast')),
                ],
                onChanged: (v) => setState(() => speedMs = v!),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 180,
            decoration: BoxDecoration(color: feltGreen, borderRadius: BorderRadius.circular(16)),
            alignment: Alignment.center,
            child: seq.isEmpty
                ? const Text('Tap Start', style: TextStyle(color: Colors.white))
                : (shown < seq.length
                      ? PlayingCardView(key: ValueKey(shown), card: seq[shown], width: 100)
                      : const Text('What is the running count?', style: TextStyle(color: Colors.white, fontSize: 18))),
          ),
          const SizedBox(height: 8),
          if (seq.isNotEmpty && !done) LinearProgressIndicator(value: (shown + 1) / seq.length),
          const SizedBox(height: 12),
          if (done) ...[
            TextField(
              controller: answer,
              keyboardType: const TextInputType.numberWithOptions(signed: true),
              decoration: const InputDecoration(labelText: 'Running count (e.g. 2 or -3)', border: OutlineInputBorder()),
              onSubmitted: (_) => _check(),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _check, child: const Text('Check')),
          ],
          if (feedback != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(feedback!, style: theme.textTheme.bodyLarge),
            ),
          const SizedBox(height: 12),
          FilledButton.tonalIcon(onPressed: _start, icon: const Icon(Icons.play_arrow), label: Text(seq.isEmpty ? 'Start' : 'New round')),
          const SizedBox(height: 12),
          Text('Card counting is taught here as a probability skill. Chips in this app are pretend.', style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

// ============================================================
// Poker hand-ranking drill
// ============================================================

class HandRankTrainer extends StatefulWidget {
  const HandRankTrainer({super.key});
  @override
  State<HandRankTrainer> createState() => _HandRankTrainerState();
}

class _HandRankTrainerState extends State<HandRankTrainer> {
  final rng = GameRng();
  late List<PlayingCard> a, b;
  int? choice; // 0 = A, 1 = B, 2 = tie
  int right = 0, total = 0;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    // Bias toward interesting comparisons: deal until categories are close.
    for (var i = 0; i < 50; i++) {
      final d = Deck.standard(rng: rng);
      a = d.drawMany(5);
      b = d.drawMany(5);
      final ca = evaluate5(a).category.index, cb = evaluate5(b).category.index;
      if ((ca - cb).abs() <= 1 && (ca > 0 || cb > 0 || rng.chance(0.3))) break;
    }
    choice = null;
    setState(() {});
  }

  int get answer {
    final va = evaluate5(a), vb = evaluate5(b);
    return va.score > vb.score ? 0 : (vb.score > va.score ? 1 : 2);
  }

  void _pick(int c) {
    if (choice != null) return;
    final ok = c == answer;
    setState(() {
      choice = c;
      total++;
      if (ok) right++;
    });
    AppScope.read(context).recordSkill('poker.rank', ok);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final va = evaluate5(a), vb = evaluate5(b);
    Widget hand(String label, List<PlayingCard> h, HandValue v, int idx) => Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: feltGreen,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: choice != null && answer == idx ? tableGold : Colors.transparent, width: 3),
      ),
      child: Column(
        children: [
          Text(label, style: const TextStyle(color: Colors.white70)),
          CardRow(cards: sortForDisplay(h), cardWidth: 60, maxOverlap: 0.2),
          if (choice != null)
            Text(
              v.description,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
        ],
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Which Hand Wins?')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Score $right / $total', textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          hand('Hand A', a, va, 0),
          hand('Hand B', b, vb, 1),
          Wrap(
            spacing: 10,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.tonal(onPressed: choice == null ? () => _pick(0) : null, child: const Text('Hand A')),
              FilledButton.tonal(onPressed: choice == null ? () => _pick(1) : null, child: const Text('Hand B')),
              FilledButton.tonal(onPressed: choice == null ? () => _pick(2) : null, child: const Text('Tie')),
            ],
          ),
          if (choice != null) ...[
            const SizedBox(height: 12),
            Text(
              choice == answer
                  ? 'Correct! ${answer == 2 ? 'It\'s a tie.' : '${answer == 0 ? va.description : vb.description} wins.'}'
                  : 'Not quite: ${answer == 2 ? 'the hands tie.' : '${answer == 0 ? 'Hand A' : 'Hand B'} wins with ${answer == 0 ? va.description : vb.description}.'}'
                        '${va.category == vb.category && answer != 2 ? ' Same type of hand, so the higher cards (kickers) decide.' : ''}',
              style: theme.textTheme.bodyLarge,
            ),
            const SizedBox(height: 8),
            FilledButton.icon(onPressed: _deal, icon: const Icon(Icons.navigate_next), label: const Text('Next')),
          ],
        ],
      ),
    );
  }
}

// ============================================================
// Pot odds & outs drill
// ============================================================

class PotOddsTrainer extends StatefulWidget {
  const PotOddsTrainer({super.key});
  @override
  State<PotOddsTrainer> createState() => _PotOddsTrainerState();
}

class _PotOddsTrainerState extends State<PotOddsTrainer> {
  final rng = GameRng();
  late List<PlayingCard> hole, board;
  late List<PlayingCard> outs;
  late int pot, bet;
  bool? choseCall;
  int right = 0, total = 0;

  @override
  void initState() {
    super.initState();
    _deal();
  }

  void _deal() {
    for (var i = 0; i < 400; i++) {
      final d = Deck.standard(rng: rng);
      hole = d.drawMany(2);
      board = d.drawMany(rng.chance(0.5) ? 3 : 4);
      final cur = evaluateBest([...hole, ...board]).category;
      if (cur.index >= HandCategory.straight.index) continue;
      outs = countOuts(hole, board);
      if (outs.length >= 4 && outs.length <= 15) break;
    }
    pot = (rng.nextInt(8) + 2) * 20;
    bet = (rng.nextInt(6) + 1) * 10;
    choseCall = null;
    setState(() {});
  }

  int get unseen => 52 - 2 - board.length;

  /// Probability of hitting by the river if the opponent is all-in (no more betting).
  double get hitProb {
    if (board.length == 4) return outs.length / unseen;
    final miss = (unseen - outs.length) / unseen * (unseen - 1 - outs.length) / (unseen - 1);
    return 1 - miss;
  }

  double get required => bet / (pot + bet + bet);

  void _pick(bool call) {
    if (choseCall != null) return;
    final shouldCall = hitProb >= required;
    final ok = call == shouldCall;
    setState(() {
      choseCall = call;
      total++;
      if (ok) right++;
    });
    AppScope.read(context).recordSkill('poker.odds', ok);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cardsToCome = 5 - board.length;
    return Scaffold(
      appBar: AppBar(title: const Text('Pot Odds Drill')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Score $right / $total', textAlign: TextAlign.center, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: feltGreen, borderRadius: BorderRadius.circular(14)),
            child: Column(
              children: [
                const Text('Board', style: TextStyle(color: Colors.white70)),
                CardRow(cards: board, cardWidth: 56, maxOverlap: 0.1),
                const SizedBox(height: 8),
                const Text('Your hand', style: TextStyle(color: Colors.white70)),
                CardRow(cards: hole, cardWidth: 64, maxOverlap: 0.1),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Pot: $pot. Your opponent goes ALL-IN for $bet (pot is now ${pot + bet}). '
            'Assume you win only if you improve. $cardsToCome card${cardsToCome == 1 ? '' : 's'} to come. Call or fold?',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            alignment: WrapAlignment.center,
            children: [
              FilledButton.tonal(onPressed: choseCall == null ? () => _pick(true) : null, child: Text('Call $bet')),
              FilledButton.tonal(onPressed: choseCall == null ? () => _pick(false) : null, child: const Text('Fold')),
            ],
          ),
          if (choseCall != null) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(choseCall == (hitProb >= required) ? 'Correct!' : 'Not quite.', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text('Outs (${outs.length}): ${outs.map((c) => c.short).join(' ')}'),
                    Text(
                      'Chance to improve: ${(hitProb * 100).toStringAsFixed(1)}% '
                      '(rule of ${cardsToCome == 2 ? '4' : '2'}: ≈${outs.length * (cardsToCome == 2 ? 4 : 2)}%)',
                    ),
                    Text('Required equity: $bet ÷ (${pot + bet} + $bet) = ${(required * 100).toStringAsFixed(1)}%'),
                    const SizedBox(height: 4),
                    Text(
                      hitProb >= required
                          ? 'Your chance is higher than the price, so calling wins chips over time.'
                          : 'The price is too high for your chance to improve, so folding saves chips.',
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Outs here count cards that improve your hand type; some could still lose to a better hand.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(onPressed: _deal, icon: const Icon(Icons.navigate_next), label: const Text('Next')),
          ],
        ],
      ),
    );
  }
}
