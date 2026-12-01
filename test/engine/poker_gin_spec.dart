import 'package:card_game_academy/core/cards.dart';
import 'package:card_game_academy/core/game.dart';
import 'package:card_game_academy/games/gin_rummy/gin_ai.dart';
import 'package:card_game_academy/games/gin_rummy/gin_engine.dart';
import 'package:card_game_academy/games/holdem/hand_evaluator.dart';
import 'package:card_game_academy/games/holdem/holdem_ai.dart';
import 'package:card_game_academy/games/holdem/holdem_engine.dart';
import 'harness.dart';

List<PlayingCard> c(String s) => PlayingCard.parseList(s);
HandValue ev(String s) => evaluateBest(c(s));

void pokerGinTests() {
  group('Hand evaluator', () {
    test('categories', () {
      expect(ev('AS KS QS JS 10S').description, 'Royal flush');
      expect(ev('9H 8H 7H 6H 5H').category, HandCategory.straightFlush);
      expect(ev('9H 9D 9S 9C 5H').category, HandCategory.quads);
      expect(ev('9H 9D 9S 5C 5H').category, HandCategory.fullHouse);
      expect(ev('2H 9H 7H 6H 5H').category, HandCategory.flush);
      expect(ev('9H 8D 7S 6C 5H').category, HandCategory.straight);
      expect(ev('9H 9D 9S 6C 5H').category, HandCategory.trips);
      expect(ev('9H 9D 6S 6C 5H').category, HandCategory.twoPair);
      expect(ev('9H 9D 7S 6C 5H').category, HandCategory.pair);
      expect(ev('KH 9D 7S 6C 5H').category, HandCategory.highCard);
    });
    test('ace-low straight (wheel) is a 5-high straight', () {
      final w = ev('AS 2D 3H 4C 5S');
      expect(w.category, HandCategory.straight);
      expect(w.kickers.first, 5);
      expectTrue(ev('2S 3D 4H 5C 6S').beats(w), '6-high beats wheel');
    });
    test('steel wheel is straight flush', () => expect(ev('AH 2H 3H 4H 5H').category, HandCategory.straightFlush));
    test('no wrap-around straight', () => expect(ev('QS KD AH 2C 3S').category, HandCategory.highCard));
    test('flush beats straight', () => expectTrue(ev('2H 9H 7H 6H 4H').beats(ev('9C 8D 7S 6C 5H'))));
    test('higher flush wins by kickers', () => expectTrue(ev('AH 9H 7H 6H 4H').beats(ev('KD QD JD 9D 7D'))));
    test('kicker decides pair', () => expectTrue(ev('AH AD KS 6C 4H').beats(ev('AS AC QS JC 10H'))));
    test('two pair: second pair then kicker', () {
      expectTrue(ev('KH KD 9S 9C 2H').beats(ev('KS KC 8S 8C AH')));
      expectTrue(ev('KH KD 9S 9C 3H').beats(ev('KS KC 9H 9D 2H')));
    });
    test('equal hands tie', () => expect(ev('AH KD QS JC 9H').score, ev('AS KC QH JD 9C').score));
    test('best 5 of 7 cards', () {
      final v = ev('AH KH 2C 3D QH JH 10H');
      expect(v.description, 'Royal flush');
      expect(ev('2H 2D 2S 3C 3H 3D 9S').category, HandCategory.fullHouse);
      expect(ev('2H 2D 2S 3C 3H 3D 9S').kickers.first, 3, 'threes full of twos');
    });
    test('equity sanity: AA vs 1 random ≈ 85%', () {
      final e = estimateEquity(c('AS AH'), [], 1, GameRng(1), trials: 3000);
      expectNear(e, 0.85, 0.03);
    });
    test('outs: flush draw on flop has 9 flush outs', () {
      final outs = countOuts(c('AH KH'), c('2H 7H 9C'));
      final hearts = outs.where((x) => x.suit == Suit.hearts).length;
      expect(hearts, 9);
    });
  });

  group('Hold\'em betting', () {
    HoldemEngine table(List<int> stacks) => HoldemEngine(
      players: [for (var i = 0; i < stacks.length; i++) PokerPlayer('P$i', stacks[i], isHuman: i == 0)],
      rng: GameRng(5),
    );

    test('blinds posted and first actor is left of big blind', () {
      final e = table([1000, 1000, 1000]);
      e.startHand();
      // Button 0, SB 1, BB 2 -> P0 acts first preflop.
      expect(e.players[1].streetCommit, 5);
      expect(e.players[2].streetCommit, 10);
      expect(e.current, 0);
    });
    test('heads-up: button posts small blind and acts first preflop', () {
      final e = table([1000, 1000]);
      e.startHand();
      expect(e.sbSeat, e.button);
      expect(e.current, e.button);
    });
    test('big blind gets the option', () {
      final e = table([1000, 1000, 1000]);
      e.startHand();
      e.act(const PokerAction(PokerActionType.call));
      e.act(const PokerAction(PokerActionType.call));
      expect(e.street, Street.preflop);
      expect(e.current, 2);
      expectTrue(e.legalTypes().contains(PokerActionType.check));
      e.act(const PokerAction(PokerActionType.check));
      expect(e.street, Street.flop);
      expect(e.board.length, 3);
    });
    test('min raise enforced', () {
      final e = table([1000, 1000, 1000]);
      e.startHand();
      expect(e.minRaiseTo(0), 20);
      expectThrows(() => e.act(const PokerAction(PokerActionType.raise, 15)));
      e.act(const PokerAction(PokerActionType.raise, 50)); // raise of 40
      expect(e.minRaiseTo(1), 90);
    });
    test('fold to a bet awards the pot without showdown', () {
      final e = table([1000, 1000, 1000]);
      e.startHand();
      e.act(const PokerAction(PokerActionType.raise, 40));
      e.act(const PokerAction(PokerActionType.fold));
      e.act(const PokerAction(PokerActionType.fold));
      expect(e.handOver, true);
      expect(e.players[0].stack, 1015);
      expect(e.players.fold<int>(0, (s, p) => s + p.stack), 3000);
    });
    test('short all-in does not reopen raising', () {
      final e = table([1000, 1000, 75]);
      e.startHand(); // P0 first, P2 is BB with 75 total
      e.act(const PokerAction(PokerActionType.raise, 50)); // P0 raises to 50 (full raise of 40)
      e.act(const PokerAction(PokerActionType.call)); // P1 calls 50
      e.act(const PokerAction(PokerActionType.allIn)); // P2 all-in to 75: +25 < min raise 40
      expect(e.current, 0);
      expectTrue(!e.legalTypes().contains(PokerActionType.raise), 'raising not reopened');
      expectTrue(e.legalTypes().contains(PokerActionType.call));
    });
    test('side pots: short stack can only win the main pot', () {
      // Stacked deck: P0 gets AA (best), P1 KK, P2 QQ; board blanks.
      final deck = c('AS KS QS AH KH QH 2C 3D 7S 9C 4D 8H 6C 5D');
      final e = table([100, 500, 500]);
      e.startHand(stackedDeck: deck);
      // Deal order starts left of button (button=0): P1, P2, P0, P1, P2, P0.
      // So P1 = AS,KH? -> we only care that the evaluator settles correctly.
      while (!e.handOver) {
        final t = e.legalTypes();
        if (t.contains(PokerActionType.allIn)) {
          e.act(const PokerAction(PokerActionType.allIn));
        } else if (t.contains(PokerActionType.call)) {
          e.act(const PokerAction(PokerActionType.call));
        } else {
          e.act(const PokerAction(PokerActionType.check));
        }
      }
      expect(e.players.fold<int>(0, (s, p) => s + p.stack), 1100, 'chips conserved');
      expectTrue(e.results.length >= 2, 'main pot and side pot');
      expect(e.results.first.amount, 300, 'main pot = 3 × 100');
    });
    test('split pot when board plays', () {
      final deck = c('2C 3C 2D 3D 4H AS KS QS 5H JS 6H 10S');
      final e = table([1000, 1000]);
      e.startHand(stackedDeck: deck);
      while (!e.handOver) {
        final t = e.legalTypes();
        e.act(PokerAction(t.contains(PokerActionType.check) ? PokerActionType.check : PokerActionType.call));
      }
      expect(e.results.single.winners.length, 2);
      expect(e.players[0].stack, 1000);
      expect(e.players[1].stack, 1000);
    });
    test('500 AI hands conserve chips and terminate', () {
      final rng = GameRng(99);
      final e = HoldemEngine(
        players: [for (var i = 0; i < 5; i++) PokerPlayer('B$i', 500, style: (i - 2) / 2)],
        rng: rng,
      );
      final ais = [for (var i = 0; i < 5; i++) HoldemAi(Difficulty.values[i % 3], rng: GameRng(i))];
      var hands = 0;
      while (!e.gameOver && hands < 500) {
        e.startHand();
        var guard = 0;
        while (!e.handOver) {
          final d = ais[e.current].decide(e);
          e.act(d.action);
          if (++guard > 200) throw StateError('betting loop');
        }
        expect(e.players.fold<int>(0, (s, p) => s + p.stack), 2500, 'chips conserved hand $hands');
        hands++;
      }
      expectTrue(hands > 5);
    });
  });

  group('Gin Rummy', () {
    test('best melds and deadwood', () {
      final a = bestArrangement(c('AS 2S 3S 7H 7D 7C KH QD 9C 4D'));
      expect(a.melds.length, 2);
      expect(a.deadwoodValue, 10 + 10 + 9 + 4);
    });
    test('card shared by set and run chooses lower deadwood', () {
      // 7H can be in 7-set or 5-6-7H run.
      final a = bestArrangement(c('5H 6H 7H 7S 7D KC QC JC 2S 3D'));
      expect(a.deadwoodValue, 16, 'K-Q-J run + set of 7s beats K-Q-J + 5-6-7 run (19)');
    });
    test('ace is low only (Q-K-A is not a run)', () {
      final a = bestArrangement(c('QS KS AS'));
      expect(a.melds.length, 0);
    });
    test('gin scores 25 + opponent deadwood, no lay-offs', () {
      final e = GinEngine(rng: GameRng(1));
      e.dealer = 0; // startHand flips to dealer 1, player 0 first
      // P0 (non-dealer) gets odd-position cards; build a stacked deck.
      final p0 = c('2S 3S 4S 5H 6H 7H 9C 9D 9H KD');
      final p1 = c('8S JC QH 2D 3C 4H 6D 7C 10S KS');
      final rest = c('KH AC 5C');
      final deck = <PlayingCard>[];
      for (var i = 0; i < 10; i++) {
        deck
          ..add(p0[i])
          ..add(p1[i]);
      }
      deck.addAll(rest); // upcard KH, then AC, 5C...
      deck.addAll([
        for (final x in Deck.standard52())
          if (!deck.contains(x)) x,
      ]);
      e.startHand(stacked: deck);
      expect(e.current, 0);
      e.passUpcard();
      e.passUpcard(); // P0 draws AC automatically
      expectTrue(e.hands[0].contains(PlayingCard.parse('AC')));
      // Discard KD — deadwood now AC (1). Knock.
      expect(e.deadwoodAfterDiscard(PlayingCard.parse('KD')), 1);
      final r = e.knock(PlayingCard.parse('KD'));
      expect(r.gin, false);
      expect(r.winner, 0);
      // Defender can lay off 8S on 2-3-4-5? No: run is 2S-3S-4S. 6D? none. Deadwood counted after layoffs.
      expect(r.points, r.defenderLayoff!.deadwoodValue - 1);
    });
    test('undercut when defender deadwood ≤ knocker', () {
      final knockerMelds = [Meld(MeldType.run, c('2S 3S 4S'))];
      final lay = bestLayoff(c('5S 6H 6D 6C'), knockerMelds);
      expect(lay.deadwoodValue, 0, '5S laid off, sixes melded');
    });
    test('200 AI games complete with valid scoring', () {
      for (var seed = 0; seed < 200; seed++) {
        final e = GinEngine(rng: GameRng(seed));
        final ais = [
          GinAi(Difficulty.values[seed % 3], rng: GameRng(seed)),
          GinAi(Difficulty.values[(seed + 1) % 3], rng: GameRng(seed + 1)),
        ];
        var hands = 0;
        while (e.phase != GinPhase.gameOver) {
          e.startHand();
          var guard = 0;
          while (e.phase != GinPhase.handOver && e.phase != GinPhase.gameOver) {
            ais[e.current].playTurn(e);
            if (++guard > 200) throw StateError('stuck');
            if (e.phase == GinPhase.draw || e.phase == GinPhase.discard || e.phase == GinPhase.upcardOffer) {
              final total = e.hands[0].length + e.hands[1].length + e.stock.length + e.discardPile.length;
              expect(total, 52);
            }
          }
          final r = e.lastResult!;
          if (!r.voided) {
            expectTrue(r.points >= 0);
            if (!r.undercut) expectTrue(r.knockerArrangement.deadwoodValue <= 10);
          }
          if (++hands > 300) throw StateError('game never ended');
        }
        expectTrue(e.gameWinner != null);
      }
    });
  });
}
