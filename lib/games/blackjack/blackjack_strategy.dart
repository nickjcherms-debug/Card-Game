// Blackjack basic strategy computed from first principles.
//
// Uses the standard "infinite deck" model (every card value equally likely
// each draw, tens 4/13), which matches published multi-deck basic strategy.
// Because the chart is calculated from the selected table rules (H17/S17,
// double restrictions, double-after-split, surrender), it always corresponds
// to the rules the learner is playing with.
import '../../core/cards.dart';
import 'blackjack_engine.dart';

/// Probability of drawing each value; index 1 = ace, 10 = any ten-value card.
const List<double> _p = [0, 1 / 13, 1 / 13, 1 / 13, 1 / 13, 1 / 13, 1 / 13, 1 / 13, 1 / 13, 1 / 13, 4 / 13];

class DealerOutcome {
  DealerOutcome(this.probs);

  /// Index 0..4 = final 17..21, index 5 = bust.
  final List<double> probs;
  double get bust => probs[5];
  double finalTotal(int t) => probs[t - 17];
}

class ActionEv {
  ActionEv(this.action, this.ev);
  final BjAction action;

  /// Expected value in units of the original bet (conditional on the dealer
  /// not having blackjack when the dealer peeks).
  final double ev;
}

class StrategyAdvice {
  StrategyAdvice(this.options);
  final List<ActionEv> options; // sorted best first
  BjAction get best => options.first.action;
  double evOf(BjAction a) => options.firstWhere((o) => o.action == a, orElse: () => ActionEv(a, double.nan)).ev;
}

class BasicStrategy {
  BasicStrategy(this.rules);
  final BlackjackRules rules;

  final Map<int, DealerOutcome> _dealerCache = {};
  final Map<String, double> _hitCache = {};

  static int upValue(PlayingCard c) => bjValue(c); // 1 = ace

  // ---------------- Dealer ----------------

  DealerOutcome dealerOutcome(int up) => _dealerCache.putIfAbsent(up, () => DealerOutcome(_dealerFromUp(up)));

  List<double> _dealerFromUp(int up) {
    final res = List<double>.filled(6, 0);
    // Condition the hole card on "no dealer blackjack" (dealer peeks).
    var norm = 0.0;
    for (var v = 1; v <= 10; v++) {
      if (_isBjPair(up, v)) continue;
      norm += _p[v];
    }
    for (var v = 1; v <= 10; v++) {
      if (_isBjPair(up, v)) continue;
      final sub = _dealerFrom(up + v, up == 1 || v == 1);
      for (var i = 0; i < 6; i++) {
        res[i] += _p[v] / norm * sub[i];
      }
    }
    return res;
  }

  bool _isBjPair(int a, int b) => (a == 1 && b == 10) || (a == 10 && b == 1);

  final Map<int, List<double>> _dealerMemo = {};

  List<double> _dealerFrom(int hard, bool ace) {
    final key = hard * 2 + (ace ? 1 : 0);
    final cached = _dealerMemo[key];
    if (cached != null) return cached;
    final res = List<double>.filled(6, 0);
    if (hard > 21) {
      res[5] = 1;
    } else {
      final soft = ace && hard + 10 <= 21;
      final best = soft ? hard + 10 : hard;
      final stands = best > 17 || (best == 17 && !(soft && rules.dealerHitsSoft17));
      if (stands) {
        res[best - 17] = 1;
      } else {
        for (var v = 1; v <= 10; v++) {
          final sub = _dealerFrom(hard + v, ace || v == 1);
          for (var i = 0; i < 6; i++) {
            res[i] += _p[v] * sub[i];
          }
        }
      }
    }
    _dealerMemo[key] = res;
    return res;
  }

  // ---------------- Player ----------------

  static int _best(int hard, bool ace) => (ace && hard + 10 <= 21) ? hard + 10 : hard;

  double standEv(int playerTotal, int up) {
    if (playerTotal > 21) return -1;
    final d = dealerOutcome(up).probs;
    var ev = d[5];
    for (var t = 17; t <= 21; t++) {
      final p = d[t - 17];
      if (playerTotal > t) {
        ev += p;
      } else if (playerTotal < t) {
        ev -= p;
      }
    }
    return ev;
  }

  /// EV of playing optimally (hit or stand only) from a state.
  double _optHitStand(int hard, bool ace, int up) {
    if (hard > 21) return -1;
    final s = standEv(_best(hard, ace), up);
    final h = hitEv(hard, ace, up);
    return s > h ? s : h;
  }

  double hitEv(int hard, bool ace, int up) {
    if (hard > 21) return -1;
    final key = '$hard|$ace|$up';
    final c = _hitCache[key];
    if (c != null) return c;
    var ev = 0.0;
    for (var v = 1; v <= 10; v++) {
      ev += _p[v] * _optHitStand(hard + v, ace || v == 1, up);
    }
    _hitCache[key] = ev;
    return ev;
  }

  double doubleEv(int hard, bool ace, int up) {
    var ev = 0.0;
    for (var v = 1; v <= 10; v++) {
      final h2 = hard + v;
      final a2 = ace || v == 1;
      ev += _p[v] * (h2 > 21 ? -1 : standEv(_best(h2, a2), up));
    }
    return 2 * ev;
  }

  bool _doubleAllowedTotal(int hard, bool ace) {
    final soft = ace && hard + 10 <= 21;
    final t = _best(hard, ace);
    switch (rules.doubleRule) {
      case DoubleRule.any:
        return true;
      case DoubleRule.nineToEleven:
        return !soft && t >= 9 && t <= 11;
      case DoubleRule.tenToEleven:
        return !soft && t >= 10 && t <= 11;
    }
  }

  /// Best EV for a fresh two-card hand after a split (no further splits).
  double _postSplitTwoCardEv(int hard, bool ace, int up) {
    final s = standEv(_best(hard, ace), up);
    final h = hitEv(hard, ace, up);
    var best = s > h ? s : h;
    if (rules.doubleAfterSplit && _doubleAllowedTotal(hard, ace)) {
      final d = doubleEv(hard, ace, up);
      if (d > best) best = d;
    }
    return best;
  }

  /// EV (per original bet, both hands combined) of splitting a pair of [v].
  double splitEv(int v, int up) {
    var ev = 0.0;
    for (var c = 1; c <= 10; c++) {
      final hard = v + c;
      final ace = v == 1 || c == 1;
      if (v == 1 && !rules.hitSplitAces) {
        ev += _p[c] * standEv(_best(hard, ace), up); // one card only; A+10 = 21, not blackjack
      } else {
        ev += _p[c] * _postSplitTwoCardEv(hard, ace, up);
      }
    }
    return 2 * ev;
  }

  /// Advice for an arbitrary hand in play.
  StrategyAdvice advise({
    required List<PlayingCard> cards,
    required PlayingCard dealerUp,
    required bool canDouble,
    required bool canSplit,
    required bool canSurrender,
  }) {
    var hard = 0;
    var ace = false;
    for (final c in cards) {
      hard += bjValue(c);
      if (c.rank == Rank.ace) ace = true;
    }
    final up = upValue(dealerUp);
    final opts = <ActionEv>[
      ActionEv(BjAction.stand, standEv(_best(hard, ace), up)),
      ActionEv(BjAction.hit, hitEv(hard, ace, up)),
      if (canDouble) ActionEv(BjAction.double, doubleEv(hard, ace, up)),
      if (canSplit && cards.length == 2) ActionEv(BjAction.split, splitEv(bjValue(cards[0]), up)),
      if (canSurrender) ActionEv(BjAction.surrender, -0.5),
    ];
    opts.sort((a, b) => b.ev.compareTo(a.ev));
    return StrategyAdvice(opts);
  }

  /// Advice for the engine's current hand.
  StrategyAdvice adviseFor(BlackjackEngine e) {
    final h = e.current;
    return advise(
      cards: h.cards,
      dealerUp: e.dealerUp,
      canDouble: e.canDouble(h),
      canSplit: e.canSplit(h),
      canSurrender: e.canSurrender(h),
    );
  }

  // ---------------- Chart generation ----------------

  /// Chart code for a starting two-card hand: H, S, D (double else hit),
  /// Ds (double else stand), P (split), Ph (split if DAS else hit),
  /// Rh (surrender else hit), Rs (surrender else stand), Rp (surrender else split).
  String chartCode({required int hard, required bool ace, required int up, bool pair = false, int pairValue = 0}) {
    final soft = ace && hard + 10 <= 21;
    final total = _best(hard, ace);
    final stand = standEv(total, up);
    final hit = hitEv(hard, ace, up);
    final dbl = _doubleAllowedTotal(hard, ace) ? doubleEv(hard, ace, up) : double.negativeInfinity;
    final sur = rules.lateSurrender ? -0.5 : double.negativeInfinity;
    final spl = pair ? splitEv(pairValue, up) : double.negativeInfinity;
    final hs = hit > stand ? 'H' : 'S';
    final hsEv = hit > stand ? hit : stand;
    final best = [stand, hit, dbl, sur, spl].reduce((a, b) => a > b ? a : b);
    if (best == sur) {
      if (spl > hsEv && spl > dbl) return 'Rp';
      return hs == 'H' ? 'Rh' : 'Rs';
    }
    if (best == spl) return 'P';
    if (best == dbl) return hs == 'H' ? 'D' : 'Ds';
    if (soft && total == 21) return 'S';
    return hs;
  }

  static const List<int> upcards = [2, 3, 4, 5, 6, 7, 8, 9, 10, 1];

  /// Rows: hard 5..17 (17+ always stand), soft 13..20, pairs 2..A.
  List<ChartRow> hardChart() => [
    for (var t = 5; t <= 17; t++) ChartRow(t == 17 ? '17+' : '$t', [for (final u in upcards) chartCode(hard: t, ace: false, up: u)]),
  ];

  List<ChartRow> softChart() => [
    for (var t = 13; t <= 20; t++) ChartRow('A,${t - 11}', [for (final u in upcards) chartCode(hard: t - 10, ace: true, up: u)]),
  ];

  List<ChartRow> pairChart() => [
    for (final v in [2, 3, 4, 5, 6, 7, 8, 9, 10, 1])
      ChartRow(v == 1 ? 'A,A' : (v == 10 ? '10,10' : '$v,$v'), [
        for (final u in upcards) chartCode(hard: v * 2, ace: v == 1, up: u, pair: true, pairValue: v),
      ]),
  ];
}

class ChartRow {
  ChartRow(this.label, this.codes);
  final String label;
  final List<String> codes;
}

String chartCodeMeaning(String code) => switch (code) {
  'H' => 'Hit',
  'S' => 'Stand',
  'D' => 'Double if allowed, otherwise hit',
  'Ds' => 'Double if allowed, otherwise stand',
  'P' => 'Split',
  'Rh' => 'Surrender if allowed, otherwise hit',
  'Rs' => 'Surrender if allowed, otherwise stand',
  'Rp' => 'Surrender if allowed, otherwise split',
  _ => code,
};

/// Plain-language reason for a recommended action — used by the offline tutor.
String explainAdvice(StrategyAdvice a, {required List<PlayingCard> cards, required PlayingCard dealerUp, required BasicStrategy s}) {
  final t = bjTotal(cards);
  final up = bjValue(dealerUp);
  final upName = up == 1 ? 'an Ace' : (up == 10 ? 'a 10-value card' : 'a $up');
  final bust = (s.dealerOutcome(up).bust * 100).round();
  final best = a.options.first;
  final second = a.options.length > 1 ? a.options[1] : null;
  final buf = StringBuffer();
  buf.write('You have ${t.soft ? 'soft ' : ''}${t.total} against the dealer\'s $upName. ');
  buf.write('With $upName showing, the dealer busts about $bust% of the time. ');
  switch (best.action) {
    case BjAction.stand:
      buf.write(
        t.total >= 17
            ? 'Your total is strong enough that drawing risks busting more than it helps.'
            : 'The dealer is likely to bust, so let them take the risk rather than you.',
      );
    case BjAction.hit:
      buf.write(
        t.total <= 11
            ? 'You cannot bust with one more card, so taking a card is free improvement.'
            : 'Standing on this total usually loses to the dealer\'s likely finish, so improving is worth the bust risk.',
      );
    case BjAction.double:
      buf.write(
        'This is a favorable spot: one more card often makes a strong hand while the dealer is weak, so doubling your bet earns more on average.',
      );
    case BjAction.split:
      buf.write('Splitting turns one poor or average hand into two better starting hands.');
    case BjAction.surrender:
      buf.write('This hand loses so often against that upcard that giving up half your bet loses less on average.');
  }
  if (second != null) {
    final diff = (best.ev - second.ev) * 100;
    buf.write(
      ' Expected result: ${best.action.label} ${_pct(best.ev)} vs ${second.action.label} ${_pct(second.ev)} per bet'
      '${diff < 1.0 ? ' — a close decision' : ''}.',
    );
  }
  return buf.toString();
}

String _pct(double ev) => '${ev >= 0 ? '+' : ''}${(ev * 100).toStringAsFixed(1)}%';
