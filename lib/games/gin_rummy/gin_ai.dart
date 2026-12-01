// Computer opponent for Gin Rummy. Uses its own hand plus public info
// (discard pile and which cards the opponent picked up).
import '../../core/cards.dart';
import '../../core/game.dart';
import 'gin_engine.dart';

class GinAi {
  GinAi(this.difficulty, {GameRng? rng}) : rng = rng ?? GameRng();
  final Difficulty difficulty;
  final GameRng rng;

  /// Should we take [card] (upcard or top discard)?
  bool wantsCard(GinEngine e, int me, PlayingCard card) {
    final hand = e.hands[me];
    final before = bestArrangement(hand).deadwoodValue;
    final withCard = [...hand, card];
    final arr = bestArrangement(withCard);
    final inMeld = arr.melds.any((m) => m.cards.contains(card));
    if (inMeld) {
      // Must still be able to discard something else and be better off.
      final best = _bestDiscard(e, me, withCard, forbid: card).deadwood;
      return best < before;
    }
    if (difficulty == Difficulty.beginner) return false;
    // Take a low card that is close to forming a meld.
    return ginValue(card) <= 3 && _connections(hand, card) >= 1 && difficulty == Difficulty.advanced;
  }

  int _connections(List<PlayingCard> hand, PlayingCard c) {
    var n = 0;
    for (final h in hand) {
      if (h.rank == c.rank) n++;
      if (h.suit == c.suit && (h.rank.lowValue - c.rank.lowValue).abs() <= 2) n++;
    }
    return n;
  }

  ({PlayingCard card, int deadwood}) _bestDiscard(GinEngine e, int me, List<PlayingCard> hand, {PlayingCard? forbid}) {
    PlayingCard? best;
    var bestScore = double.infinity;
    var bestDw = 0;
    final opp = 1 - me;
    for (final c in hand) {
      if (c == forbid) continue;
      final rest = List.of(hand)..remove(c);
      final dw = bestArrangement(rest).deadwoodValue;
      var score = dw.toDouble();
      if (difficulty != Difficulty.beginner) {
        // Prefer keeping cards that connect to others (future melds).
        score += _connections(rest, c) * 0.8;
        // Prefer throwing high cards.
        score -= ginValue(c) * 0.05;
      }
      if (difficulty == Difficulty.advanced) {
        // Avoid feeding the opponent: they picked up cards of this rank or a nearby same-suit card.
        for (final p in e.pickedFromDiscard[opp]) {
          if (p.rank == c.rank) score += 4;
          if (p.suit == c.suit && (p.rank.lowValue - c.rank.lowValue).abs() <= 2) score += 3;
        }
        // Discards the opponent passed on are safer.
        if (e.discardsBy[opp].any((d) => d.rank == c.rank)) score -= 1.5;
      }
      if (score < bestScore) {
        bestScore = score;
        best = c;
        bestDw = dw;
      }
    }
    return (card: best!, deadwood: bestDw);
  }

  /// Plays a complete turn for the computer. Returns a short description.
  String playTurn(GinEngine e) {
    final me = e.current;
    if (e.phase == GinPhase.upcardOffer) {
      if (wantsCard(e, me, e.topDiscard!)) {
        final c = e.topDiscard!;
        e.takeUpcard();
        return '${e.names[me]} takes the upcard ${c.short}. ${_finishTurn(e, me)}';
      }
      e.passUpcard();
      if (e.phase == GinPhase.discard && e.current == me) {
        return '${e.names[me]} passes; draws from the stock. ${_finishTurn(e, me)}';
      }
      return '${e.names[me]} passes on the upcard.';
    }
    if (e.phase == GinPhase.draw) {
      final top = e.topDiscard;
      if (top != null && wantsCard(e, me, top)) {
        e.drawFromDiscard();
        return '${e.names[me]} picks up ${top.short}. ${_finishTurn(e, me)}';
      }
      e.drawFromStock();
      return '${e.names[me]} draws from the stock. ${_finishTurn(e, me)}';
    }
    if (e.phase == GinPhase.discard) return _finishTurn(e, me);
    return '';
  }

  String _finishTurn(GinEngine e, int me) {
    final choice = _bestDiscard(e, me, e.hands[me], forbid: e.drawnFromDiscard);
    if (choice.deadwood <= e.rules.knockLimit && _shouldKnock(e, choice.deadwood)) {
      final r = e.knock(choice.card);
      return r.gin ? '${e.names[me]} goes GIN!' : '${e.names[me]} knocks with ${choice.deadwood} deadwood.';
    }
    e.discard(choice.card);
    return 'Discards ${choice.card.short}.';
  }

  bool _shouldKnock(GinEngine e, int deadwood) {
    if (deadwood == 0) return true;
    switch (difficulty) {
      case Difficulty.beginner:
        return true;
      case Difficulty.intermediate:
        return deadwood <= 6 || e.stock.length < 20;
      case Difficulty.advanced:
        // Knock early; late in the hand the opponent is more likely to undercut,
        // so only knock with low deadwood.
        final turnsPlayed = 31 - e.stock.length;
        if (turnsPlayed < 8) return true;
        return deadwood <= (e.stock.length > 14 ? 7 : 4);
    }
  }
}

String ginHint(GinEngine e, int me) {
  final hand = e.hands[me];
  final arr = bestArrangement(hand);
  final b = StringBuffer();
  if (e.phase == GinPhase.upcardOffer || e.phase == GinPhase.draw) {
    final top = e.topDiscard;
    b.write('Your melds: ${arr.melds.isEmpty ? 'none yet' : arr.melds.join(' | ')}. Deadwood: ${arr.deadwoodValue}. ');
    if (top != null) {
      final withTop = bestArrangement([...hand, top]);
      final helps = withTop.melds.any((m) => m.cards.contains(top));
      b.write(
        helps
            ? 'The ${top.spoken} would complete a meld — taking it is a good idea.'
            : 'The ${top.spoken} does not make a meld for you. Drawing from the stock hides your plans from your opponent.',
      );
    }
    return b.toString();
  }
  if (e.phase == GinPhase.discard) {
    final ai = GinAi(Difficulty.intermediate);
    final choice = ai._bestDiscard(e, me, hand, forbid: e.drawnFromDiscard);
    b.write('Consider discarding the ${choice.card.spoken}: it leaves ${choice.deadwood} deadwood. ');
    b.write('Throw high unmatched cards (face cards count 10) and keep cards that are close to sets or runs. ');
    if (choice.deadwood == 0) {
      b.write('That would be GIN — worth a ${e.rules.ginBonus}-point bonus!');
    } else if (choice.deadwood <= e.rules.knockLimit) {
      b.write(
        'You may KNOCK with ${choice.deadwood} deadwood (limit ${e.rules.knockLimit}). Knocking early is strong; knocking late risks an undercut.',
      );
    }
  }
  return b.toString();
}
