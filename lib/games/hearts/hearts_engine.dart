// Hearts rules engine (4 players, standard rules). Pure Dart.
import '../../core/cards.dart';
import '../../core/game.dart';

enum PassDirection {
  left('Left', 1),
  right('Right', 3),
  across('Across', 2),
  hold('No pass', 0);

  const PassDirection(this.label, this.offset);
  final String label;
  final int offset;
}

enum MoonScoring {
  addToOthers('Others +26'),
  chooseBest('Shooter chooses −26 or others +26');

  const MoonScoring(this.label);
  final String label;
}

class HeartsRules {
  const HeartsRules({
    this.endScore = 100,
    this.moon = MoonScoring.addToOthers,
    this.noPointsOnFirstTrick = true,
    this.queenBreaksHearts = false,
    this.passing = true,
  });

  final int endScore;
  final MoonScoring moon;

  /// Hearts and the Q♠ may not be played on the first trick unless the
  /// player has nothing else.
  final bool noPointsOnFirstTrick;

  /// Optional house rule: playing the Q♠ also breaks hearts.
  final bool queenBreaksHearts;
  final bool passing;

  String describe() => [
    'Game ends at $endScore points (lowest score wins)',
    'Shooting the moon: ${moon.label}',
    if (noPointsOnFirstTrick) 'No points on the first trick',
    if (queenBreaksHearts) 'Queen of Spades breaks hearts (house rule)',
    passing ? 'Pass 3 cards: left, right, across, hold' : 'No passing',
  ].join(' · ');
}

enum HeartsPhase { passing, playing, handOver, gameOver }

final PlayingCard queenOfSpades = const PlayingCard(Rank.queen, Suit.spades);
final PlayingCard twoOfClubs = const PlayingCard(Rank.two, Suit.clubs);

int heartsPoints(PlayingCard c) => c.suit == Suit.hearts ? 1 : (c == queenOfSpades ? 13 : 0);

class HeartsEngine implements TurnBasedEngine<PlayingCard> {
  HeartsEngine({this.rules = const HeartsRules(), GameRng? rng, this.names = const ['You', 'West', 'North', 'East']})
    : rng = rng ?? GameRng();

  final HeartsRules rules;
  final GameRng rng;
  final List<String> names;

  @override
  int get playerCount => 4;

  HeartsPhase phase = HeartsPhase.passing;
  int handNumber = 0;
  late List<List<PlayingCard>> hands;
  final List<int> scores = [0, 0, 0, 0];
  List<int> handPoints = [0, 0, 0, 0];
  final List<List<PlayingCard>> taken = [[], [], [], []];
  List<List<PlayingCard>?> passSelections = [null, null, null, null];
  List<List<PlayingCard>> received = [[], [], [], []];
  Trick? trick;
  Trick? lastTrick;
  int trickNumber = 0;
  bool heartsBroken = false;
  int _current = 0;
  int? moonShooter;
  final CardTracker tracker = CardTracker(4);
  final List<List<int>> history = []; // per-hand points

  PassDirection get passDirection {
    if (!rules.passing) return PassDirection.hold;
    return PassDirection.values[handNumber % 4];
  }

  @override
  int get currentPlayer => _current;

  @override
  bool get isGameOver => phase == HeartsPhase.gameOver;

  /// Starts the next hand: shuffle, deal 13 each.
  void startHand({List<List<PlayingCard>>? presetHands}) {
    final deck = Deck.standard(rng: rng);
    hands = presetHands?.map((h) => List.of(h)).toList() ?? deck.deal(4, 13);
    for (final h in hands) {
      h.sort();
    }
    for (final t in taken) {
      t.clear();
    }
    handPoints = [0, 0, 0, 0];
    passSelections = [null, null, null, null];
    received = [[], [], [], []];
    trick = null;
    lastTrick = null;
    trickNumber = 0;
    heartsBroken = false;
    moonShooter = null;
    tracker.reset();
    if (passDirection == PassDirection.hold) {
      _beginPlay();
    } else {
      phase = HeartsPhase.passing;
    }
  }

  /// Player selects 3 cards to pass. When all four have chosen, cards move.
  void selectPass(int player, List<PlayingCard> cards) {
    if (phase != HeartsPhase.passing) throw StateError('Not passing now');
    if (cards.length != 3 || cards.toSet().length != 3) throw ArgumentError('Pass exactly 3 different cards');
    if (!cards.every(hands[player].contains)) throw ArgumentError('Card not in hand');
    passSelections[player] = List.of(cards);
    if (passSelections.every((s) => s != null)) _executePass();
  }

  bool get allPassesChosen => passSelections.every((s) => s != null);

  void _executePass() {
    final off = passDirection.offset;
    for (var p = 0; p < 4; p++) {
      hands[p].removeWhere(passSelections[p]!.contains);
    }
    for (var p = 0; p < 4; p++) {
      final to = (p + off) % 4;
      hands[to].addAll(passSelections[p]!);
      received[to] = List.of(passSelections[p]!);
    }
    for (final h in hands) {
      h.sort();
    }
    _beginPlay();
  }

  void _beginPlay() {
    phase = HeartsPhase.playing;
    _current = hands.indexWhere((h) => h.contains(twoOfClubs));
    trick = Trick(_current);
  }

  bool _onlyPointCards(List<PlayingCard> h) => h.every((c) => heartsPoints(c) > 0);

  @override
  List<PlayingCard> legalActions() => legalFor(_current);

  List<PlayingCard> legalFor(int player) {
    if (phase != HeartsPhase.playing || player != _current) return const [];
    final hand = hands[player];
    final t = trick!;
    if (t.isEmpty) {
      if (trickNumber == 0) return [twoOfClubs];
      if (!heartsBroken) {
        final nonHearts = hand.where((c) => c.suit != Suit.hearts).toList();
        if (nonHearts.isNotEmpty) return nonHearts;
      }
      return List.of(hand);
    }
    var opts = followSuitOptions(hand, t.ledSuit);
    if (trickNumber == 0 && rules.noPointsOnFirstTrick && opts.first.suit != t.ledSuit) {
      // Void in clubs on trick one: avoid points if possible.
      final safe = opts.where((c) => heartsPoints(c) == 0).toList();
      if (safe.isNotEmpty) {
        opts = safe;
      } else if (_onlyPointCards(hand)) {
        // Only hearts and possibly Q♠: standard rule allows a heart; prefer not Q♠.
        final hearts = opts.where((c) => c.suit == Suit.hearts).toList();
        if (hearts.isNotEmpty) opts = hearts;
      }
    }
    return opts;
  }

  @override
  void apply(PlayingCard card) => play(_current, card);

  /// Plays [card] for [player]. Returns true if this completed a trick.
  bool play(int player, PlayingCard card) {
    if (!legalFor(player).contains(card)) {
      throw StateError('${names[player]} cannot play $card now');
    }
    final t = trick!;
    tracker.observe(t, player, card);
    hands[player].remove(card);
    t.add(player, card);
    if (card.suit == Suit.hearts) heartsBroken = true;
    if (rules.queenBreaksHearts && card == queenOfSpades) heartsBroken = true;
    if (t.length < 4) {
      _current = (player + 1) % 4;
      return false;
    }
    final w = t.winner();
    taken[w].addAll(t.cards);
    handPoints[w] += t.cards.fold(0, (s, c) => s + heartsPoints(c));
    lastTrick = t;
    trickNumber++;
    _current = w;
    if (trickNumber == 13) {
      _endHand();
    } else {
      trick = Trick(w);
    }
    return true;
  }

  void _endHand() {
    final pts = adjustForMoon(handPoints);
    final shooter = handPoints.indexWhere((p) => p == 26);
    moonShooter = shooter >= 0 ? shooter : null;
    for (var i = 0; i < 4; i++) {
      scores[i] += pts[i];
    }
    handPoints = pts;
    history.add(pts);
    handNumber++;
    phase = scores.any((s) => s >= rules.endScore) ? HeartsPhase.gameOver : HeartsPhase.handOver;
  }

  /// Applies shooting-the-moon scoring to raw points taken this hand.
  List<int> adjustForMoon(List<int> raw) {
    final pts = List.of(raw);
    final shooter = pts.indexWhere((p) => p == 26);
    if (shooter < 0) return pts;
    final addOthers = [for (var i = 0; i < 4; i++) i == shooter ? 0 : 26];
    final subtractSelf = [for (var i = 0; i < 4; i++) i == shooter ? -26 : 0];
    if (rules.moon == MoonScoring.chooseBest) {
      // Shooter takes -26 instead when adding 26 to others would end the
      // game with the shooter not in the lead.
      final afterAdd = [for (var i = 0; i < 4; i++) scores[i] + addOthers[i]];
      final ends = afterAdd.any((s) => s >= rules.endScore);
      final minOther = [
        for (var i = 0; i < 4; i++)
          if (i != shooter) afterAdd[i],
      ].reduce((a, b) => a < b ? a : b);
      return (ends && afterAdd[shooter] > minOther) ? subtractSelf : addOthers;
    }
    return addOthers;
  }

  /// Copy of the in-progress hand with substituted (sampled) hands — used by
  /// the advanced AI to simulate possible worlds without seeing real cards.
  HeartsEngine simulationCopy(List<List<PlayingCard>> sampledHands) {
    final e = HeartsEngine(rules: rules, rng: GameRng(rng.nextInt(1 << 30)), names: names);
    e.hands = [for (final h in sampledHands) List.of(h)];
    e.phase = phase;
    e.handNumber = handNumber;
    for (var i = 0; i < 4; i++) {
      e.scores[i] = scores[i];
      e.taken[i].addAll(taken[i]);
    }
    e.handPoints = List.of(handPoints);
    final t = Trick(trick!.leader);
    for (final p in trick!.plays) {
      t.add(p.player, p.card);
    }
    e.trick = t;
    e.trickNumber = trickNumber;
    e.heartsBroken = heartsBroken;
    e._current = _current;
    e.tracker.played.addAll(tracker.played);
    for (var i = 0; i < 4; i++) {
      e.tracker.voids[i].addAll(tracker.voids[i]);
    }
    return e;
  }

  /// Players with the lowest score (ties share the win).
  List<int> get winners {
    final low = scores.reduce((a, b) => a < b ? a : b);
    return [
      for (var i = 0; i < 4; i++)
        if (scores[i] == low) i,
    ];
  }

  @override
  String describeForPlayer(int player) {
    final b = StringBuffer('Hearts. Rules: ${rules.describe()}.\n');
    b.writeln('Hand ${handNumber + 1}, pass direction ${passDirection.label}. Phase: ${phase.name}.');
    b.writeln('Scores: ${[for (var i = 0; i < 4; i++) '${names[i]} ${scores[i]}'].join(', ')}.');
    b.writeln('Points taken this hand: ${[for (var i = 0; i < 4; i++) '${names[i]} ${handPoints[i]}'].join(', ')}.');
    b.writeln('${names[player]}\'s hand: ${sortForDisplay(hands[player]).join(' ')}.');
    if (trick != null && !trick!.isEmpty) {
      b.writeln('Current trick: ${trick!.plays.map((p) => '${names[p.player]} ${p.card}').join(', ')}.');
    }
    b.writeln('Hearts broken: $heartsBroken. Trick ${trickNumber + 1} of 13.');
    b.writeln(
      'Cards already played: ${tracker.played.length}. Known voids: '
      '${[for (var i = 0; i < 4; i++)
        if (i != player && tracker.voids[i].isNotEmpty) '${names[i]} void in ${tracker.voids[i].map((s) => s.label).join('/')}'].join('; ')}.',
    );
    if (player == _current) b.writeln('Legal plays: ${legalFor(player).join(' ')}.');
    return b.toString();
  }
}
