// Spades rules engine: 4 players in two partnerships (0 & 2 vs 1 & 3),
// spades always trump, bidding with nil. Pure Dart.
import '../../core/cards.dart';
import '../../core/game.dart';

class SpadesRules {
  const SpadesRules({this.winScore = 500, this.loseScore = -200, this.bagPenalty = true, this.allowNil = true, this.nilValue = 100});

  final int winScore;

  /// A team at or below this score loses (mercy rule). Use a very low value to disable.
  final int loseScore;

  /// Every 10 overtricks ("bags") costs 100 points.
  final bool bagPenalty;
  final bool allowNil;
  final int nilValue;

  String describe() => [
    'Partnerships: You & North vs West & East',
    'Spades are always trump and cannot be led until broken',
    'Game to $winScore${loseScore > -10000 ? ', a team at $loseScore loses' : ''}',
    if (bagPenalty) '10 bags = −100',
    if (allowNil) 'Nil bid: +$nilValue / −$nilValue',
  ].join(' · ');
}

enum SpadesPhase { bidding, playing, handOver, gameOver }

int teamOf(int player) => player % 2;

class SpadesHandScore {
  SpadesHandScore(this.points, this.bagsAdded, this.notes);
  final List<int> points; // per team
  final List<int> bagsAdded;
  final List<String> notes;
}

class SpadesEngine implements TurnBasedEngine<PlayingCard> {
  SpadesEngine({this.rules = const SpadesRules(), GameRng? rng, this.names = const ['You', 'West', 'North', 'East']})
    : rng = rng ?? GameRng();

  final SpadesRules rules;
  final GameRng rng;
  final List<String> names;

  @override
  int get playerCount => 4;

  SpadesPhase phase = SpadesPhase.bidding;
  int dealer = 3;
  late List<List<PlayingCard>> hands;
  List<int?> bids = [null, null, null, null];
  List<int> tricksWon = [0, 0, 0, 0];
  final List<int> teamScores = [0, 0];
  final List<int> teamBags = [0, 0];
  Trick? trick;
  Trick? lastTrick;
  int trickNumber = 0;
  bool spadesBroken = false;
  int _current = 0;
  SpadesHandScore? lastHandScore;
  final CardTracker tracker = CardTracker(4);
  int handNumber = 0;

  @override
  int get currentPlayer => _current;

  @override
  bool get isGameOver => phase == SpadesPhase.gameOver;

  void startHand({List<List<PlayingCard>>? presetHands}) {
    dealer = (dealer + 1) % 4;
    final deck = Deck.standard(rng: rng);
    hands = presetHands?.map((h) => List.of(h)).toList() ?? deck.deal(4, 13);
    for (final h in hands) {
      h.sort();
    }
    bids = [null, null, null, null];
    tricksWon = [0, 0, 0, 0];
    trick = null;
    lastTrick = null;
    trickNumber = 0;
    spadesBroken = false;
    lastHandScore = null;
    tracker.reset();
    phase = SpadesPhase.bidding;
    _current = (dealer + 1) % 4;
  }

  List<int> legalBids() {
    if (phase != SpadesPhase.bidding) return const [];
    return [if (rules.allowNil) 0, for (var b = 1; b <= 13; b++) b];
  }

  void bid(int player, int amount) {
    if (phase != SpadesPhase.bidding || player != _current) throw StateError('Not ${names[player]}\'s bid');
    if (!legalBids().contains(amount)) throw ArgumentError('Illegal bid');
    bids[player] = amount;
    _current = (player + 1) % 4;
    if (bids.every((b) => b != null)) {
      phase = SpadesPhase.playing;
      _current = (dealer + 1) % 4;
      trick = Trick(_current);
    }
  }

  int teamBid(int team) => [team, team + 2].fold(0, (s, p) => s + (bids[p] ?? 0));
  int teamTricks(int team) => tricksWon[team] + tricksWon[team + 2];

  @override
  List<PlayingCard> legalActions() => legalFor(_current);

  List<PlayingCard> legalFor(int player) {
    if (phase != SpadesPhase.playing || player != _current) return const [];
    final hand = hands[player];
    final t = trick!;
    if (t.isEmpty) {
      if (!spadesBroken) {
        final nonSpades = hand.where((c) => c.suit != Suit.spades).toList();
        if (nonSpades.isNotEmpty) return nonSpades;
      }
      return List.of(hand);
    }
    return followSuitOptions(hand, t.ledSuit);
  }

  @override
  void apply(PlayingCard card) => play(_current, card);

  bool play(int player, PlayingCard card) {
    if (!legalFor(player).contains(card)) throw StateError('${names[player]} cannot play $card');
    final t = trick!;
    tracker.observe(t, player, card);
    hands[player].remove(card);
    t.add(player, card);
    if (card.suit == Suit.spades) spadesBroken = true;
    if (t.length < 4) {
      _current = (player + 1) % 4;
      return false;
    }
    final w = t.winner(trump: Suit.spades);
    tricksWon[w]++;
    lastTrick = t;
    trickNumber++;
    _current = w;
    if (trickNumber == 13) {
      _scoreHand();
    } else {
      trick = Trick(w);
    }
    return true;
  }

  /// Scores a finished hand (also used by simulations).
  SpadesHandScore computeHandScore() {
    final pts = [0, 0];
    final bags = [0, 0];
    final notes = <String>[];
    for (var team = 0; team < 2; team++) {
      final members = [team, team + 2];
      var contract = 0;
      var contractTricks = 0;
      for (final p in members) {
        if (bids[p] == 0) {
          if (tricksWon[p] == 0) {
            pts[team] += rules.nilValue;
            notes.add('${names[p]} made nil (+${rules.nilValue})');
          } else {
            pts[team] -= rules.nilValue;
            bags[team] += tricksWon[p];
            notes.add('${names[p]} failed nil (−${rules.nilValue})');
          }
        } else {
          contract += bids[p]!;
          contractTricks += tricksWon[p];
        }
      }
      if (contract > 0) {
        if (contractTricks >= contract) {
          final over = contractTricks - contract;
          pts[team] += contract * 10 + over;
          bags[team] += over;
          notes.add('${team == 0 ? 'Your team' : 'Opponents'} made $contract with $contractTricks (+${contract * 10 + over})');
        } else {
          pts[team] -= contract * 10;
          notes.add('${team == 0 ? 'Your team' : 'Opponents'} were set: bid $contract, took $contractTricks (−${contract * 10})');
        }
      }
    }
    return SpadesHandScore(pts, bags, notes);
  }

  void _scoreHand() {
    final s = computeHandScore();
    for (var team = 0; team < 2; team++) {
      teamScores[team] += s.points[team];
      teamBags[team] += s.bagsAdded[team];
      if (rules.bagPenalty) {
        while (teamBags[team] >= 10) {
          teamBags[team] -= 10;
          teamScores[team] -= 100;
          s.notes.add('${team == 0 ? 'Your team' : 'Opponents'} reached 10 bags (−100)');
        }
      }
    }
    lastHandScore = s;
    handNumber++;
    final someoneWon = teamScores.any((x) => x >= rules.winScore) && teamScores[0] != teamScores[1];
    final someoneLost = teamScores.any((x) => x <= rules.loseScore);
    phase = (someoneWon || someoneLost) ? SpadesPhase.gameOver : SpadesPhase.handOver;
  }

  /// Winning team index, or null if not over.
  int? get winningTeam {
    if (phase != SpadesPhase.gameOver) return null;
    if (teamScores.any((x) => x <= rules.loseScore)) {
      return teamScores[0] <= rules.loseScore ? 1 : 0;
    }
    return teamScores[0] > teamScores[1] ? 0 : 1;
  }

  SpadesEngine simulationCopy(List<List<PlayingCard>> sampled) {
    final e = SpadesEngine(rules: rules, rng: GameRng(rng.nextInt(1 << 30)), names: names);
    e.hands = [for (final h in sampled) List.of(h)];
    e.phase = phase;
    e.dealer = dealer;
    e.bids = List.of(bids);
    e.tricksWon = List.of(tricksWon);
    e.teamScores[0] = teamScores[0];
    e.teamScores[1] = teamScores[1];
    e.teamBags[0] = teamBags[0];
    e.teamBags[1] = teamBags[1];
    final t = Trick(trick!.leader);
    for (final p in trick!.plays) {
      t.add(p.player, p.card);
    }
    e.trick = t;
    e.trickNumber = trickNumber;
    e.spadesBroken = spadesBroken;
    e._current = _current;
    e.tracker.played.addAll(tracker.played);
    for (var i = 0; i < 4; i++) {
      e.tracker.voids[i].addAll(tracker.voids[i]);
    }
    return e;
  }

  @override
  String describeForPlayer(int player) {
    final b = StringBuffer('Spades. Rules: ${rules.describe()}.\n');
    b.writeln(
      'Phase: ${phase.name}. Scores: your team ${teamScores[0]} (bags ${teamBags[0]}), opponents ${teamScores[1]} (bags ${teamBags[1]}).',
    );
    b.writeln(
      'Bids: ${[for (var i = 0; i < 4; i++) '${names[i]} ${bids[i] == null ? '-' : (bids[i] == 0 ? 'nil' : bids[i])}'].join(', ')}.',
    );
    b.writeln('Tricks won: ${[for (var i = 0; i < 4; i++) '${names[i]} ${tricksWon[i]}'].join(', ')}.');
    b.writeln('${names[player]}\'s hand: ${sortForDisplay(hands[player]).join(' ')}.');
    if (trick != null && !trick!.isEmpty) {
      b.writeln('Current trick: ${trick!.plays.map((p) => '${names[p.player]} ${p.card}').join(', ')}.');
    }
    b.writeln('Spades broken: $spadesBroken.');
    if (player == _current && phase == SpadesPhase.playing) b.writeln('Legal plays: ${legalFor(player).join(' ')}.');
    return b.toString();
  }
}
