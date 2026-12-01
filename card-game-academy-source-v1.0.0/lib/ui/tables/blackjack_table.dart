import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../games/blackjack/blackjack_engine.dart';
import '../../games/blackjack/blackjack_strategy.dart';
import '../cards/card_widget.dart';
import '../widgets/common.dart';

class BlackjackTable extends StatefulWidget {
  const BlackjackTable({super.key});
  @override
  State<BlackjackTable> createState() => _BlackjackTableState();
}

class _BlackjackTableState extends State<BlackjackTable> {
  late BlackjackEngine engine;
  late BasicStrategy strategy;
  int bet = 10;
  int dealerShown = 2;
  bool animating = false;
  bool showCount = false;
  String message = 'Place your bet and tap Deal.';
  bool _init = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_init) return;
    _init = true;
    final app = AppScope.read(context);
    final rules = BlackjackRules.fromJson((app.settings.gameOptions['blackjack'] as Map?)?.cast<String, dynamic>());
    _setup(rules, app.profile.bankrolls['blackjack'] ?? 1000);
  }

  void _setup(BlackjackRules rules, int bankroll) {
    engine = BlackjackEngine(rules: rules, bankroll: bankroll.toDouble());
    strategy = BasicStrategy(rules);
    dealerShown = 2;
  }

  double get cardW {
    final size = MediaQuery.sizeOf(context);
    return (size.shortestSide / 5.2).clamp(54, 100);
  }

  Future<void> _deal() async {
    if (bet > engine.bankroll) bet = engine.bankroll.floor();
    if (bet <= 0) return;
    setState(() {
      engine.startRound(bet);
      dealerShown = 2;
      message = engine.reshuffledThisRound ? 'New shoe shuffled. ' : '';
      if (engine.phase == BjPhase.insurance) {
        message += 'Dealer shows an Ace. Insurance?';
      } else if (engine.phase == BjPhase.playerTurn) {
        message += 'Your move: ${engine.current.describe()} vs dealer ${engine.dealerUp.rank.label}.';
      }
    });
    if (engine.phase == BjPhase.settled) await _finishRound();
  }

  Future<void> _insurance(bool take) async {
    setState(() => engine.resolveInsurance(take));
    if (engine.phase == BjPhase.settled) {
      await _finishRound();
    } else {
      setState(() => message = 'Dealer does not have blackjack. Your move.');
    }
  }

  Future<void> _act(BjAction a) async {
    final app = AppScope.read(context);
    final advice = strategy.adviseFor(engine);
    final best = advice.options.map((o) => o.action).firstWhere(engine.legalActions().contains);
    final handBefore = List.of(engine.current.cards);
    final up = engine.dealerUp;
    setState(() => engine.act(a));
    if (app.settings.showHints && a != best && mounted) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Basic strategy: ${best.label} (${_ev(advice.evOf(best))}) — you chose ${a.label} (${_ev(advice.evOf(a))}).'),
          action: SnackBarAction(
            label: 'Why?',
            onPressed: () => showCoach(
              context,
              gameName: 'Blackjack',
              offlineHint: explainAdvice(advice, cards: handBefore, dealerUp: up, s: strategy),
              stateForAi: engine.describeForPlayer,
            ),
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    }
    if (engine.phase == BjPhase.settled) {
      await _finishRound();
    } else {
      setState(() => message = 'Hand ${engine.active + 1}: ${engine.current.describe()}.');
    }
  }

  String _ev(double ev) => '${ev >= 0 ? '+' : ''}${(ev * 100).toStringAsFixed(1)}%';

  Future<void> _finishRound() async {
    setState(() => animating = true);
    // Reveal dealer cards one at a time.
    while (dealerShown < engine.dealer.length) {
      await botPause(context, factor: 0.8);
      if (!mounted) return;
      setState(() => dealerShown++);
    }
    final net = engine.roundNet;
    final app = AppScope.read(context);
    final outcomes = engine.results.map((r) => r.outcome.label).join(', ');
    setState(() {
      animating = false;
      message =
          '$outcomes · ${net > 0
              ? 'You win ${_n(net)}'
              : net < 0
              ? 'You lose ${_n(-net)}'
              : 'Even'}';
    });
    app.profile.bankrolls['blackjack'] = engine.bankroll.floor();
    app.recordGame('blackjack', won: net > 0, summary: 'Blackjack hand: $outcomes');
  }

  String _n(double v) => v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  void _openRules() async {
    final app = AppScope.read(context);
    var r = engine.rules;
    final updated = await showDialog<BlackjackRules>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) {
          return AlertDialog(
            title: const Text('Table rules'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ListTile(
                    title: const Text('Decks'),
                    trailing: DropdownButton<int>(
                      value: r.decks,
                      items: [
                        for (final d in [1, 2, 4, 6, 8]) DropdownMenuItem(value: d, child: Text('$d')),
                      ],
                      onChanged: (v) => setD(() => r = r.copyWith(decks: v)),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Dealer hits soft 17'),
                    value: r.dealerHitsSoft17,
                    onChanged: (v) => setD(() => r = r.copyWith(dealerHitsSoft17: v)),
                  ),
                  ListTile(
                    title: const Text('Blackjack pays'),
                    trailing: DropdownButton<double>(
                      value: r.blackjackPayout,
                      items: const [
                        DropdownMenuItem(value: 1.5, child: Text('3:2')),
                        DropdownMenuItem(value: 1.2, child: Text('6:5')),
                      ],
                      onChanged: (v) => setD(() => r = r.copyWith(blackjackPayout: v)),
                    ),
                  ),
                  ListTile(
                    title: const Text('Double on'),
                    trailing: DropdownButton<DoubleRule>(
                      value: r.doubleRule,
                      items: [for (final d in DoubleRule.values) DropdownMenuItem(value: d, child: Text(d.label))],
                      onChanged: (v) => setD(() => r = r.copyWith(doubleRule: v)),
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Double after split'),
                    value: r.doubleAfterSplit,
                    onChanged: (v) => setD(() => r = r.copyWith(doubleAfterSplit: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Late surrender'),
                    value: r.lateSurrender,
                    onChanged: (v) => setD(() => r = r.copyWith(lateSurrender: v)),
                  ),
                  SwitchListTile(
                    title: const Text('Re-split aces'),
                    value: r.resplitAces,
                    onChanged: (v) => setD(() => r = r.copyWith(resplitAces: v)),
                  ),
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'These are common casino "house rule" variations. The strategy chart and coach adjust automatically.',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, r), child: const Text('Apply')),
            ],
          );
        },
      ),
    );
    if (updated != null && mounted) {
      app.settings.gameOptions['blackjack'] = updated.toJson();
      app.save();
      setState(() {
        _setup(updated, engine.bankroll.floor());
        message = 'New rules applied. A fresh shoe is ready.';
      });
    }
  }

  void _coach() {
    String hint;
    if (engine.phase == BjPhase.playerTurn) {
      final a = strategy.adviseFor(engine);
      hint = 'Recommended: ${a.best.label}.\n\n${explainAdvice(a, cards: engine.current.cards, dealerUp: engine.dealerUp, s: strategy)}';
    } else if (engine.phase == BjPhase.insurance) {
      hint =
          'Insurance is a side bet that the dealer has blackjack. It pays 2:1, but only about 4 of every 13 cards are 10-values, '
          'so in the long run insurance loses money unless you are counting cards. Basic strategy: decline.';
    } else {
      hint =
          'Choose a bet with the chips, then tap Deal. Chips are pretend — there is no real money in this app.\n\n'
          'Table rules: ${engine.rules.describe()}.';
    }
    showCoach(context, gameName: 'Blackjack', offlineHint: hint, stateForAi: engine.describeForPlayer);
  }

  @override
  Widget build(BuildContext context) {
    final playing = engine.phase == BjPhase.playerTurn;
    final betting = (engine.phase == BjPhase.betting || engine.phase == BjPhase.settled) && !animating;
    final dealerCards = <PlayingCard?>[
      for (var i = 0; i < engine.dealer.length && i < dealerShown; i++) (i == 1 && !engine.holeRevealed) ? null : engine.dealer[i],
    ];
    final dealerTotal = engine.holeRevealed && dealerShown >= engine.dealer.length ? bjTotal(engine.dealer).total : null;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Blackjack'),
        actions: [
          IconButton(tooltip: 'Coach', icon: const Icon(Icons.lightbulb_outline), onPressed: _coach),
          if (!AppScope.of(context).settings.familyMode)
            IconButton(
              tooltip: showCount ? 'Hide card count' : 'Show Hi-Lo card count',
              icon: Icon(showCount ? Icons.visibility_off : Icons.calculate_outlined),
              onPressed: () => setState(() => showCount = !showCount),
            ),
          IconButton(tooltip: 'Table rules', icon: const Icon(Icons.tune), onPressed: betting ? _openRules : null),
        ],
      ),
      body: FeltTable(
        child: SafeArea(
          child: Column(
            children: [
              TableMessage(message),
              if (showCount && !AppScope.of(context).settings.familyMode)
                Text(
                  'Running count ${engine.runningCount} · True count ${engine.trueCount.toStringAsFixed(1)} · ${engine.cardsRemaining} cards left',
                  style: const TextStyle(color: tableGold),
                ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      const SizedBox(height: 8),
                      SeatTag(
                        name: 'Dealer',
                        detail: dealerTotal != null
                            ? '$dealerTotal'
                            : (engine.dealer.isNotEmpty ? 'shows ${engine.dealerUp.rank.label}' : null),
                      ),
                      CardRow(cards: dealerCards, cardWidth: cardW),
                      const SizedBox(height: 6),
                      Text(
                        engine.rules.dealerHitsSoft17
                            ? 'Dealer hits soft 17 · Blackjack pays ${engine.rules.payoutLabel}'
                            : 'Dealer stands on all 17s · Blackjack pays ${engine.rules.payoutLabel}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                      const SizedBox(height: 18),
                      for (var i = 0; i < engine.hands.length; i++) _handView(i),
                    ],
                  ),
                ),
              ),
              _controls(playing, betting),
            ],
          ),
        ),
      ),
    );
  }

  Widget _handView(int i) {
    final h = engine.hands[i];
    final active = engine.phase == BjPhase.playerTurn && i == engine.active;
    final result = engine.phase == BjPhase.settled && !animating && i < engine.results.length ? engine.results[i] : null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          CardRow(cards: h.cards, cardWidth: engine.hands.length > 2 ? cardW * 0.8 : cardW),
          SeatTag(
            name: engine.hands.length > 1 ? 'Hand ${i + 1}' : 'You',
            detail: '${h.describe()}${h.isBust ? ' — bust' : ''}',
            active: active,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ChipBadge(h.bet, size: 16),
                if (result != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    result.outcome.label,
                    style: TextStyle(
                      color: result.net > 0 ? Colors.greenAccent : (result.net < 0 ? Colors.redAccent : Colors.white),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _controls(bool playing, bool betting) {
    final legal = engine.legalActions();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      color: Colors.black.withValues(alpha: 0.3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Text('Chips: ', style: TextStyle(color: Colors.white70)),
              ChipBadge(engine.bankroll, size: 18, color: const Color(0xFF6A1B9A)),
              const Spacer(),
              const Text('Pretend chips only', style: TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
          const SizedBox(height: 8),
          if (engine.phase == BjPhase.insurance)
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                TableButton('Take insurance', onPressed: engine.canAffordInsurance ? () => _insurance(true) : null),
                TableButton('No insurance', primary: true, onPressed: () => _insurance(false)),
              ],
            )
          else if (playing)
            Wrap(
              spacing: 10,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final a in BjAction.values)
                  if (legal.contains(a)) TableButton(a.label, onPressed: () => _act(a), primary: a == BjAction.hit || a == BjAction.stand),
              ],
            )
          else if (betting) ...[
            if (engine.bankroll < 1)
              TableButton(
                'Get 1,000 practice chips',
                primary: true,
                onPressed: () {
                  setState(() => engine.bankroll = 1000);
                },
              )
            else ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final b in [5, 10, 25, 50, 100])
                    ChoiceChip(
                      label: Text('$b'),
                      selected: bet == b,
                      onSelected: b <= engine.bankroll ? (_) => setState(() => bet = b) : null,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              TableButton('Deal ($bet)', icon: Icons.style, primary: true, onPressed: _deal),
            ],
          ] else
            const SizedBox(height: 48, child: Center(child: Text('Dealer playing…'))),
        ],
      ),
    );
  }
}
