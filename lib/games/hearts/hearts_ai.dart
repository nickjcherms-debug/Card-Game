// Computer opponents for Hearts. They only use information a real player
// could know: their own hand, cards played, shown voids and cards they passed.
import '../../core/cards.dart';
import '../../core/game.dart';
import 'hearts_engine.dart';

class HeartsAi {
  HeartsAi(this.difficulty, {GameRng? rng}) : rng = rng ?? GameRng();
  final Difficulty difficulty;
  final GameRng rng;

  /// Cards this AI passed this hand (known to be with the receiver).
  final Map<int, List<PlayingCard>> passedTo = {};

  // ---------------- Passing ----------------

  List<PlayingCard> choosePass(HeartsEngine e, int me) {
    final hand = e.hands[me];
    if (difficulty == Difficulty.beginner) {
      final sorted = List.of(hand)..sort((a, b) => b.rank.value.compareTo(a.rank.value));
      return sorted.take(3).toList();
    }
    return passHeuristic(hand);
  }

  static List<PlayingCard> passHeuristic(List<PlayingCard> hand) {
    final scores = <PlayingCard, double>{};
    final spades = hand.where((c) => c.suit == Suit.spades).length;
    int count(Suit s) => hand.where((c) => c.suit == s).length;
    for (final c in hand) {
      var s = c.rank.value.toDouble();
      if (c == queenOfSpades) s += spades >= 5 ? 0 : 20;
      if (c.suit == Suit.spades && c.rank.value > 12) s += spades >= 5 ? -4 : 14; // A♠ K♠ attract the queen
      if (c.suit == Suit.spades && c.rank.value < 12) s -= 6; // low spades protect you
      if (c.suit == Suit.hearts) s += c.rank.value > 10 ? 4 : 0;
      if (c.suit == Suit.clubs || c.suit == Suit.diamonds) {
        if (count(c.suit) <= 2) s += 5; // help create a void
      }
      if (c == twoOfClubs) s -= 10;
      scores[c] = s;
    }
    final sorted = List.of(hand)..sort((a, b) => scores[b]!.compareTo(scores[a]!));
    return sorted.take(3).toList();
  }

  // ---------------- Playing ----------------

  PlayingCard choosePlay(HeartsEngine e, int me) {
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

  /// Predictable: follow with the lowest card; when void, dump the highest.
  static PlayingCard beginnerPlay(HeartsEngine e, int me, List<PlayingCard> legal) {
    final t = e.trick!;
    final sorted = List.of(legal)..sort((a, b) => a.rank.value.compareTo(b.rank.value));
    if (t.isEmpty || legal.first.suit == t.ledSuit) return sorted.first;
    if (legal.contains(queenOfSpades)) return queenOfSpades;
    return sorted.last;
  }

  static PlayingCard heuristicPlay(HeartsEngine e, int me, List<PlayingCard> legal) {
    final t = e.trick!;
    final hand = e.hands[me];
    final tr = e.tracker;
    final queenOut = !tr.played.contains(queenOfSpades) && !hand.contains(queenOfSpades);
    if (t.isEmpty) {
      // Leading. Flush the queen with low spades if we don't hold Q/K/A of spades.
      final holdsHighSpade = hand.any((c) => c.suit == Suit.spades && c.rank.value >= 12);
      final lowSpades = legal.where((c) => c.suit == Suit.spades && c.rank.value < 12).toList()
        ..sort((a, b) => a.rank.value.compareTo(b.rank.value));
      if (queenOut && !holdsHighSpade && lowSpades.isNotEmpty) return lowSpades.first;
      // Otherwise lead the lowest card from the suit where it is least likely to win.
      PlayingCard? best;
      var bestScore = double.infinity;
      for (final c in legal) {
        var s = c.rank.value.toDouble();
        if (c.suit == Suit.hearts) s += 6;
        if (c.suit == Suit.spades && c.rank.value >= 12 && queenOut) s += 30;
        final higherOut = Rank.values.where((r) => r.value > c.rank.value).where((r) {
          final pc = PlayingCard(r, c.suit);
          return !tr.played.contains(pc) && !hand.contains(pc);
        }).length;
        if (higherOut == 0) s += 15; // would surely win
        if (s < bestScore) {
          bestScore = s;
          best = c;
        }
      }
      return best!;
    }
    final led = t.ledSuit!;
    final following = legal.first.suit == led;
    final trickPoints = t.cards.fold<int>(0, (s, c) => s + heartsPoints(c));
    final winnerCard = t.cards.where((c) => c.suit == led).reduce((a, b) => a.rank.value > b.rank.value ? a : b);
    final isLast = t.length == 3;
    if (following) {
      final under = legal.where((c) => c.rank.value < winnerCard.rank.value).toList()..sort((a, b) => b.rank.value.compareTo(a.rank.value));
      // Spades special: dump the queen under a higher spade.
      if (led == Suit.spades && legal.contains(queenOfSpades) && winnerCard.rank.value > 12) return queenOfSpades;
      if (under.isNotEmpty) {
        // Play the highest card that still loses.
        final u = under.where((c) => c != queenOfSpades || winnerCard.rank.value > 12).toList();
        if (u.isNotEmpty) return u.first;
      }
      final sorted = List.of(legal)..sort((a, b) => a.rank.value.compareTo(b.rank.value));
      final noQueen = sorted.where((c) => c != queenOfSpades).toList();
      if (isLast && trickPoints == 0) {
        // Safe to win: get rid of the highest card (but never the queen).
        return noQueen.isNotEmpty ? noQueen.last : sorted.last;
      }
      if (led == Suit.spades && queenOut) {
        // Avoid taking the Q♠ with A/K if possible.
        final low = noQueen.where((c) => c.rank.value < 12).toList();
        if (low.isNotEmpty) return low.last;
      }
      return noQueen.isNotEmpty ? noQueen.first : sorted.first;
    }
    // Void: discard.
    if (legal.contains(queenOfSpades)) return queenOfSpades;
    final highSpades = legal.where((c) => c.suit == Suit.spades && c.rank.value > 12).toList();
    if (highSpades.isNotEmpty && queenOut) return highSpades.first;
    final hearts = legal.where((c) => c.suit == Suit.hearts).toList()..sort((a, b) => b.rank.value.compareTo(a.rank.value));
    if (hearts.isNotEmpty) return hearts.first;
    final sorted = List.of(legal)..sort((a, b) => b.rank.value.compareTo(a.rank.value));
    return sorted.first;
  }

  // ---------------- Advanced: sampled look-ahead ----------------

  PlayingCard _monteCarlo(HeartsEngine e, int me, List<PlayingCard> legal) {
    const samples = 20;
    final totals = {for (final c in legal) c: 0.0};
    for (var s = 0; s < samples; s++) {
      final world = _sampleHands(e, me);
      for (final c in legal) {
        final sim = e.simulationCopy(world);
        sim.play(me, c);
        while (sim.phase == HeartsPhase.playing) {
          final p = sim.currentPlayer;
          final l = sim.legalFor(p);
          sim.play(p, l.length == 1 ? l.first : heuristicPlay(sim, p, l));
        }
        totals[c] = totals[c]! + _cost(sim, me);
      }
    }
    var best = legal.first;
    for (final c in legal) {
      if (totals[c]! < totals[best]!) best = c;
    }
    return best;
  }

  /// Cost to [me] of a finished simulated hand (handles moon shots).
  double _cost(HeartsEngine sim, int me) {
    final pts = sim.handPoints; // already moon-adjusted
    final mine = pts[me].toDouble();
    final others = [
      for (var i = 0; i < 4; i++)
        if (i != me) pts[i],
    ];
    final avgOther = others.reduce((a, b) => a + b) / 3;
    return mine - avgOther * 0.25;
  }

  /// Deal the unseen cards to opponents consistently with public knowledge.
  List<List<PlayingCard>> _sampleHands(HeartsEngine e, int me) {
    final world = [for (var i = 0; i < 4; i++) <PlayingCard>[]];
    world[me] = List.of(e.hands[me]);
    final need = [for (var i = 0; i < 4; i++) e.hands[i].length];
    final known = <PlayingCard>{...e.hands[me], ...e.tracker.played, ...e.trick!.cards};
    final unseen = <PlayingCard>[];
    for (final c in Deck.standard52()) {
      if (!known.contains(c)) unseen.add(c);
    }
    // Cards we passed are known to be with the receiver (if not yet played).
    passedTo.forEach((to, cards) {
      for (final c in cards) {
        if (unseen.remove(c)) world[to].add(c);
      }
    });
    for (var attempt = 0; attempt < 30; attempt++) {
      final pool = List.of(unseen);
      rng.shuffle(pool);
      final w = [for (var i = 0; i < 4; i++) List.of(world[i])];
      var ok = true;
      for (final c in pool) {
        final candidates = [
          for (var p = 0; p < 4; p++)
            if (p != me && w[p].length < need[p] && !e.tracker.voids[p].contains(c.suit)) p,
        ];
        if (candidates.isEmpty) {
          ok = false;
          break;
        }
        w[rng.pick(candidates)].add(c);
      }
      if (ok) return w;
    }
    // Fallback: ignore void constraints.
    final pool = List.of(unseen);
    rng.shuffle(pool);
    final w = [for (var i = 0; i < 4; i++) List.of(world[i])];
    for (final c in pool) {
      final p = [
        for (var p = 0; p < 4; p++)
          if (p != me && w[p].length < need[p]) p,
      ].first;
      w[p].add(c);
    }
    return w;
  }
}

/// Offline tutor hint for the human player's Hearts decision.
String heartsHint(HeartsEngine e, int me) {
  final legal = e.legalFor(me);
  if (legal.isEmpty) return 'Wait for your turn.';
  final suggestion = HeartsAi.heuristicPlay(e, me, legal);
  final t = e.trick!;
  final buf = StringBuffer('Suggested play: ${suggestion.spoken}. ');
  if (t.isEmpty) {
    if (e.trickNumber == 0) return 'The player holding the 2 of Clubs must lead it to start the hand.';
    buf.write(
      e.heartsBroken
          ? 'You are leading. Lead low cards in suits where someone else is likely to hold higher cards, so you lose the trick safely.'
          : 'Hearts are not broken yet, so you cannot lead a heart unless you have nothing else. Lead a low card that is unlikely to win.',
    );
    if (suggestion.suit == Suit.spades && suggestion.rank.value < 12) {
      buf.write(' Leading low spades can "smoke out" the Queen of Spades from whoever holds it.');
    }
  } else if (suggestion.suit == t.ledSuit) {
    buf.write(
      'You must follow ${t.ledSuit!.label.toLowerCase()}. Playing the highest card that still loses keeps your low cards for later and avoids taking points.',
    );
  } else {
    buf.write(
      'You have no ${t.ledSuit!.label.toLowerCase()}, so you may discard anything. This is your chance to unload the Queen of Spades or high hearts onto another player.',
    );
  }
  return buf.toString();
}
