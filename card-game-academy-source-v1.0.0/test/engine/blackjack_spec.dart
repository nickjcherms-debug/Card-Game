import 'package:card_game_academy/core/cards.dart';
import 'package:card_game_academy/games/blackjack/blackjack_engine.dart';
import 'package:card_game_academy/games/blackjack/blackjack_strategy.dart';
import 'harness.dart';

List<PlayingCard> c(String s) => PlayingCard.parseList(s);

/// Deal order: player, dealer up, player, dealer hole, then draws.
BlackjackEngine rigged(String cards, {BlackjackRules rules = const BlackjackRules(), int bet = 10}) {
  final e = BlackjackEngine(rules: rules, rng: GameRng(1), bankroll: 1000);
  e.forceNextCards(c(cards));
  e.startRound(bet);
  return e;
}

void blackjackTests() {
  group('Blackjack totals', () {
    test('soft ace counts 11', () {
      final t = bjTotal(c('AS 6H'));
      expect(t.total, 17);
      expect(t.soft, true);
    });
    test('ace becomes 1 to avoid bust', () {
      final t = bjTotal(c('AS 6H 9D'));
      expect(t.total, 16);
      expect(t.soft, false);
    });
    test('two aces = soft 12', () {
      final t = bjTotal(c('AS AH'));
      expect(t.total, 12);
      expect(t.soft, true);
    });
    test('face cards are 10', () => expect(bjTotal(c('KS QH')).total, 20));
  });

  group('Blackjack rounds', () {
    test('player blackjack pays 3:2', () {
      final e = rigged('AS 9D KH 7C');
      expect(e.phase, BjPhase.settled);
      expect(e.results.single.outcome, BjOutcome.blackjack);
      expect(e.results.single.net, 15.0);
      expect(e.bankroll, 1015.0);
    });
    test('6:5 payout', () {
      final e = rigged('AS 9D KH 7C', rules: const BlackjackRules(blackjackPayout: 1.2));
      expect(e.results.single.net, 12.0);
    });
    test('dealer blackjack beats 20, only original bet lost', () {
      final e = rigged('KS AD QH KC', rules: const BlackjackRules(offerInsurance: false));
      expect(e.phase, BjPhase.settled);
      expect(e.results.single.outcome, BjOutcome.dealerBlackjack);
      expect(e.bankroll, 990.0);
    });
    test('both blackjack push', () {
      final e = rigged('AS KD KH AC');
      expect(e.results.single.outcome, BjOutcome.push);
      expect(e.bankroll, 1000.0);
    });
    test('insurance pays 2:1 when dealer has blackjack', () {
      final e = rigged('10S AD 9H KC');
      expect(e.phase, BjPhase.insurance);
      e.resolveInsurance(true);
      expect(e.phase, BjPhase.settled);
      // Lose 10 on hand, win 10 on 5 insurance => net 0.
      expect(e.bankroll, 1000.0);
    });
    test('insurance lost when no dealer blackjack', () {
      final e = rigged('10S AD 9H 7C 5H');
      e.resolveInsurance(true);
      expect(e.phase, BjPhase.playerTurn);
      e.act(BjAction.stand); // 19 vs A7 = 18
      expect(e.results.single.outcome, BjOutcome.win);
      expect(e.bankroll, 1005.0); // +10 hand, -5 insurance
    });
    test('push on equal totals', () {
      final e = rigged('10S 10D 8H 8C');
      e.act(BjAction.stand);
      expect(e.results.single.outcome, BjOutcome.push);
      expect(e.bankroll, 1000.0);
    });
    test('bust loses even if dealer busts later', () {
      final e = rigged('10S 6D 6H 10C KH');
      e.act(BjAction.hit);
      expect(e.results.single.outcome, BjOutcome.bust);
      expect(e.dealer.length, 2, 'dealer does not draw when all hands bust');
    });
    test('dealer stands on soft 17 (S17)', () {
      final e = rigged('10S AD 8H 6C', rules: const BlackjackRules(offerInsurance: false));
      e.act(BjAction.stand);
      expect(e.dealer.length, 2);
      expect(e.results.single.outcome, BjOutcome.win);
    });
    test('dealer hits soft 17 (H17)', () {
      final e = rigged('10S AD 8H 6C 3S', rules: const BlackjackRules(offerInsurance: false, dealerHitsSoft17: true));
      e.act(BjAction.stand);
      expect(e.dealer.length, 3);
      expect(bjTotal(e.dealer).total, 20);
      expect(e.results.single.outcome, BjOutcome.lose);
    });
    test('double draws exactly one card and doubles bet', () {
      final e = rigged('6S 6D 5H 10C 9H 10S');
      e.act(BjAction.double);
      expect(e.hands[0].cards.length, 3);
      expect(e.hands[0].bet, 20);
      expect(e.results.single.outcome, BjOutcome.win);
      expect(e.bankroll, 1020.0);
    });
    test('double restricted to 10-11', () {
      final e = rigged('6S 6D 3H 10C', rules: const BlackjackRules(doubleRule: DoubleRule.tenToEleven));
      expect(e.legalActions().contains(BjAction.double), false);
    });
    test('split aces get one card each and A+10 is 21 not blackjack', () {
      final e = rigged('AS 9D AH 7C KH 5D 10S', rules: const BlackjackRules(offerInsurance: false));
      expect(e.legalActions().contains(BjAction.split), true);
      e.act(BjAction.split);
      expect(e.phase, BjPhase.settled);
      expect(e.hands.length, 2);
      expect(e.hands[0].total, 21);
      expect(e.hands[0].isBlackjack, false);
      expect(e.results[0].outcome, BjOutcome.win);
      expect(e.results[0].net, 10.0, 'split 21 pays 1:1');
    });
    test('re-splitting aces only when allowed', () {
      final e = rigged('AS 9D AH 7C AD 5D', rules: const BlackjackRules(offerInsurance: false));
      e.act(BjAction.split);
      expect(e.phase, BjPhase.settled, 'no re-split => both aces stand');
      final e2 = rigged('AS 9D AH 7C AD 5D', rules: const BlackjackRules(offerInsurance: false, resplitAces: true));
      e2.act(BjAction.split);
      expect(e2.legalActions().contains(BjAction.split), true);
    });
    test('multiple splits up to 4 hands', () {
      final e = rigged('8S 10D 8H 7C 8D 8C 8H 2S 3S 4S 5S', rules: const BlackjackRules(offerInsurance: false));
      e.act(BjAction.split);
      e.act(BjAction.split);
      e.act(BjAction.split);
      expect(e.hands.length, 4);
      expect(e.legalActions().contains(BjAction.split), false);
    });
    test('surrender returns half', () {
      final e = rigged('10S 10D 6H 7C');
      e.act(BjAction.surrender);
      expect(e.results.single.outcome, BjOutcome.surrender);
      expect(e.bankroll, 995.0);
    });
    test('no surrender after split', () {
      final e = rigged('8S 10D 8H 7C 2S 3D', rules: const BlackjackRules(offerInsurance: false));
      e.act(BjAction.split);
      expect(e.legalActions().contains(BjAction.surrender), false);
    });
    test('no double after split when DAS off', () {
      final e = rigged('8S 6D 8H 7C 3S 3D', rules: const BlackjackRules(doubleAfterSplit: false));
      e.act(BjAction.split);
      expect(e.legalActions().contains(BjAction.double), false);
    });
    test('Hi-Lo running count counts visible cards', () {
      final e = rigged('2S 5D 3H KC 7D');
      // 2,5,3 = +3; hole K not yet visible
      expect(e.runningCount, 3);
      e.act(BjAction.stand);
      expect(e.runningCount, 2, 'hole card K counted on reveal');
    });
  });

  group('Basic strategy (computed)', () {
    final s17 = BasicStrategy(const BlackjackRules());
    final h17 = BasicStrategy(const BlackjackRules(dealerHitsSoft17: true));
    String code(BasicStrategy s, String row, int up) {
      final all = [...s.hardChart(), ...s.softChart(), ...s.pairChart()];
      final r = all.firstWhere((r) => r.label == row);
      return r.codes[BasicStrategy.upcards.indexOf(up)];
    }

    test('hard 12 vs 4 stand, vs 3 hit', () {
      expect(code(s17, '12', 4), 'S');
      expect(code(s17, '12', 3), 'H');
    });
    test('hard 11 vs A: hit S17, double H17', () {
      expect(code(s17, '11', 1), 'H');
      expect(code(h17, '11', 1), 'D');
    });
    test('16 vs 10 surrender, 15 vs 10 surrender', () {
      expect(code(s17, '16', 10), 'Rh');
      expect(code(s17, '15', 10), 'Rh');
    });
    test('soft 18 vs 2: stand S17, double H17', () {
      expect(code(s17, 'A,7', 2), 'S');
      expect(code(h17, 'A,7', 2), 'Ds');
    });
    test('soft 18 vs 9 hit', () => expect(code(s17, 'A,7', 9), 'H'));
    test('always split aces and eights (S17)', () {
      for (final u in BasicStrategy.upcards) {
        expect(code(s17, 'A,A', u), 'P');
        expect(code(s17, '8,8', u), 'P');
      }
    });
    test('never split tens or fives', () {
      for (final u in BasicStrategy.upcards) {
        expect(code(s17, '10,10', u), 'S');
        expect(code(s17, '5,5', u) == 'P', false);
      }
    });
    test('9,9 vs 7 stand, vs 8 split', () {
      expect(code(s17, '9,9', 7), 'S');
      expect(code(s17, '9,9', 8), 'P');
    });
    test('4,4 vs 5 split only with DAS', () {
      expect(code(s17, '4,4', 5), 'P');
      final noDas = BasicStrategy(const BlackjackRules(doubleAfterSplit: false));
      expect(code(noDas, '4,4', 5) == 'P', false);
    });
    test('dealer bust chance with a 6 is about 42%', () {
      expectNear(s17.dealerOutcome(6).bust, 0.423, 0.01);
    });
    test('advice ranks double first for 11 vs 6', () {
      final a = s17.advise(cards: c('6S 5H'), dealerUp: PlayingCard.parse('6D'), canDouble: true, canSplit: false, canSurrender: true);
      expect(a.best, BjAction.double);
    });
  });

  group('Blackjack simulation', () {
    test('10,000 rounds with basic strategy keep chip accounting exact', () {
      final rules = const BlackjackRules();
      final e = BlackjackEngine(rules: rules, rng: GameRng(42), bankroll: 1000000);
      final s = BasicStrategy(rules);
      var wagered = 0.0;
      for (var i = 0; i < 10000; i++) {
        final before = e.bankroll;
        e.startRound(10);
        if (e.phase == BjPhase.insurance) e.resolveInsurance(false);
        var guard = 0;
        while (e.phase == BjPhase.playerTurn) {
          final adv = s.adviseFor(e);
          final legal = e.legalActions();
          final act = adv.options.map((o) => o.action).firstWhere(legal.contains);
          e.act(act);
          if (++guard > 50) throw StateError('stuck');
        }
        expect(e.phase, BjPhase.settled);
        expectNear(e.bankroll - before, e.roundNet, 1e-9, 'bankroll change equals round net');
        wagered += e.hands.fold<double>(0, (t, h) => t + h.bet);
      }
      final edge = (e.bankroll - 1000000) / wagered;
      // Basic strategy vs 6 deck S17 DAS LS: house edge ≈ 0.3–0.5%. Allow sampling noise.
      expectTrue(edge > -0.04 && edge < 0.03, 'edge $edge within plausible range');
    });
  });
}
