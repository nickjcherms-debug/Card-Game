// Computer poker players. They estimate equity against RANDOM opponent hands
// (they never look at real hidden cards) and combine it with pot odds,
// position and a personality style.
import '../../core/cards.dart';
import '../../core/game.dart';
import 'hand_evaluator.dart';
import 'holdem_engine.dart';

class HoldemDecision {
  HoldemDecision(this.action, this.reason);
  final PokerAction action;
  final String reason;
}

class HoldemAi {
  HoldemAi(this.difficulty, {GameRng? rng}) : rng = rng ?? GameRng();
  final Difficulty difficulty;
  final GameRng rng;

  HoldemDecision decide(HoldemEngine e) {
    final seat = e.current;
    final p = e.players[seat];
    final types = e.legalTypes();
    final toCall = e.toCallFor(seat);
    final pot = e.pot;
    final opponents = e.players.where((o) => o.inHand).length - 1;
    final equity = e.street == Street.preflop && difficulty == Difficulty.beginner
        ? _preflopEquityGuess(p.hole, opponents)
        : estimateEquity(p.hole, e.board, opponents, rng, trials: difficulty == Difficulty.advanced ? 400 : 200);
    final potOdds = toCall == 0 ? 0.0 : toCall / (pot + toCall);
    final style = p.style;

    PokerAction raiseTo(double potFraction) {
      if (!types.contains(PokerActionType.raise) && !types.contains(PokerActionType.bet)) {
        return types.contains(PokerActionType.call)
            ? const PokerAction(PokerActionType.call)
            : (types.contains(PokerActionType.check) ? const PokerAction(PokerActionType.check) : const PokerAction(PokerActionType.allIn));
      }
      final target = (e.currentBet + (pot + toCall) * potFraction).round();
      final minT = e.minRaiseTo(seat);
      final maxT = e.maxRaiseTo(seat);
      var t = target < minT ? minT : target;
      // Round to big blinds for natural-looking bets.
      t = ((t / e.bigBlind).round() * e.bigBlind).clamp(minT, maxT);
      if (t >= maxT) return const PokerAction(PokerActionType.allIn);
      return PokerAction(e.currentBet == 0 ? PokerActionType.bet : PokerActionType.raise, t);
    }

    PokerAction passive() {
      if (types.contains(PokerActionType.check)) return const PokerAction(PokerActionType.check);
      return const PokerAction(PokerActionType.fold);
    }

    PokerAction callOrCheck() {
      if (types.contains(PokerActionType.check)) return const PokerAction(PokerActionType.check);
      if (types.contains(PokerActionType.call)) return const PokerAction(PokerActionType.call);
      return const PokerAction(PokerActionType.allIn);
    }

    final pct = (equity * 100).round();
    switch (difficulty) {
      case Difficulty.beginner:
        // Loose-passive "calling station": easy to read, rarely bluffs.
        if (equity > 0.8 - 0.15 * (opponents - 1).clamp(0, 3) && rng.chance(0.6)) {
          return HoldemDecision(raiseTo(0.5), 'Strong hand (~$pct% equity)');
        }
        if (toCall == 0) return HoldemDecision(callOrCheck(), 'Free card');
        if (equity >= potOdds * 0.8 || toCall <= e.bigBlind * 2) {
          return HoldemDecision(callOrCheck(), 'Curious caller');
        }
        return HoldemDecision(passive(), 'Gives up (~$pct% equity)');
      case Difficulty.intermediate:
      case Difficulty.advanced:
        final adv = difficulty == Difficulty.advanced;
        final multiwayFactor = 1.0 / (opponents.clamp(1, 6));
        // Value thresholds relative to a fair share of the pot.
        final strong = (multiwayFactor * 1.7).clamp(0.45, 0.85) - style * 0.06;
        final decent = (multiwayFactor * 1.15).clamp(0.3, 0.7) - style * 0.05;
        final lateSeat = _isLatePosition(e, seat);
        if (equity >= strong) {
          final sizing = adv ? (equity > 0.85 ? 0.75 : 0.6) : 0.6;
          return HoldemDecision(raiseTo(sizing), 'Value raise (~$pct% equity)');
        }
        if (toCall == 0) {
          // Possible bluff / semi-bluff when checked to.
          final bluffChance = (adv ? 0.18 : 0.08) + (lateSeat ? 0.08 : 0) + style * 0.06;
          if (e.street != Street.preflop && equity > 0.25 && rng.chance(bluffChance)) {
            return HoldemDecision(raiseTo(0.5), 'Semi-bluff with a draw');
          }
          if (equity >= decent && rng.chance(adv ? 0.5 : 0.35)) {
            return HoldemDecision(raiseTo(0.5), 'Thin value bet');
          }
          return HoldemDecision(const PokerAction(PokerActionType.check), 'Check');
        }
        // Facing a bet: compare equity with pot odds (plus a margin).
        final margin = adv ? 0.02 : 0.06;
        final implied = adv && e.street != Street.river ? 0.03 : 0.0;
        if (equity + implied >= potOdds + margin) {
          if (adv && equity >= decent && rng.chance(0.25 + style * 0.1)) {
            return HoldemDecision(raiseTo(0.7), 'Raise for value/protection');
          }
          return HoldemDecision(callOrCheck(), 'Pot odds justify a call ($pct% vs ${(potOdds * 100).round()}% needed)');
        }
        return HoldemDecision(passive(), 'Fold: $pct% equity < ${(potOdds * 100).round()}% needed');
    }
  }

  bool _isLatePosition(HoldemEngine e, int seat) {
    final active = e.players.where((p) => p.inHand).length;
    var after = 0;
    for (var k = 1; k < e.players.length; k++) {
      final i = (seat + k) % e.players.length;
      if (e.players[i].inHand) after++;
      if (i == e.button) break;
    }
    return seat == e.button || after <= (active / 3).ceil();
  }

  double _preflopEquityGuess(List<PlayingCard> hole, int opponents) {
    final s = preflopStrength(hole[0], hole[1]);
    final heads = (0.30 + s / 20 * 0.55).clamp(0.3, 0.85);
    var eq = heads;
    for (var i = 1; i < opponents; i++) {
      eq *= 0.78;
    }
    return eq;
  }
}

/// Offline coaching for the human's poker decision.
String holdemHint(HoldemEngine e, int seat, GameRng rng) {
  final p = e.players[seat];
  final opponents = e.players.where((o) => o.inHand).length - 1;
  final eq = estimateEquity(p.hole, e.board, opponents, rng, trials: 500);
  final toCall = e.toCallFor(seat);
  final pot = e.pot;
  final b = StringBuffer();
  final hv = e.currentHand(seat);
  if (e.street == Street.preflop) {
    final s = preflopStrength(p.hole[0], p.hole[1]);
    b.write(
      'Starting hand ${p.hole[0].short} ${p.hole[1].short}: ${s >= 10
          ? 'premium'
          : s >= 7
          ? 'playable'
          : s >= 5
          ? 'marginal'
          : 'weak'} '
      '(strength score ${s.toStringAsFixed(1)}). ',
    );
  } else if (hv != null) {
    b.write('You currently have ${hv.description}. ');
  }
  b.write('Against $opponents random hand${opponents == 1 ? '' : 's'}, your estimated equity is ${(eq * 100).round()}%. ');
  if (toCall > 0) {
    final need = toCall / (pot + toCall);
    b.write('Calling $toCall to win a pot of $pot means you need at least ${(need * 100).round()}% equity to break even. ');
    b.write(
      eq >= need
          ? 'Your equity is enough — calling (or raising with a strong hand) is reasonable.'
          : 'Your equity is below that — folding is usually correct unless you have a strong draw with extra value later.',
    );
  } else {
    b.write(
      eq > 0.6
          ? 'Nobody has bet. With a strong hand, betting builds the pot.'
          : 'Nobody has bet. Checking keeps the pot small and shows you the next card for free.',
    );
  }
  if (e.board.length >= 3 && e.board.length <= 4) {
    final outs = countOuts(p.hole, e.board);
    if (outs.isNotEmpty && outs.length <= 20) {
      final pctNext = (outs.length * (e.board.length == 3 ? 4 : 2)).clamp(0, 100);
      b.write(
        ' You have about ${outs.length} outs to improve (rule of ${e.board.length == 3 ? '4' : '2'}: ≈$pctNext% by the river${e.board.length == 3 ? '' : ''}).',
      );
    }
  }
  b.write(' (Equity is estimated against random hands; real opponents\' ranges depend on how they bet.)');
  return b.toString();
}
