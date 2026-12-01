// No-limit Texas Hold'em engine with side pots. Pure Dart.
// Chips are fictional instructional counters with no monetary value.
import '../../core/cards.dart';
import 'hand_evaluator.dart';

enum Street { preflop, flop, turn, river, showdown }

enum PokerActionType { fold, check, call, bet, raise, allIn }

class PokerAction {
  const PokerAction(this.type, [this.amount = 0]);
  final PokerActionType type;

  /// For bet/raise/allIn: the player's TOTAL commitment this street after acting.
  final int amount;

  String label({int toCall = 0}) => switch (type) {
    PokerActionType.fold => 'Fold',
    PokerActionType.check => 'Check',
    PokerActionType.call => 'Call $toCall',
    PokerActionType.bet => 'Bet $amount',
    PokerActionType.raise => 'Raise to $amount',
    PokerActionType.allIn => 'All-in',
  };

  @override
  String toString() => '${type.name}${amount > 0 ? ' $amount' : ''}';
}

class PokerPlayer {
  PokerPlayer(this.name, this.stack, {this.isHuman = false, this.style = 0});
  final String name;
  int stack;
  final bool isHuman;

  /// Personality for computer players: -1 tight/passive .. +1 loose/aggressive.
  final double style;
  List<PlayingCard> hole = [];
  bool folded = false;
  int streetCommit = 0;
  int totalCommit = 0;
  bool needsToAct = true;
  bool raiseClosed = false;
  String? lastAction;

  bool get eliminated => stack <= 0 && totalCommit == 0;
  bool get allIn => stack == 0 && !folded && totalCommit > 0;
  bool get inHand => !folded && hole.isNotEmpty;
  bool get canAct => inHand && stack > 0;
}

class PotResult {
  PotResult(this.amount, this.winners, this.eligible, this.hand);
  final int amount;
  final List<int> winners;
  final List<int> eligible;
  final HandValue? hand;
}

class LogEntry {
  LogEntry(this.street, this.text);
  final Street street;
  final String text;
}

class HoldemEngine {
  HoldemEngine({required this.players, this.smallBlind = 5, this.bigBlind = 10, GameRng? rng}) : rng = rng ?? GameRng() {
    button = 0;
  }

  final List<PokerPlayer> players;
  final int smallBlind;
  final int bigBlind;
  final GameRng rng;

  late int button;
  int handNumber = 0;
  Street street = Street.preflop;
  bool handOver = true;
  final List<PlayingCard> board = [];
  late Deck _deck;
  int currentBet = 0;
  int minRaise = 0;
  int current = -1;
  List<PotResult> results = [];
  final List<LogEntry> log = [];
  int sbSeat = 0, bbSeat = 0;

  int get pot => players.fold(0, (s, p) => s + p.totalCommit);
  List<int> get activeSeats => [
    for (var i = 0; i < players.length; i++)
      if (!players[i].eliminated) i,
  ];
  bool get gameOver => activeSeats.length <= 1 || players.any((p) => p.isHuman && p.stack <= 0);

  int _nextSeat(int from, bool Function(PokerPlayer) ok) {
    for (var k = 1; k <= players.length; k++) {
      final i = (from + k) % players.length;
      if (ok(players[i])) return i;
    }
    return -1;
  }

  /// Starts a new hand. [preset] fixes hole cards/board for lessons & tests:
  /// a list of cards dealt in order (seat by seat, 2 each, then 5 board).
  void startHand({List<PlayingCard>? stackedDeck}) {
    if (gameOver) throw StateError('Game is over');
    handNumber++;
    for (final p in players) {
      p.hole = [];
      p.folded = p.stack <= 0;
      p.streetCommit = 0;
      p.totalCommit = 0;
      p.needsToAct = true;
      p.raiseClosed = false;
      p.lastAction = null;
    }
    board.clear();
    results = [];
    log.clear();
    handOver = false;
    street = Street.preflop;
    if (handNumber > 1) button = _nextSeat(button, (p) => p.stack > 0);
    if (players[button].stack <= 0) button = _nextSeat(button, (p) => p.stack > 0);

    if (stackedDeck != null) {
      _deck = Deck(List.of(stackedDeck.reversed));
    } else {
      _deck = Deck.standard(rng: rng);
    }
    final seats = activeSeats;
    // Deal two cards each starting left of the button.
    var s = button;
    for (var round = 0; round < 2; round++) {
      for (var k = 0; k < seats.length; k++) {
        s = _nextSeat(s, (p) => p.stack > 0);
        players[s].hole.add(_deck.draw());
      }
    }
    final headsUp = seats.length == 2;
    sbSeat = headsUp ? button : _nextSeat(button, (p) => p.stack > 0);
    bbSeat = _nextSeat(sbSeat, (p) => p.stack > 0);
    _post(sbSeat, smallBlind, 'posts small blind');
    _post(bbSeat, bigBlind, 'posts big blind');
    currentBet = bigBlind;
    minRaise = bigBlind;
    current = _nextSeat(bbSeat, (p) => p.canAct);
    _skipIfNoAction();
  }

  void _post(int seat, int amount, String what) {
    final p = players[seat];
    final a = amount > p.stack ? p.stack : amount;
    p.stack -= a;
    p.streetCommit += a;
    p.totalCommit += a;
    log.add(LogEntry(street, '${p.name} $what ($a)'));
  }

  PokerPlayer get acting => players[current];
  int toCallFor(int seat) => (currentBet - players[seat].streetCommit).clamp(0, players[seat].stack);

  /// Minimum total commitment for a bet/raise this street.
  int minRaiseTo(int seat) => currentBet == 0 ? bigBlind : currentBet + minRaise;
  int maxRaiseTo(int seat) => players[seat].streetCommit + players[seat].stack;

  List<PokerActionType> legalTypes() {
    if (handOver || current < 0) return const [];
    final p = players[current];
    final toCall = currentBet - p.streetCommit;
    final types = <PokerActionType>[];
    if (toCall > 0) {
      types.add(PokerActionType.fold);
      types.add(p.stack > toCall ? PokerActionType.call : PokerActionType.allIn);
    } else {
      types.add(PokerActionType.check);
    }
    final canRaise = !p.raiseClosed && p.stack > toCall && _othersCanRespond(current);
    if (canRaise) {
      if (maxRaiseTo(current) >= minRaiseTo(current)) {
        types.add(currentBet == 0 ? PokerActionType.bet : PokerActionType.raise);
      }
      if (!types.contains(PokerActionType.allIn)) types.add(PokerActionType.allIn);
    }
    return types;
  }

  bool _othersCanRespond(int seat) {
    for (var i = 0; i < players.length; i++) {
      if (i != seat && players[i].canAct) return true;
    }
    return false;
  }

  /// Applies an action for the current player.
  void act(PokerAction a) {
    if (!legalTypes().contains(a.type)) throw StateError('Illegal action $a');
    final seat = current;
    final p = players[seat];
    final toCall = currentBet - p.streetCommit;
    switch (a.type) {
      case PokerActionType.fold:
        p.folded = true;
        p.lastAction = 'Fold';
      case PokerActionType.check:
        p.lastAction = 'Check';
      case PokerActionType.call:
        _commit(p, toCall);
        p.lastAction = 'Call';
      case PokerActionType.bet:
      case PokerActionType.raise:
        final target = a.amount;
        if (target < minRaiseTo(seat) || target > maxRaiseTo(seat)) throw ArgumentError('Raise size out of range');
        _raiseTo(seat, target);
        p.lastAction = a.type == PokerActionType.bet ? 'Bet $target' : 'Raise $target';
      case PokerActionType.allIn:
        final target = maxRaiseTo(seat);
        if (target > currentBet) {
          _raiseTo(seat, target);
        } else {
          _commit(p, p.stack);
        }
        p.lastAction = 'All-in';
    }
    p.needsToAct = false;
    p.raiseClosed = true;
    log.add(LogEntry(street, '${p.name}: ${p.lastAction}'));
    _advance();
  }

  void _commit(PokerPlayer p, int amount) {
    final a = amount > p.stack ? p.stack : amount;
    p.stack -= a;
    p.streetCommit += a;
    p.totalCommit += a;
  }

  void _raiseTo(int seat, int target) {
    final p = players[seat];
    final increment = target - currentBet;
    _commit(p, target - p.streetCommit);
    final full = increment >= minRaise;
    if (full) minRaise = increment;
    currentBet = target;
    for (var i = 0; i < players.length; i++) {
      if (i == seat) continue;
      final o = players[i];
      if (!o.canAct) continue;
      o.needsToAct = true;
      if (full) o.raiseClosed = false;
    }
  }

  int get playersInHand => players.where((p) => p.inHand).length;

  void _advance() {
    if (playersInHand == 1) {
      _awardUncontested();
      return;
    }
    final next = _nextSeat(current, (p) => p.canAct && (p.needsToAct || p.streetCommit < currentBet));
    if (next != -1) {
      current = next;
      return;
    }
    _endStreet();
  }

  void _skipIfNoAction() {
    final p = current >= 0 ? players[current] : null;
    if (p == null || !(p.canAct && (p.needsToAct || p.streetCommit < currentBet))) {
      final next = _nextSeat(current < 0 ? button : current, (p) => p.canAct && (p.needsToAct || p.streetCommit < currentBet));
      if (next == -1) {
        _endStreet();
      } else {
        current = next;
      }
    }
  }

  void _endStreet() {
    for (final p in players) {
      p.streetCommit = 0;
      p.needsToAct = true;
      p.raiseClosed = false;
    }
    currentBet = 0;
    minRaise = bigBlind;
    final actors = players.where((p) => p.canAct).length;
    switch (street) {
      case Street.preflop:
        street = Street.flop;
        _deck.draw(); // burn
        board.addAll(_deck.drawMany(3));
      case Street.flop:
        street = Street.turn;
        _deck.draw();
        board.add(_deck.draw());
      case Street.turn:
        street = Street.river;
        _deck.draw();
        board.add(_deck.draw());
      case Street.river:
      case Street.showdown:
        _showdown();
        return;
    }
    log.add(LogEntry(street, 'Board: ${board.join(' ')}'));
    if (actors <= 1) {
      // Everyone (or all but one) is all-in: run out the board.
      for (final p in players) {
        p.needsToAct = false;
      }
      _endStreet();
      return;
    }
    current = -1;
    current = _nextSeat(button, (p) => p.canAct);
  }

  void _refundUncalled() {
    final live = [
      for (var i = 0; i < players.length; i++)
        if (players[i].totalCommit > 0) i,
    ];
    if (live.isEmpty) return;
    live.sort((a, b) => players[b].totalCommit.compareTo(players[a].totalCommit));
    final top = players[live[0]];
    final second = live.length > 1 ? players[live[1]].totalCommit : 0;
    if (top.totalCommit > second) {
      final refund = top.totalCommit - second;
      top.totalCommit -= refund;
      top.stack += refund;
    }
  }

  void _awardUncontested() {
    _refundUncalled();
    final w = players.indexWhere((p) => p.inHand);
    final amount = pot;
    players[w].stack += amount;
    results = [
      PotResult(amount, [w], [w], null),
    ];
    log.add(LogEntry(street, '${players[w].name} wins $amount (everyone else folded)'));
    _finishHand();
  }

  /// Splits contributions into main pot and side pots.
  List<({int amount, List<int> eligible})> buildPots() {
    final levels = <int>{
      for (final p in players)
        if (p.inHand && p.totalCommit > 0) p.totalCommit,
    }.toList()..sort();
    final pots = <({int amount, List<int> eligible})>[];
    var prev = 0;
    for (final level in levels) {
      var amount = 0;
      for (final p in players) {
        final c = p.totalCommit;
        amount += (c < level ? c : level) - (c < prev ? c : prev);
      }
      final eligible = [
        for (var i = 0; i < players.length; i++)
          if (players[i].inHand && players[i].totalCommit >= level) i,
      ];
      if (amount > 0) pots.add((amount: amount, eligible: eligible));
      prev = level;
    }
    // Any folded money above the highest live level joins the last pot.
    var extra = 0;
    for (final p in players) {
      if (p.totalCommit > prev) extra += p.totalCommit - prev;
    }
    if (extra > 0 && pots.isNotEmpty) {
      final last = pots.removeLast();
      pots.add((amount: last.amount + extra, eligible: last.eligible));
    }
    return pots;
  }

  void _showdown() {
    street = Street.showdown;
    _refundUncalled();
    final values = <int, HandValue>{};
    for (var i = 0; i < players.length; i++) {
      if (players[i].inHand) values[i] = evaluateBest([...players[i].hole, ...board]);
    }
    results = [];
    for (final pot in buildPots()) {
      var bestScore = -1;
      for (final i in pot.eligible) {
        if (values[i]!.score > bestScore) bestScore = values[i]!.score;
      }
      final winners = [
        for (final i in pot.eligible)
          if (values[i]!.score == bestScore) i,
      ];
      // Odd chips go to the first winner(s) clockwise from the button.
      final ordered = <int>[];
      for (var k = 1; k <= players.length; k++) {
        final i = (button + k) % players.length;
        if (winners.contains(i)) ordered.add(i);
      }
      final share = pot.amount ~/ winners.length;
      var remainder = pot.amount - share * winners.length;
      for (final w in ordered) {
        players[w].stack += share + (remainder > 0 ? 1 : 0);
        if (remainder > 0) remainder--;
      }
      results.add(PotResult(pot.amount, ordered, pot.eligible, values[ordered.first]));
      log.add(
        LogEntry(
          street,
          '${ordered.map((w) => players[w].name).join(' & ')} win${ordered.length == 1 ? 's' : ''} ${pot.amount} with ${values[ordered.first]!.description}',
        ),
      );
    }
    _finishHand();
  }

  void _finishHand() {
    handOver = true;
    current = -1;
    for (final p in players) {
      p.totalCommit = 0;
      p.streetCommit = 0;
    }
  }

  /// Hand value for a seat using the current board (null preflop).
  HandValue? currentHand(int seat) {
    final p = players[seat];
    if (board.length < 3 || p.hole.length < 2) return null;
    return evaluateBest([...p.hole, ...board]);
  }

  String describeForPlayer(int seat) {
    final me = players[seat];
    final b = StringBuffer('No-limit Texas Hold\'em. Blinds $smallBlind/$bigBlind. Chips are fictional.\n');
    b.writeln('Street: ${street.name}. Board: ${board.isEmpty ? 'none yet' : board.join(' ')}. Pot: $pot.');
    b.writeln('${me.name}\'s hole cards: ${me.hole.join(' ')}. Stack: ${me.stack}.');
    final hv = currentHand(seat);
    if (hv != null) b.writeln('Current best hand: ${hv.description}.');
    for (var i = 0; i < players.length; i++) {
      if (i == seat) continue;
      final p = players[i];
      b.writeln(
        '${p.name}: stack ${p.stack}, ${p.folded ? 'folded' : 'in hand'}${p.lastAction != null ? ', last action ${p.lastAction}' : ''}${i == button ? ' (button)' : ''}.',
      );
    }
    if (current == seat) {
      b.writeln(
        'To call: ${toCallFor(seat)}. Legal actions: ${legalTypes().map((t) => t.name).join(', ')}. Minimum raise to: ${minRaiseTo(seat)}.',
      );
    }
    return b.toString();
  }
}
