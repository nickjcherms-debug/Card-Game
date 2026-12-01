// Gin Rummy rules engine (2 players, standard knock rules). Pure Dart.
import '../../core/cards.dart';

int ginValue(PlayingCard c) => c.rank == Rank.ace ? 1 : (c.rank.value >= 10 ? 10 : c.rank.value);

enum MeldType { set, run }

class Meld {
  Meld(this.type, List<PlayingCard> cards) : cards = List.of(cards)..sort((a, b) => a.rank.lowValue.compareTo(b.rank.lowValue));
  final MeldType type;
  final List<PlayingCard> cards;

  int get value => cards.fold(0, (s, c) => s + ginValue(c));

  /// Can [c] be laid off onto this meld?
  bool accepts(PlayingCard c) {
    if (cards.contains(c)) return false;
    if (type == MeldType.set) return cards.length < 4 && c.rank == cards.first.rank;
    if (c.suit != cards.first.suit) return false;
    return c.rank.lowValue == cards.first.rank.lowValue - 1 || c.rank.lowValue == cards.last.rank.lowValue + 1;
  }

  Meld withCard(PlayingCard c) => Meld(type, [...cards, c]);

  @override
  String toString() => cards.join(' ');
}

class MeldArrangement {
  MeldArrangement(this.melds, this.deadwood);
  final List<Meld> melds;
  final List<PlayingCard> deadwood;
  int get deadwoodValue => deadwood.fold(0, (s, c) => s + ginValue(c));
}

/// Every possible meld that can be formed from [hand].
List<Meld> possibleMelds(List<PlayingCard> hand) {
  final melds = <Meld>[];
  // Sets.
  for (final r in Rank.values) {
    final same = hand.where((c) => c.rank == r).toList();
    if (same.length >= 3) {
      melds.add(Meld(MeldType.set, same));
      if (same.length == 4) {
        for (var skip = 0; skip < 4; skip++) {
          melds.add(
            Meld(MeldType.set, [
              for (var i = 0; i < 4; i++)
                if (i != skip) same[i],
            ]),
          );
        }
      }
    }
  }
  // Runs (ace low only).
  for (final s in Suit.values) {
    final vals = hand.where((c) => c.suit == s).map((c) => c.rank.lowValue).toSet();
    for (var start = 1; start <= 11; start++) {
      if (!vals.contains(start)) continue;
      var end = start;
      while (vals.contains(end + 1)) {
        end++;
      }
      for (var e = start + 2; e <= end; e++) {
        melds.add(Meld(MeldType.run, [for (var v = start; v <= e; v++) PlayingCard(v == 1 ? Rank.ace : Rank.values[v - 2], s)]));
      }
    }
  }
  return melds;
}

/// Arrangement with the minimum deadwood (ties: more melds first).
MeldArrangement bestArrangement(List<PlayingCard> hand) {
  final melds = possibleMelds(hand);
  var bestValue = 1 << 30;
  var best = <Meld>[];
  final used = <PlayingCard>{};
  final chosen = <Meld>[];
  final total = hand.fold<int>(0, (s, c) => s + ginValue(c));
  void rec(int i, int meldedValue) {
    final dw = total - meldedValue;
    if (dw < bestValue) {
      bestValue = dw;
      best = List.of(chosen);
    }
    for (var k = i; k < melds.length; k++) {
      final m = melds[k];
      if (m.cards.any(used.contains)) continue;
      used.addAll(m.cards);
      chosen.add(m);
      rec(k + 1, meldedValue + m.value);
      chosen.removeLast();
      used.removeAll(m.cards);
    }
  }

  rec(0, 0);
  final inMelds = {for (final m in best) ...m.cards};
  return MeldArrangement(best, [
    for (final c in hand)
      if (!inMelds.contains(c)) c,
  ]);
}

/// All non-overlapping meld combinations (used for optimal lay-offs).
List<List<Meld>> allArrangements(List<PlayingCard> hand) {
  final melds = possibleMelds(hand);
  final out = <List<Meld>>[];
  final used = <PlayingCard>{};
  final chosen = <Meld>[];
  void rec(int i) {
    out.add(List.of(chosen));
    for (var k = i; k < melds.length; k++) {
      final m = melds[k];
      if (m.cards.any(used.contains)) continue;
      used.addAll(m.cards);
      chosen.add(m);
      rec(k + 1);
      chosen.removeLast();
      used.removeAll(m.cards);
    }
  }

  rec(0);
  return out;
}

class LayoffResult {
  LayoffResult(this.ownMelds, this.laidOff, this.deadwood, this.knockerMelds);
  final List<Meld> ownMelds;
  final List<PlayingCard> laidOff;
  final List<PlayingCard> deadwood;
  final List<Meld> knockerMelds; // after lay-offs
  int get deadwoodValue => deadwood.fold(0, (s, c) => s + ginValue(c));
}

/// Defender's best combination of own melds and lay-offs onto [knockerMelds].
LayoffResult bestLayoff(List<PlayingCard> defender, List<Meld> knockerMelds, {bool allowLayoff = true}) {
  LayoffResult? best;
  for (final arr in allArrangements(defender)) {
    final inMelds = {for (final m in arr) ...m.cards};
    var remaining = [
      for (final c in defender)
        if (!inMelds.contains(c)) c,
    ];
    var km = List.of(knockerMelds);
    final laid = <PlayingCard>[];
    if (allowLayoff) {
      var changed = true;
      while (changed) {
        changed = false;
        for (final c in List.of(remaining)) {
          for (var i = 0; i < km.length; i++) {
            if (km[i].accepts(c)) {
              km[i] = km[i].withCard(c);
              remaining.remove(c);
              laid.add(c);
              changed = true;
              break;
            }
          }
        }
      }
    }
    final r = LayoffResult(arr, laid, remaining, km);
    if (best == null || r.deadwoodValue < best.deadwoodValue) best = r;
  }
  return best!;
}

enum GinPhase { upcardOffer, draw, discard, handOver, gameOver }

class GinRules {
  const GinRules({
    this.targetScore = 100,
    this.knockLimit = 10,
    this.ginBonus = 25,
    this.undercutBonus = 25,
    this.gameBonus = 100,
    this.boxBonus = 25,
  });
  final int targetScore;
  final int knockLimit;
  final int ginBonus;
  final int undercutBonus;
  final int gameBonus;
  final int boxBonus;

  String describe() =>
      'Knock with $knockLimit or less deadwood · Gin bonus $ginBonus · Undercut bonus $undercutBonus · '
      'Game to $targetScore (+$gameBonus game bonus, +$boxBonus per hand won) · Hand is void if the stock runs down to 2 cards';
}

class GinHandResult {
  GinHandResult({
    required this.knocker,
    required this.winner,
    required this.points,
    required this.gin,
    required this.undercut,
    required this.knockerArrangement,
    required this.defenderLayoff,
    this.voided = false,
  });
  final int knocker;
  final int? winner;
  final int points;
  final bool gin;
  final bool undercut;
  final bool voided;
  final MeldArrangement knockerArrangement;
  final LayoffResult? defenderLayoff;

  String summary(List<String> names) {
    if (voided) return 'The stock ran out — this hand is a draw and does not score.';
    final w = names[winner!];
    if (gin) return '${names[knocker]} went GIN! $w scores $points.';
    if (undercut) return 'Undercut! ${names[1 - knocker]} had as little deadwood as the knocker and scores $points.';
    return '${names[knocker]} knocked and scores $points.';
  }
}

class GinEngine {
  GinEngine({this.rules = const GinRules(), GameRng? rng, this.names = const ['You', 'Computer']}) : rng = rng ?? GameRng();

  final GinRules rules;
  final GameRng rng;
  final List<String> names;

  GinPhase phase = GinPhase.handOver;
  int dealer = 1;
  late List<List<PlayingCard>> hands;
  late Deck stock;
  final List<PlayingCard> discardPile = [];
  int current = 0;
  PlayingCard? drawnFromDiscard;
  int _upcardPasses = 0;
  final List<int> scores = [0, 0];
  final List<int> handsWon = [0, 0];
  GinHandResult? lastResult;
  int handNumber = 0;

  /// Publicly visible information: cards each player picked up from the discard pile.
  final List<Set<PlayingCard>> pickedFromDiscard = [{}, {}];

  /// Cards each player discarded this hand (public).
  final List<List<PlayingCard>> discardsBy = [[], []];

  int get opponentOf => 1 - current;
  PlayingCard? get topDiscard => discardPile.isEmpty ? null : discardPile.last;

  void startHand({List<PlayingCard>? stacked}) {
    dealer = 1 - dealer;
    stock = stacked != null ? Deck(List.of(stacked.reversed)) : Deck.standard(rng: rng);
    hands = [[], []];
    // Non-dealer receives first.
    final nonDealer = 1 - dealer;
    for (var i = 0; i < 10; i++) {
      hands[nonDealer].add(stock.draw());
      hands[dealer].add(stock.draw());
    }
    discardPile
      ..clear()
      ..add(stock.draw());
    for (final s in pickedFromDiscard) {
      s.clear();
    }
    for (final d in discardsBy) {
      d.clear();
    }
    current = nonDealer;
    _upcardPasses = 0;
    drawnFromDiscard = null;
    lastResult = null;
    phase = GinPhase.upcardOffer;
  }

  /// First upcard: non-dealer, then dealer, may take it. If both pass, the
  /// non-dealer draws from the stock.
  void takeUpcard() {
    if (phase != GinPhase.upcardOffer) throw StateError('No upcard offer');
    final c = discardPile.removeLast();
    hands[current].add(c);
    pickedFromDiscard[current].add(c);
    drawnFromDiscard = c;
    phase = GinPhase.discard;
  }

  void passUpcard() {
    if (phase != GinPhase.upcardOffer) throw StateError('No upcard offer');
    _upcardPasses++;
    if (_upcardPasses == 1) {
      current = dealer;
    } else {
      current = 1 - dealer;
      phase = GinPhase.draw;
      drawFromStock();
    }
  }

  void drawFromStock() {
    if (phase != GinPhase.draw) throw StateError('Not drawing now');
    hands[current].add(stock.draw());
    drawnFromDiscard = null;
    phase = GinPhase.discard;
  }

  void drawFromDiscard() {
    if (phase != GinPhase.draw || discardPile.isEmpty) throw StateError('Cannot take discard');
    final c = discardPile.removeLast();
    hands[current].add(c);
    pickedFromDiscard[current].add(c);
    drawnFromDiscard = c;
    phase = GinPhase.discard;
  }

  /// A card just taken from the discard pile may not be discarded on the same turn.
  bool canDiscard(PlayingCard c) => phase == GinPhase.discard && hands[current].contains(c) && c != drawnFromDiscard;

  /// Deadwood the current player would have after discarding [c].
  int deadwoodAfterDiscard(PlayingCard c) {
    final rest = List.of(hands[current])..remove(c);
    return bestArrangement(rest).deadwoodValue;
  }

  bool canKnockWith(PlayingCard c) => canDiscard(c) && deadwoodAfterDiscard(c) <= rules.knockLimit;

  void discard(PlayingCard c) {
    if (!canDiscard(c)) throw StateError('Cannot discard $c');
    hands[current].remove(c);
    discardPile.add(c);
    discardsBy[current].add(c);
    drawnFromDiscard = null;
    if (stock.length <= 2) {
      // Stock exhausted without a knock: the hand is void.
      lastResult = GinHandResult(
        knocker: current,
        winner: null,
        points: 0,
        gin: false,
        undercut: false,
        voided: true,
        knockerArrangement: bestArrangement(hands[current]),
        defenderLayoff: null,
      );
      handNumber++;
      phase = GinPhase.handOver;
      return;
    }
    current = 1 - current;
    phase = GinPhase.draw;
  }

  /// Discard [c] face down and knock (or go gin when deadwood is 0).
  GinHandResult knock(PlayingCard c) {
    if (!canKnockWith(c)) throw StateError('Cannot knock with $c');
    hands[current].remove(c);
    discardPile.add(c);
    final knocker = current;
    final defender = 1 - current;
    final arr = bestArrangement(hands[knocker]);
    final gin = arr.deadwoodValue == 0;
    final lay = bestLayoff(hands[defender], arr.melds, allowLayoff: !gin);
    int winner;
    int points;
    var undercut = false;
    if (gin) {
      winner = knocker;
      points = rules.ginBonus + lay.deadwoodValue;
    } else if (lay.deadwoodValue <= arr.deadwoodValue) {
      winner = defender;
      undercut = true;
      points = rules.undercutBonus + (arr.deadwoodValue - lay.deadwoodValue);
    } else {
      winner = knocker;
      points = lay.deadwoodValue - arr.deadwoodValue;
    }
    scores[winner] += points;
    handsWon[winner]++;
    handNumber++;
    final r = GinHandResult(
      knocker: knocker,
      winner: winner,
      points: points,
      gin: gin,
      undercut: undercut,
      knockerArrangement: arr,
      defenderLayoff: lay,
    );
    lastResult = r;
    phase = scores.any((s) => s >= rules.targetScore) ? GinPhase.gameOver : GinPhase.handOver;
    return r;
  }

  int? get gameWinner => phase == GinPhase.gameOver ? (scores[0] >= scores[1] ? 0 : 1) : null;

  /// Final totals including game bonus and box (line) bonuses.
  List<int> finalTotals() {
    final t = [for (var i = 0; i < 2; i++) scores[i] + handsWon[i] * rules.boxBonus];
    final w = gameWinner;
    if (w != null) t[w] += rules.gameBonus;
    return t;
  }

  String describeForPlayer(int p) {
    final arr = bestArrangement(hands[p]);
    final b = StringBuffer('Gin Rummy. Rules: ${rules.describe()}.\n');
    b.writeln('Scores: ${names[0]} ${scores[0]}, ${names[1]} ${scores[1]}. Phase: ${phase.name}. ${names[current]} to act.');
    b.writeln('${names[p]}\'s hand: ${sortForDisplay(hands[p], aceLow: true).join(' ')}.');
    b.writeln(
      'Best melds: ${arr.melds.isEmpty ? 'none' : arr.melds.join(' | ')}. Deadwood: ${arr.deadwood.join(' ')} = ${arr.deadwoodValue}.',
    );
    b.writeln('Top of discard pile: ${topDiscard ?? 'empty'}. Stock: ${stock.length} cards.');
    b.writeln('Opponent has picked up from the discard pile: ${pickedFromDiscard[1 - p].join(' ')}.');
    return b.toString();
  }
}
