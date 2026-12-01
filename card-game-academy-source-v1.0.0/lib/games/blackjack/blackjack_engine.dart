// Blackjack rules engine (US-style, dealer peeks for blackjack).
// Pure Dart. Chips are fictional teaching counters with no monetary value.
import '../../core/cards.dart';

enum BjAction {
  hit('Hit'),
  stand('Stand'),
  double('Double'),
  split('Split'),
  surrender('Surrender');

  const BjAction(this.label);
  final String label;
}

enum DoubleRule {
  any('Any two cards'),
  nineToEleven('Hard 9–11 only'),
  tenToEleven('Hard 10–11 only');

  const DoubleRule(this.label);
  final String label;
}

class BlackjackRules {
  const BlackjackRules({
    this.decks = 6,
    this.dealerHitsSoft17 = false,
    this.blackjackPayout = 1.5,
    this.doubleRule = DoubleRule.any,
    this.doubleAfterSplit = true,
    this.maxHands = 4,
    this.resplitAces = false,
    this.hitSplitAces = false,
    this.lateSurrender = true,
    this.offerInsurance = true,
    this.penetration = 0.75,
  });

  final int decks;
  final bool dealerHitsSoft17;

  /// 1.5 for 3:2, 1.2 for 6:5.
  final double blackjackPayout;
  final DoubleRule doubleRule;
  final bool doubleAfterSplit;
  final int maxHands;
  final bool resplitAces;
  final bool hitSplitAces;
  final bool lateSurrender;
  final bool offerInsurance;

  /// Fraction of the shoe dealt before reshuffling.
  final double penetration;

  String get payoutLabel => blackjackPayout == 1.5 ? '3:2' : (blackjackPayout == 1.2 ? '6:5' : '${blackjackPayout}x');

  String describe() => [
    '$decks deck${decks == 1 ? '' : 's'}',
    dealerHitsSoft17 ? 'Dealer hits soft 17 (H17)' : 'Dealer stands on soft 17 (S17)',
    'Blackjack pays $payoutLabel',
    'Double: ${doubleRule.label}',
    doubleAfterSplit ? 'Double after split allowed' : 'No double after split',
    'Split up to $maxHands hands',
    if (!resplitAces) 'No re-splitting aces',
    hitSplitAces ? 'May hit split aces' : 'Split aces get one card each',
    lateSurrender ? 'Late surrender allowed' : 'No surrender',
  ].join(' · ');

  BlackjackRules copyWith({
    int? decks,
    bool? dealerHitsSoft17,
    double? blackjackPayout,
    DoubleRule? doubleRule,
    bool? doubleAfterSplit,
    bool? lateSurrender,
    bool? resplitAces,
    bool? hitSplitAces,
  }) => BlackjackRules(
    decks: decks ?? this.decks,
    dealerHitsSoft17: dealerHitsSoft17 ?? this.dealerHitsSoft17,
    blackjackPayout: blackjackPayout ?? this.blackjackPayout,
    doubleRule: doubleRule ?? this.doubleRule,
    doubleAfterSplit: doubleAfterSplit ?? this.doubleAfterSplit,
    maxHands: maxHands,
    resplitAces: resplitAces ?? this.resplitAces,
    hitSplitAces: hitSplitAces ?? this.hitSplitAces,
    lateSurrender: lateSurrender ?? this.lateSurrender,
    offerInsurance: offerInsurance,
    penetration: penetration,
  );

  Map<String, dynamic> toJson() => {
    'decks': decks,
    'h17': dealerHitsSoft17,
    'bj': blackjackPayout,
    'dbl': doubleRule.index,
    'das': doubleAfterSplit,
    'rsa': resplitAces,
    'hsa': hitSplitAces,
    'ls': lateSurrender,
  };

  static BlackjackRules fromJson(Map<String, dynamic>? j) {
    if (j == null) return const BlackjackRules();
    return BlackjackRules(
      decks: (j['decks'] as num?)?.toInt() ?? 6,
      dealerHitsSoft17: j['h17'] as bool? ?? false,
      blackjackPayout: (j['bj'] as num?)?.toDouble() ?? 1.5,
      doubleRule: DoubleRule.values[(j['dbl'] as num?)?.toInt() ?? 0],
      doubleAfterSplit: j['das'] as bool? ?? true,
      resplitAces: j['rsa'] as bool? ?? false,
      hitSplitAces: j['hsa'] as bool? ?? false,
      lateSurrender: j['ls'] as bool? ?? true,
    );
  }
}

/// Blackjack point value of a single card (ace counted as 1 here).
int bjValue(PlayingCard c) => c.rank == Rank.ace ? 1 : (c.rank.value >= 10 ? 10 : c.rank.value);

/// Hi-Lo card counting tag.
int hiLoTag(PlayingCard c) {
  final v = bjValue(c);
  if (v >= 2 && v <= 6) return 1;
  if (v == 10 || v == 1) return -1;
  return 0;
}

/// Total of a set of cards: best total ≤ 21 if possible, and softness.
({int total, bool soft}) bjTotal(Iterable<PlayingCard> cards) {
  var hard = 0;
  var aces = false;
  for (final c in cards) {
    hard += bjValue(c);
    if (c.rank == Rank.ace) aces = true;
  }
  if (aces && hard + 10 <= 21) return (total: hard + 10, soft: true);
  return (total: hard, soft: false);
}

class BjHand {
  BjHand(this.bet, {this.fromSplit = false, this.splitAces = false});
  final List<PlayingCard> cards = [];
  int bet;
  bool doubled = false;
  bool surrendered = false;
  bool stood = false;
  final bool fromSplit;
  final bool splitAces;

  int get total => bjTotal(cards).total;
  bool get isSoft => bjTotal(cards).soft;
  bool get isBust => total > 21;

  /// A natural: exactly two cards totalling 21 on an unsplit hand.
  bool get isBlackjack => !fromSplit && cards.length == 2 && total == 21;
  bool get isPair => cards.length == 2 && bjValue(cards[0]) == bjValue(cards[1]);
  bool get isFinished => stood || surrendered || isBust || doubled || total == 21;

  String describe() {
    if (isBlackjack) return 'Blackjack';
    return '${isSoft ? 'soft ' : ''}$total';
  }
}

enum BjPhase { betting, insurance, playerTurn, dealerTurn, settled }

enum BjOutcome {
  blackjack('Blackjack!'),
  win('Win'),
  push('Push'),
  lose('Lose'),
  bust('Bust'),
  surrender('Surrendered'),
  dealerBlackjack('Dealer blackjack');

  const BjOutcome(this.label);
  final String label;
}

class BjHandResult {
  BjHandResult(this.outcome, this.net);
  final BjOutcome outcome;

  /// Net chip change for this hand (positive = won).
  final double net;
}

class BlackjackEngine {
  BlackjackEngine({this.rules = const BlackjackRules(), GameRng? rng, this.bankroll = 1000}) : rng = rng ?? GameRng() {
    _newShoe();
  }

  final BlackjackRules rules;
  final GameRng rng;
  double bankroll;

  late Deck shoe;
  int _shoeSize = 0;
  int runningCount = 0;
  bool reshuffledThisRound = false;

  BjPhase phase = BjPhase.betting;
  final List<PlayingCard> dealer = [];
  final List<BjHand> hands = [];
  int active = 0;
  int insuranceBet = 0;
  bool? insuranceTaken;
  List<BjHandResult> results = [];
  double insuranceNet = 0;
  bool holeRevealed = false;

  /// Rigged deals for lessons/tests: cards are drawn from the END of this list
  /// first (so list it in reverse draw order) before using the shoe.
  final List<PlayingCard> _forced = [];

  void _newShoe() {
    shoe = Deck.shoe(rules.decks, rng: rng);
    _shoeSize = shoe.length;
    runningCount = 0;
  }

  int get cardsRemaining => shoe.length;
  double get decksRemaining => shoe.length / 52.0;
  double get trueCount => decksRemaining <= 0 ? 0 : runningCount / decksRemaining;

  /// Queue specific cards (in draw order) — used by tutorials and tests.
  void forceNextCards(List<PlayingCard> cards) {
    _forced
      ..clear()
      ..addAll(cards.reversed);
  }

  PlayingCard _draw({bool countIt = true}) {
    final c = _forced.isNotEmpty ? _forced.removeLast() : shoe.draw();
    if (countIt) runningCount += hiLoTag(c);
    return c;
  }

  PlayingCard get dealerUp => dealer[0];
  BjHand get current => hands[active];

  double get totalAtRisk => hands.fold<double>(0, (s, h) => s + h.bet) + insuranceBet;

  /// Begins a round with [bet] fictional chips.
  void startRound(int bet) {
    if (phase != BjPhase.betting && phase != BjPhase.settled) {
      throw StateError('Round already in progress');
    }
    if (bet <= 0 || bet > bankroll) throw ArgumentError('Invalid bet');
    reshuffledThisRound = false;
    if (_forced.isEmpty && shoe.length < _shoeSize * (1 - rules.penetration)) {
      _newShoe();
      reshuffledThisRound = true;
    }
    dealer.clear();
    hands
      ..clear()
      ..add(BjHand(bet));
    active = 0;
    insuranceBet = 0;
    insuranceTaken = null;
    insuranceNet = 0;
    results = [];
    holeRevealed = false;
    bankroll -= bet;

    hands[0].cards.add(_draw());
    dealer.add(_draw());
    hands[0].cards.add(_draw());
    dealer.add(_draw(countIt: false)); // hole card is counted when revealed

    if (rules.offerInsurance && dealerUp.rank == Rank.ace) {
      phase = BjPhase.insurance;
    } else {
      _afterInsurance();
    }
  }

  /// Insurance costs half the bet and pays 2:1 if the dealer has blackjack.
  bool get canAffordInsurance => bankroll >= hands[0].bet / 2;

  void resolveInsurance(bool take) {
    if (phase != BjPhase.insurance) throw StateError('Insurance not offered');
    insuranceTaken = take && canAffordInsurance;
    if (insuranceTaken!) {
      insuranceBet = hands[0].bet ~/ 2;
      bankroll -= insuranceBet;
    }
    _afterInsurance();
  }

  bool get dealerHasBlackjack => bjTotal(dealer).total == 21 && dealer.length == 2;

  void _afterInsurance() {
    final peek = bjValue(dealerUp) == 10 || dealerUp.rank == Rank.ace;
    if (peek && dealerHasBlackjack) {
      _revealHole();
      _settle();
      return;
    }
    if (insuranceBet > 0) {
      insuranceNet = -insuranceBet.toDouble();
    }
    if (hands[0].isBlackjack) {
      _revealHole();
      _settle();
      return;
    }
    phase = BjPhase.playerTurn;
    _advanceIfFinished();
  }

  void _revealHole() {
    if (!holeRevealed) {
      holeRevealed = true;
      runningCount += hiLoTag(dealer[1]);
    }
  }

  List<BjAction> legalActions() {
    if (phase != BjPhase.playerTurn) return const [];
    final h = current;
    if (h.isFinished) return const [];
    if (h.splitAces && !rules.hitSplitAces) {
      return [BjAction.stand, if (canSplit(h)) BjAction.split];
    }
    final acts = <BjAction>[BjAction.hit, BjAction.stand];
    if (canDouble(h)) acts.add(BjAction.double);
    if (canSplit(h)) acts.add(BjAction.split);
    if (canSurrender(h)) acts.add(BjAction.surrender);
    return acts;
  }

  bool canDouble(BjHand h) {
    if (h.cards.length != 2 || h.splitAces) return false;
    if (h.fromSplit && !rules.doubleAfterSplit) return false;
    if (bankroll < h.bet) return false;
    final t = bjTotal(h.cards);
    switch (rules.doubleRule) {
      case DoubleRule.any:
        return true;
      case DoubleRule.nineToEleven:
        return !t.soft && t.total >= 9 && t.total <= 11;
      case DoubleRule.tenToEleven:
        return !t.soft && t.total >= 10 && t.total <= 11;
    }
  }

  bool canSplit(BjHand h) {
    if (!h.isPair) return false;
    if (hands.length >= rules.maxHands) return false;
    if (bankroll < h.bet) return false;
    if (h.splitAces && !rules.resplitAces) return false;
    return true;
  }

  bool canSurrender(BjHand h) => rules.lateSurrender && hands.length == 1 && !h.fromSplit && h.cards.length == 2;

  void act(BjAction a) {
    if (!legalActions().contains(a)) throw StateError('Illegal action ${a.label}');
    final h = current;
    switch (a) {
      case BjAction.hit:
        h.cards.add(_draw());
      case BjAction.stand:
        h.stood = true;
      case BjAction.double:
        bankroll -= h.bet;
        h.bet *= 2;
        h.doubled = true;
        h.cards.add(_draw());
      case BjAction.surrender:
        h.surrendered = true;
      case BjAction.split:
        final aces = h.cards[0].rank == Rank.ace;
        final second = h.cards.removeLast();
        bankroll -= h.bet;
        final first = BjHand(h.bet, fromSplit: true, splitAces: aces)..cards.add(h.cards.first);
        final other = BjHand(h.bet, fromSplit: true, splitAces: aces)..cards.add(second);
        hands[active] = first;
        hands.insert(active + 1, other);
        first.cards.add(_draw());
        other.cards.add(_draw());
        if (aces && !rules.hitSplitAces) {
          // Split aces receive one card each and stand (unless they can re-split).
          if (!(rules.resplitAces && first.isPair)) first.stood = true;
          if (!(rules.resplitAces && other.isPair)) other.stood = true;
        }
    }
    _advanceIfFinished();
  }

  void _advanceIfFinished() {
    while (active < hands.length && (hands[active].isFinished || legalActions().isEmpty)) {
      active++;
      if (active >= hands.length) break;
    }
    if (active >= hands.length) {
      active = hands.length - 1;
      _dealerTurn();
    }
  }

  void _dealerTurn() {
    phase = BjPhase.dealerTurn;
    _revealHole();
    final anyLive = hands.any((h) => !h.isBust && !h.surrendered);
    if (anyLive) {
      while (dealerShouldHit()) {
        dealer.add(_draw());
      }
    }
    _settle();
  }

  bool dealerShouldHit() {
    final t = bjTotal(dealer);
    if (t.total < 17) return true;
    if (t.total == 17 && t.soft && rules.dealerHitsSoft17) return true;
    return false;
  }

  void _settle() {
    phase = BjPhase.settled;
    final dTotal = bjTotal(dealer).total;
    final dBJ = dealerHasBlackjack;
    results = [];
    if (insuranceBet > 0) {
      insuranceNet = dBJ ? insuranceBet * 2.0 : -insuranceBet.toDouble();
      if (dBJ) bankroll += insuranceBet * 3; // stake back + 2:1
    }
    for (final h in hands) {
      BjHandResult r;
      if (h.surrendered) {
        r = BjHandResult(BjOutcome.surrender, -h.bet / 2);
      } else if (dBJ) {
        r = h.isBlackjack ? BjHandResult(BjOutcome.push, 0) : BjHandResult(BjOutcome.dealerBlackjack, -h.bet.toDouble());
      } else if (h.isBlackjack) {
        r = BjHandResult(BjOutcome.blackjack, h.bet * rules.blackjackPayout);
      } else if (h.isBust) {
        r = BjHandResult(BjOutcome.bust, -h.bet.toDouble());
      } else if (dTotal > 21 || h.total > dTotal) {
        r = BjHandResult(BjOutcome.win, h.bet.toDouble());
      } else if (h.total == dTotal) {
        r = BjHandResult(BjOutcome.push, 0);
      } else {
        r = BjHandResult(BjOutcome.lose, -h.bet.toDouble());
      }
      results.add(r);
      bankroll += h.bet + r.net; // return stake plus net
    }
  }

  double get roundNet => results.fold<double>(0, (s, r) => s + r.net) + insuranceNet;

  /// Visible dealer cards (hole card hidden until revealed).
  List<PlayingCard?> get dealerVisible => [for (var i = 0; i < dealer.length; i++) (i == 1 && !holeRevealed) ? null : dealer[i]];

  String describeForPlayer() {
    final b = StringBuffer('Blackjack. Table rules: ${rules.describe()}.\n');
    if (dealer.isNotEmpty) {
      b.writeln(
        'Dealer shows: ${holeRevealed ? dealer.join(' ') : '${dealer[0]} + hidden card'}'
        '${holeRevealed ? ' (total ${bjTotal(dealer).total})' : ''}.',
      );
    }
    for (var i = 0; i < hands.length; i++) {
      final h = hands[i];
      b.writeln(
        'Player hand ${i + 1}${i == active && phase == BjPhase.playerTurn ? ' (active)' : ''}: '
        '${h.cards.join(' ')} = ${h.describe()}, bet ${h.bet}${h.doubled ? ' (doubled)' : ''}.',
      );
    }
    b.writeln('Legal actions now: ${legalActions().map((a) => a.label).join(', ')}.');
    b.writeln('Phase: ${phase.name}.');
    return b.toString();
  }
}
