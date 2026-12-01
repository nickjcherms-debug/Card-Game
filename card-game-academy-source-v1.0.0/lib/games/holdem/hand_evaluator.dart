// Poker hand evaluator: best 5-card hand from 5–7 cards. Pure Dart.
import '../../core/cards.dart';

enum HandCategory {
  highCard('High Card'),
  pair('One Pair'),
  twoPair('Two Pair'),
  trips('Three of a Kind'),
  straight('Straight'),
  flush('Flush'),
  fullHouse('Full House'),
  quads('Four of a Kind'),
  straightFlush('Straight Flush');

  const HandCategory(this.label);
  final String label;
}

class HandValue implements Comparable<HandValue> {
  HandValue(this.category, this.kickers, this.cards);
  final HandCategory category;

  /// Tie-break rank values, most significant first.
  final List<int> kickers;
  final List<PlayingCard> cards; // the best five cards

  int get score {
    var s = category.index;
    for (var i = 0; i < 5; i++) {
      s = s * 15 + (i < kickers.length ? kickers[i] : 0);
    }
    return s;
  }

  @override
  int compareTo(HandValue other) => score.compareTo(other.score);

  bool beats(HandValue o) => score > o.score;

  String get description {
    String n(int v) => _rankName(v);
    switch (category) {
      case HandCategory.highCard:
        return '${n(kickers[0])}-high';
      case HandCategory.pair:
        return 'Pair of ${n(kickers[0])}s';
      case HandCategory.twoPair:
        return 'Two pair, ${n(kickers[0])}s and ${n(kickers[1])}s';
      case HandCategory.trips:
        return 'Three ${n(kickers[0])}s';
      case HandCategory.straight:
        return '${n(kickers[0])}-high straight';
      case HandCategory.flush:
        return '${n(kickers[0])}-high flush';
      case HandCategory.fullHouse:
        return '${n(kickers[0])}s full of ${n(kickers[1])}s';
      case HandCategory.quads:
        return 'Four ${n(kickers[0])}s';
      case HandCategory.straightFlush:
        return kickers[0] == 14 ? 'Royal flush' : '${n(kickers[0])}-high straight flush';
    }
  }

  @override
  String toString() => description;
}

String _rankName(int v) => switch (v) {
  14 => 'Ace',
  13 => 'King',
  12 => 'Queen',
  11 => 'Jack',
  10 => 'Ten',
  9 => 'Nine',
  8 => 'Eight',
  7 => 'Seven',
  6 => 'Six',
  5 => 'Five',
  4 => 'Four',
  3 => 'Three',
  _ => 'Two',
};

HandValue evaluate5(List<PlayingCard> c) {
  assert(c.length == 5);
  final vals = c.map((x) => x.rank.value).toList()..sort((a, b) => b.compareTo(a));
  final flush = c.every((x) => x.suit == c[0].suit);
  final counts = <int, int>{};
  for (final v in vals) {
    counts[v] = (counts[v] ?? 0) + 1;
  }
  final unique = counts.keys.toList()..sort((a, b) => b.compareTo(a));
  int? straightHigh;
  if (unique.length == 5) {
    if (vals[0] - vals[4] == 4) straightHigh = vals[0];
    if (vals[0] == 14 && vals[1] == 5 && vals[4] == 2) straightHigh = 5; // wheel A-2-3-4-5
  }
  if (straightHigh != null && flush) return HandValue(HandCategory.straightFlush, [straightHigh], c);
  // Group by count desc then value desc.
  final groups = counts.entries.toList()..sort((a, b) => a.value != b.value ? b.value.compareTo(a.value) : b.key.compareTo(a.key));
  final order = groups.map((e) => e.key).toList();
  if (groups[0].value == 4) return HandValue(HandCategory.quads, order, c);
  if (groups[0].value == 3 && groups[1].value == 2) return HandValue(HandCategory.fullHouse, order, c);
  if (flush) return HandValue(HandCategory.flush, vals, c);
  if (straightHigh != null) return HandValue(HandCategory.straight, [straightHigh], c);
  if (groups[0].value == 3) return HandValue(HandCategory.trips, order, c);
  if (groups[0].value == 2 && groups[1].value == 2) return HandValue(HandCategory.twoPair, order, c);
  if (groups[0].value == 2) return HandValue(HandCategory.pair, order, c);
  return HandValue(HandCategory.highCard, vals, c);
}

/// Best five-card hand from 5, 6 or 7 cards.
HandValue evaluateBest(List<PlayingCard> cards) {
  if (cards.length < 5) throw ArgumentError('Need at least 5 cards');
  if (cards.length == 5) return evaluate5(cards);
  HandValue? best;
  final n = cards.length;
  final pick = <PlayingCard>[];
  void rec(int start) {
    if (pick.length == 5) {
      final v = evaluate5(List.of(pick));
      if (best == null || v.score > best!.score) best = v;
      return;
    }
    for (var i = start; i <= n - (5 - pick.length); i++) {
      pick.add(cards[i]);
      rec(i + 1);
      pick.removeLast();
    }
  }

  rec(0);
  return best!;
}

/// Monte Carlo equity of [hole] + [board] against [opponents] random hands.
/// Returns probability of winning (ties counted fractionally).
double estimateEquity(List<PlayingCard> hole, List<PlayingCard> board, int opponents, GameRng rng, {int trials = 300}) {
  if (opponents <= 0) return 1;
  final known = {...hole, ...board};
  final deck = [
    for (final c in Deck.standard52())
      if (!known.contains(c)) c,
  ];
  var score = 0.0;
  for (var t = 0; t < trials; t++) {
    // Partial shuffle: we need 2*opponents + (5 - board) cards.
    final need = 2 * opponents + (5 - board.length);
    for (var i = 0; i < need; i++) {
      final j = i + rng.nextInt(deck.length - i);
      final tmp = deck[i];
      deck[i] = deck[j];
      deck[j] = tmp;
    }
    var idx = 0;
    final fullBoard = [...board];
    while (fullBoard.length < 5) {
      fullBoard.add(deck[idx++]);
    }
    final mine = evaluateBest([...hole, ...fullBoard]).score;
    var best = true;
    var ties = 1;
    for (var o = 0; o < opponents; o++) {
      final v = evaluateBest([deck[idx], deck[idx + 1], ...fullBoard]).score;
      idx += 2;
      if (v > mine) {
        best = false;
        break;
      }
      if (v == mine) ties++;
    }
    if (best) score += 1 / ties;
  }
  return score / trials;
}

/// Chen-style preflop strength (higher is better, roughly −1..20).
double preflopStrength(PlayingCard a, PlayingCard b) {
  double pts(int v) => v == 14
      ? 10
      : v == 13
      ? 8
      : v == 12
      ? 7
      : v == 11
      ? 6
      : v / 2;
  final hi = a.rank.value >= b.rank.value ? a : b;
  final lo = identical(hi, a) ? b : a;
  var s = pts(hi.rank.value);
  if (a.rank == b.rank) {
    s = (s * 2).clamp(5, 20).toDouble();
    return s;
  }
  if (a.suit == b.suit) s += 2;
  final gap = hi.rank.value - lo.rank.value - 1;
  s -= switch (gap) {
    0 => 0,
    1 => 1,
    2 => 2,
    3 => 4,
    _ => 5,
  };
  if (gap <= 1 && hi.rank.value < 12) s += 1;
  return s;
}

/// Count "outs": unseen cards that would improve [hole]+[board] to a better
/// hand category. A teaching approximation (does not check opponents' hands).
List<PlayingCard> countOuts(List<PlayingCard> hole, List<PlayingCard> board) {
  if (board.length < 3 || board.length > 4) return const [];
  final current = evaluateBest([...hole, ...board]);
  final known = {...hole, ...board};
  final outs = <PlayingCard>[];
  for (final c in Deck.standard52()) {
    if (known.contains(c)) continue;
    final v = evaluateBest([...hole, ...board, c]);
    final boardOnly = board.length + 1 >= 5 ? evaluateBest([...board, c]) : null;
    // Only count cards that improve OUR hand category, not just the board's.
    if (v.category.index > current.category.index && (boardOnly == null || v.category.index > boardOnly.category.index)) {
      outs.add(c);
    }
  }
  return outs;
}
