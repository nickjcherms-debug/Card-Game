// Computer players for Spades (bidding and card play). Uses only public
// information plus the player's own hand.
import '../../core/cards.dart';
import '../../core/game.dart';
import 'spades_engine.dart';

/// Estimated tricks a hand will take — used for bids and for the tutor.
double estimateTricks(List<PlayingCard> hand) {
  int len(Suit s) => hand.where((c) => c.suit == s).length;
  bool has(Rank r, Suit s) => hand.contains(PlayingCard(r, s));
  var t = 0.0;
  final spades = len(Suit.spades);
  for (final s in [Suit.clubs, Suit.diamonds, Suit.hearts]) {
    final n = len(s);
    if (has(Rank.ace, s)) t += n <= 5 ? 1.0 : 0.7;
    if (has(Rank.king, s) && n >= 2 && n <= 5) t += has(Rank.ace, s) ? 0.8 : 0.55;
    if (has(Rank.queen, s) && n >= 3 && n <= 4 && (has(Rank.ace, s) || has(Rank.king, s))) t += 0.3;
    if (spades >= 3) {
      if (n == 0) t += 0.8;
      if (n == 1) t += 0.4;
    }
  }
  if (has(Rank.ace, Suit.spades)) t += 1;
  if (has(Rank.king, Suit.spades)) t += spades >= 2 ? 0.9 : 0.4;
  if (has(Rank.queen, Suit.spades)) t += spades >= 3 ? 0.7 : 0.2;
  if (has(Rank.jack, Suit.spades)) t += spades >= 4 ? 0.4 : 0.0;
  if (spades > 3) t += (spades - 3) * 0.75;
  return t;
}

bool goodNilHand(List<PlayingCard> hand) {
  final spades = hand.where((c) => c.suit == Suit.spades).toList();
  if (spades.length > 3) return false;
  if (spades.any((c) => c.rank.value >= 11)) return false;
  final aces = hand.where((c) => c.rank == Rank.ace).length;
  if (aces > 0) return false;
  final kings = hand.where((c) => c.rank == Rank.king).length;
  return kings <= 1 && estimateTricks(hand) < 1.4;
}

class SpadesAi {
  SpadesAi(this.difficulty, {GameRng? rng}) : rng = rng ?? GameRng();
  final Difficulty difficulty;
  final GameRng rng;

  int chooseBid(SpadesEngine e, int me) {
    final hand = e.hands[me];
    final est = estimateTricks(hand);
    if (difficulty == Difficulty.beginner) return est.round().clamp(1, 13);
    final partner = (me + 2) % 4;
    final partnerBid = e.bids[partner];
    if (e.rules.allowNil && goodNilHand(hand) && partnerBid != 0) return 0;
    var b = est.round();
    if (difficulty == Difficulty.advanced) {
      // Bid slightly under on marginal hands to avoid being set; cover a nil partner.
      b = (est - 0.25).round();
      if (partnerBid == 0) b = (est + 0.4).round();
      final others = e.bids.whereType<int>().fold<int>(0, (s, x) => s + x);
      if (others + b > 13) b = (13 - others).clamp(1, 13);
    }
    return b.clamp(1, 13);
  }

  PlayingCard choosePlay(SpadesEngine e, int me) {
    final legal = e.legalFor(me);
    if (legal.length == 1) return legal.first;
    switch (difficulty) {
      case Difficulty.beginner:
        return beginnerPlay(e, me, legal);
      case Difficulty.intermediate:
        return heuristicPlay(e, me, legal);
      case Difficulty.advanced:
        return _monteCarlo(e, me, legal);
    }
  }

  static int _power(PlayingCard c, Suit led) => c.suit == Suit.spades ? 100 + c.rank.value : (c.suit == led ? c.rank.value : 0);

  static ({int player, PlayingCard card}) _currentWinner(Trick t) {
    final w = t.winner(trump: Suit.spades);
    return (player: w, card: t.cardOf(w)!);
  }

  /// Predictable: win with the highest card if possible, otherwise play low.
  static PlayingCard beginnerPlay(SpadesEngine e, int me, List<PlayingCard> legal) {
    final t = e.trick!;
    final sorted = List.of(legal)..sort((a, b) => a.rank.value.compareTo(b.rank.value));
    if (t.isEmpty) return sorted.last;
    final led = t.ledSuit!;
    final win = _currentWinner(t);
    final winners = legal.where((c) => _power(c, led) > _power(win.card, led)).toList()
      ..sort((a, b) => _power(a, led).compareTo(_power(b, led)));
    if (teamOf(win.player) != teamOf(me) && winners.isNotEmpty) return winners.last;
    return sorted.first;
  }

  static PlayingCard heuristicPlay(SpadesEngine e, int me, List<PlayingCard> legal) {
    final t = e.trick!;
    final hand = e.hands[me];
    final team = teamOf(me);
    final partner = (me + 2) % 4;
    final iAmNil = e.bids[me] == 0;
    final partnerNil = e.bids[partner] == 0;
    final nonNilBid = [team, team + 2].where((p) => e.bids[p] != 0).fold<int>(0, (s, p) => s + e.bids[p]!);
    final nonNilTricks = [team, team + 2].where((p) => e.bids[p] != 0).fold<int>(0, (s, p) => s + e.tricksWon[p]);
    final needTricks = nonNilBid - nonNilTricks > 0;
    int asc(PlayingCard a, PlayingCard b) => a.rank.value.compareTo(b.rank.value);

    if (t.isEmpty) {
      if (iAmNil) {
        final l = List.of(legal)..sort(asc);
        return l.first;
      }
      // Cash sure winners (highest outstanding card of a suit).
      for (final c in legal) {
        if (c.suit == Suit.spades && !needTricks) continue;
        final hi = e.tracker.highestOutstanding(c.suit, hand);
        if (needTricks && (hi == null || hi.value < c.rank.value) && c.suit != Suit.spades) return c;
      }
      // Pull trump when long in spades and the team needs tricks.
      final spades = legal.where((c) => c.suit == Suit.spades).toList()..sort(asc);
      if (needTricks && spades.length >= 4) return spades.last;
      // Otherwise lead low from the longest side suit.
      final side = legal.where((c) => c.suit != Suit.spades).toList();
      final pool = side.isNotEmpty ? side : legal;
      Suit longest = pool.first.suit;
      for (final s in Suit.values) {
        if (pool.where((c) => c.suit == s).length > pool.where((c) => c.suit == longest).length) longest = s;
      }
      final fromLongest = pool.where((c) => c.suit == longest).toList()..sort(asc);
      return fromLongest.first;
    }

    final led = t.ledSuit!;
    final win = _currentWinner(t);
    final partnerWinning = win.player == partner;
    final winners = legal.where((c) => _power(c, led) > _power(win.card, led)).toList()
      ..sort((a, b) => _power(a, led).compareTo(_power(b, led)));
    final losers = legal.where((c) => _power(c, led) < _power(win.card, led)).toList()
      ..sort((a, b) => _power(b, led).compareTo(_power(a, led))); // highest loser first
    final lowest = List.of(legal)..sort((a, b) => _power(a, led).compareTo(_power(b, led)));
    final isLast = t.length == 3;

    if (iAmNil) {
      if (losers.isNotEmpty) return losers.first; // highest card that still loses
      return lowest.first;
    }
    if (partnerNil && win.player == partner) {
      // Cover partner's nil: take this trick if we can.
      if (winners.isNotEmpty) return isLast ? winners.first : winners.last;
    }
    if (partnerWinning && !partnerNil) {
      // Don't overtake partner.
      return _discardLow(lowest, led);
    }
    if (needTricks && winners.isNotEmpty) {
      // Win as cheaply as possible; if not last, win convincingly.
      return isLast ? winners.first : (winners.last.suit == Suit.spades ? winners.first : winners.last);
    }
    if (!needTricks) {
      // Avoid bags: play the highest card that loses.
      if (losers.isNotEmpty) return losers.first;
    }
    return _discardLow(lowest, led);
  }

  static PlayingCard _discardLow(List<PlayingCard> lowestFirst, Suit led) {
    // Prefer not to waste spades when discarding.
    final nonSpade = lowestFirst.where((c) => c.suit != Suit.spades || led == Suit.spades).toList();
    return (nonSpade.isNotEmpty ? nonSpade : lowestFirst).first;
  }

  PlayingCard _monteCarlo(SpadesEngine e, int me, List<PlayingCard> legal) {
    const samples = 16;
    final totals = {for (final c in legal) c: 0.0};
    final team = teamOf(me);
    for (var s = 0; s < samples; s++) {
      final world = _sample(e, me);
      for (final c in legal) {
        final sim = e.simulationCopy(world);
        sim.play(me, c);
        while (sim.phase == SpadesPhase.playing) {
          final p = sim.currentPlayer;
          final l = sim.legalFor(p);
          sim.play(p, l.length == 1 ? l.first : heuristicPlay(sim, p, l));
        }
        final sc = sim.computeHandScore();
        totals[c] = totals[c]! + (sc.points[team] - sc.points[1 - team]) - sc.bagsAdded[team] * 4.0;
      }
    }
    var best = legal.first;
    for (final c in legal) {
      if (totals[c]! > totals[best]!) best = c;
    }
    return best;
  }

  List<List<PlayingCard>> _sample(SpadesEngine e, int me) {
    final need = [for (var i = 0; i < 4; i++) e.hands[i].length];
    final known = <PlayingCard>{...e.hands[me], ...e.tracker.played};
    final unseen = [
      for (final c in Deck.standard52())
        if (!known.contains(c)) c,
    ];
    for (var attempt = 0; attempt < 30; attempt++) {
      final pool = List.of(unseen);
      rng.shuffle(pool);
      final w = [for (var i = 0; i < 4; i++) i == me ? List.of(e.hands[me]) : <PlayingCard>[]];
      var ok = true;
      for (final c in pool) {
        final cands = [
          for (var p = 0; p < 4; p++)
            if (p != me && w[p].length < need[p] && !e.tracker.voids[p].contains(c.suit)) p,
        ];
        if (cands.isEmpty) {
          ok = false;
          break;
        }
        w[rng.pick(cands)].add(c);
      }
      if (ok) return w;
    }
    final pool = List.of(unseen);
    rng.shuffle(pool);
    final w = [for (var i = 0; i < 4; i++) i == me ? List.of(e.hands[me]) : <PlayingCard>[]];
    for (final c in pool) {
      w[[
            for (var p = 0; p < 4; p++)
              if (p != me && w[p].length < need[p]) p,
          ].first]
          .add(c);
    }
    return w;
  }
}

String spadesBidHint(List<PlayingCard> hand) {
  final est = estimateTricks(hand);
  final nil = goodNilHand(hand);
  final b = StringBuffer(
    'This hand looks worth about ${est.toStringAsFixed(1)} tricks, so a bid of ${est.round().clamp(1, 13)} is reasonable. ',
  );
  b.write('Count aces as about one trick each, guarded kings as most of a trick, and every spade beyond the third as a likely winner. ');
  if (nil) b.write('This hand is weak with no high spades — it could also be a candidate for a nil bid (+100 if you take zero tricks).');
  return b.toString();
}

String spadesPlayHint(SpadesEngine e, int me) {
  final legal = e.legalFor(me);
  if (legal.isEmpty) return 'Wait for your turn.';
  final s = SpadesAi.heuristicPlay(e, me, legal);
  final t = e.trick!;
  final b = StringBuffer('Suggested play: ${s.spoken}. ');
  final team = teamOf(me);
  final need = e.teamBid(team) - e.teamTricks(team);
  b.write(
    need > 0
        ? 'Your team still needs $need trick${need == 1 ? '' : 's'} to make its bid. '
        : 'Your team has made its bid — extra tricks become bags, so try to lose. ',
  );
  if (t.isEmpty) {
    b.write(e.spadesBroken ? 'You are leading.' : 'Spades are not broken, so lead another suit if you can.');
  } else if (legal.first.suit != t.ledSuit) {
    b.write('You are out of ${t.ledSuit!.label.toLowerCase()}, so you may trump with a spade or discard.');
  } else {
    b.write('You must follow ${t.ledSuit!.label.toLowerCase()}.');
  }
  return b.toString();
}
