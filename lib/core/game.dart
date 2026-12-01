// Shared game abstractions used by every game module ("plugin").
import 'cards.dart';

enum Difficulty {
  beginner('Beginner', 'Predictable, makes teaching-friendly choices'),
  intermediate('Intermediate', 'Sensible, game-specific strategy'),
  advanced('Advanced', 'Strong play using probability and card tracking');

  const Difficulty(this.label, this.blurb);
  final String label;
  final String blurb;
}

enum GameCategory {
  casino('Casino-Style'),
  trickTaking('Trick-Taking'),
  family('Classic & Family'),
  solitaire('Solitaire'),
  rummy('Rummy');

  const GameCategory(this.label);
  final String label;
}

/// Development status shown honestly in the library.
enum GameStatus {
  playable('Playable'),
  planned('Coming later');

  const GameStatus(this.label);
  final String label;
}

/// Metadata every game module provides to the library/catalog.
class GameInfo {
  const GameInfo({
    required this.id,
    required this.name,
    required this.category,
    required this.minPlayers,
    required this.maxPlayers,
    required this.tagline,
    required this.objective,
    required this.deck,
    required this.status,
    this.skills = const [],
    this.familyFriendly = true,
    this.ageNote,
  });

  final String id;
  final String name;
  final GameCategory category;
  final int minPlayers;
  final int maxPlayers;
  final String tagline;
  final String objective;
  final String deck;
  final GameStatus status;
  final List<String> skills;
  final bool familyFriendly;
  final String? ageNote;

  bool get isPlayable => status == GameStatus.playable;

  String get playersLabel => minPlayers == maxPlayers ? '$minPlayers players' : '$minPlayers–$maxPlayers players';
}

/// Common shape of a turn-based rules engine. Concrete engines expose richer,
/// game-specific APIs; this interface lets shared tooling (simulations, the
/// tutor) query any game uniformly.
abstract class TurnBasedEngine<A> {
  int get playerCount;
  int get currentPlayer;
  bool get isGameOver;
  List<A> legalActions();
  void apply(A action);

  /// A plain-text summary of everything [player] is allowed to see. Used to
  /// ground the optional AI tutor without leaking hidden information.
  String describeForPlayer(int player);
}

/// A completed trick for trick-taking games.
class Trick {
  Trick(this.leader);
  final int leader;
  final List<({int player, PlayingCard card})> plays = [];

  Suit? get ledSuit => plays.isEmpty ? null : plays.first.card.suit;
  bool get isEmpty => plays.isEmpty;
  int get length => plays.length;
  List<PlayingCard> get cards => [for (final p in plays) p.card];

  void add(int player, PlayingCard card) => plays.add((player: player, card: card));

  /// Winner = highest trump if any trump played, else highest card of led suit.
  /// [rankOf] allows games with special ranking (e.g. Euchre bowers) later.
  int winner({Suit? trump, int Function(PlayingCard)? rankOf}) {
    final rank = rankOf ?? (PlayingCard c) => c.rank.value;
    final anyTrump = trump != null && plays.any((p) => p.card.suit == trump);
    final winningSuit = anyTrump ? trump : ledSuit!;
    ({int player, PlayingCard card})? best;
    for (final p in plays) {
      if (p.card.suit != winningSuit) continue;
      if (best == null || rank(p.card) > rank(best.card)) best = p;
    }
    return best!.player;
  }

  PlayingCard? cardOf(int player) {
    for (final p in plays) {
      if (p.player == player) return p.card;
    }
    return null;
  }
}

/// Cards of [hand] that follow [led] suit, or the whole hand if void.
List<PlayingCard> followSuitOptions(List<PlayingCard> hand, Suit? led) {
  if (led == null) return List.of(hand);
  final same = hand.where((c) => c.suit == led).toList();
  return same.isEmpty ? List.of(hand) : same;
}

/// Tracks publicly-observable information during trick-taking games: which
/// cards have been played and which players have shown out of a suit.
class CardTracker {
  CardTracker(this.players);
  final int players;
  final Set<PlayingCard> played = {};
  late final List<Set<Suit>> voids = [for (var i = 0; i < players; i++) <Suit>{}];

  void observe(Trick trick, int player, PlayingCard card) {
    final led = trick.ledSuit;
    if (led != null && trick.length > 0 && card.suit != led) voids[player].add(led);
    played.add(card);
  }

  int remainingInSuit(Suit s, List<PlayingCard> myHand) =>
      13 - played.where((c) => c.suit == s).length - myHand.where((c) => c.suit == s).length;

  /// Highest unplayed rank of [s] not in [myHand] (i.e. held by someone else).
  Rank? highestOutstanding(Suit s, List<PlayingCard> myHand) {
    for (final r in Rank.values.reversed) {
      final c = PlayingCard(r, s);
      if (!played.contains(c) && !myHand.contains(c)) return r;
    }
    return null;
  }

  void reset() {
    played.clear();
    for (final v in voids) {
      v.clear();
    }
  }
}
