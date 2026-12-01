// Core playing-card model. Pure Dart: no Flutter imports, so every rules
// engine built on it can be tested with the plain Dart VM.
import 'dart:math';

enum Suit {
  clubs('♣', 'Clubs', 'C', false),
  diamonds('♦', 'Diamonds', 'D', true),
  hearts('♥', 'Hearts', 'H', true),
  spades('♠', 'Spades', 'S', false);

  const Suit(this.symbol, this.label, this.code, this.isRed);
  final String symbol;
  final String label;
  final String code;
  final bool isRed;

  String get singular => label.substring(0, label.length - 1);
}

enum Rank {
  two(2, '2', 'Two'),
  three(3, '3', 'Three'),
  four(4, '4', 'Four'),
  five(5, '5', 'Five'),
  six(6, '6', 'Six'),
  seven(7, '7', 'Seven'),
  eight(8, '8', 'Eight'),
  nine(9, '9', 'Nine'),
  ten(10, '10', 'Ten'),
  jack(11, 'J', 'Jack'),
  queen(12, 'Q', 'Queen'),
  king(13, 'K', 'King'),
  ace(14, 'A', 'Ace');

  const Rank(this.value, this.label, this.name2);

  /// Ace-high ordering value (2..14).
  final int value;
  final String label;
  final String name2;

  /// Ordering value with ace low (A=1 .. K=13); used by rummy games.
  int get lowValue => this == Rank.ace ? 1 : value;

  bool get isFace => this == jack || this == queen || this == king;
}

class PlayingCard implements Comparable<PlayingCard> {
  const PlayingCard(this.rank, this.suit);

  final Rank rank;
  final Suit suit;

  /// Parses codes such as "AS", "10H", "TD", "2c".
  factory PlayingCard.parse(String code) {
    final c = code.trim().toUpperCase();
    final suitCode = c.substring(c.length - 1);
    var rankCode = c.substring(0, c.length - 1);
    if (rankCode == 'T') rankCode = '10';
    final rank = Rank.values.firstWhere((r) => r.label == rankCode, orElse: () => throw FormatException('Bad rank in $code'));
    final suit = Suit.values.firstWhere((s) => s.code == suitCode, orElse: () => throw FormatException('Bad suit in $code'));
    return PlayingCard(rank, suit);
  }

  static List<PlayingCard> parseList(String codes) =>
      codes.split(RegExp(r'[\s,]+')).where((s) => s.isNotEmpty).map(PlayingCard.parse).toList();

  /// Unique index 0..51 (suit-major).
  int get index => suit.index * 13 + (rank.value - 2);

  static PlayingCard fromIndex(int i) => PlayingCard(Rank.values[i % 13], Suit.values[i ~/ 13]);

  String get code => '${rank.label}${suit.code}';
  String get short => '${rank.label}${suit.symbol}';
  String get spoken => '${rank.name2} of ${suit.label}';

  @override
  bool operator ==(Object other) => other is PlayingCard && other.rank == rank && other.suit == suit;

  @override
  int get hashCode => index;

  /// Default sort: by suit, then rank ascending.
  @override
  int compareTo(PlayingCard other) => suit != other.suit ? suit.index.compareTo(other.suit.index) : rank.value.compareTo(other.rank.value);

  @override
  String toString() => short;
}

/// Seedable random source so whole games can be reproduced in tests.
class GameRng {
  GameRng([int? seed]) : seed = seed ?? DateTime.now().microsecondsSinceEpoch & 0x7fffffff {
    _r = Random(this.seed);
  }
  final int seed;
  late final Random _r;

  int nextInt(int max) => _r.nextInt(max);
  double nextDouble() => _r.nextDouble();
  bool chance(double p) => _r.nextDouble() < p;
  T pick<T>(List<T> items) => items[_r.nextInt(items.length)];

  /// Fisher–Yates shuffle in place.
  void shuffle<T>(List<T> list) {
    for (var i = list.length - 1; i > 0; i--) {
      final j = _r.nextInt(i + 1);
      final t = list[i];
      list[i] = list[j];
      list[j] = t;
    }
  }
}

class Deck {
  Deck(this.cards);

  final List<PlayingCard> cards;

  static List<PlayingCard> standard52() => [
    for (final s in Suit.values)
      for (final r in Rank.values) PlayingCard(r, s),
  ];

  factory Deck.standard({GameRng? rng}) {
    final d = Deck(standard52());
    if (rng != null) d.shuffle(rng);
    return d;
  }

  /// A multi-deck shoe (e.g. 6 decks for blackjack).
  factory Deck.shoe(int decks, {GameRng? rng}) {
    final d = Deck([for (var i = 0; i < decks; i++) ...standard52()]);
    if (rng != null) d.shuffle(rng);
    return d;
  }

  int get length => cards.length;
  bool get isEmpty => cards.isEmpty;

  void shuffle(GameRng rng) => rng.shuffle(cards);

  PlayingCard draw() {
    if (cards.isEmpty) throw StateError('Deck is empty');
    return cards.removeLast();
  }

  List<PlayingCard> drawMany(int n) => [for (var i = 0; i < n; i++) draw()];

  /// Deals [count] cards to each of [players] hands, one at a time, round robin.
  List<List<PlayingCard>> deal(int players, int count) {
    final hands = [for (var i = 0; i < players; i++) <PlayingCard>[]];
    for (var c = 0; c < count; c++) {
      for (var p = 0; p < players; p++) {
        hands[p].add(draw());
      }
    }
    return hands;
  }
}

/// Sort a hand for display: grouped by suit (alternating colours), high to low.
List<PlayingCard> sortForDisplay(Iterable<PlayingCard> hand, {List<Suit>? suitOrder, bool aceLow = false}) {
  final order = suitOrder ?? const [Suit.spades, Suit.hearts, Suit.clubs, Suit.diamonds];
  final list = hand.toList();
  list.sort((a, b) {
    final s = order.indexOf(a.suit).compareTo(order.indexOf(b.suit));
    if (s != 0) return s;
    final av = aceLow ? a.rank.lowValue : a.rank.value;
    final bv = aceLow ? b.rank.lowValue : b.rank.value;
    return bv.compareTo(av);
  });
  return list;
}
