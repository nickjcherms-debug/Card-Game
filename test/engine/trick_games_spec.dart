import 'package:card_game_academy/core/cards.dart';
import 'package:card_game_academy/core/game.dart';
import 'package:card_game_academy/games/hearts/hearts_ai.dart';
import 'package:card_game_academy/games/hearts/hearts_engine.dart';
import 'package:card_game_academy/games/spades/spades_ai.dart';
import 'package:card_game_academy/games/spades/spades_engine.dart';
import 'harness.dart';

List<PlayingCard> c(String s) => PlayingCard.parseList(s);

/// Four fixed 13-card hands covering the whole deck.
List<List<PlayingCard>> fixedHands() => [
  c('2C 3C 4C 5C 6C 7C 8C 2D 3D 4D 5D 6D 2H'), // P0: has 2C
  c('9C 10C JC QC KC AC 7D 8D 9D 10D 3H 4H 5H'),
  c('JD QD KD AD 6H 7H 8H 9H 10H 2S 3S 4S 5S'),
  c('JH QH KH AH 6S 7S 8S 9S 10S JS QS KS AS'), // P3: void in clubs & diamonds
];

void trickGameTests() {
  group('Trick basics', () {
    test('highest of led suit wins without trump', () {
      final t = Trick(0)
        ..add(0, PlayingCard.parse('5H'))
        ..add(1, PlayingCard.parse('KH'))
        ..add(2, PlayingCard.parse('AS'))
        ..add(3, PlayingCard.parse('10H'));
      expect(t.winner(), 1);
    });
    test('any trump beats led suit', () {
      final t = Trick(0)
        ..add(0, PlayingCard.parse('AH'))
        ..add(1, PlayingCard.parse('2S'))
        ..add(2, PlayingCard.parse('KH'))
        ..add(3, PlayingCard.parse('3S'));
      expect(t.winner(trump: Suit.spades), 3);
    });
  });

  group('Hearts rules', () {
    HeartsEngine started() {
      final e = HeartsEngine(rules: const HeartsRules(passing: false), rng: GameRng(3));
      e.startHand(presetHands: fixedHands());
      return e;
    }

    test('2 of clubs must lead first trick', () {
      final e = started();
      expect(e.currentPlayer, 0);
      expect(e.legalActions(), [PlayingCard.parse('2C')]);
    });
    test('must follow suit', () {
      final e = started();
      e.play(0, PlayingCard.parse('2C'));
      final legal = e.legalFor(1);
      expectTrue(legal.every((x) => x.suit == Suit.clubs));
      expectThrows(() => e.play(1, PlayingCard.parse('7D')), 'failing to follow suit');
    });
    test('no points on first trick when void', () {
      final e = started();
      e.play(0, PlayingCard.parse('2C'));
      e.play(1, PlayingCard.parse('9C'));
      // P2 has no clubs: must avoid hearts and Q♠ if possible -> diamonds or low spades.
      final legal = e.legalFor(2);
      expectTrue(legal.every((x) => heartsPoints(x) == 0), 'no point cards on trick 1');
      e.play(2, PlayingCard.parse('JD'));
      final legal3 = e.legalFor(3);
      expectTrue(!legal3.contains(PlayingCard.parse('QS')), 'Q♠ blocked on trick 1');
      expectTrue(legal3.every((x) => x.suit == Suit.spades && x.rank != Rank.queen), 'only non-point spades');
    });
    test('cannot lead hearts before broken', () {
      final e = started();
      e.play(0, PlayingCard.parse('2C'));
      e.play(1, PlayingCard.parse('AC'));
      e.play(2, PlayingCard.parse('2S'));
      e.play(3, PlayingCard.parse('6S'));
      expect(e.currentPlayer, 1);
      expectTrue(e.legalFor(1).every((x) => x.suit != Suit.hearts));
    });
    test('passing moves cards in the right direction', () {
      final e = HeartsEngine(rng: GameRng(5));
      e.startHand(presetHands: fixedHands());
      expect(e.passDirection, PassDirection.left);
      final give = [for (var p = 0; p < 4; p++) e.hands[p].take(3).toList()];
      for (var p = 0; p < 4; p++) {
        e.selectPass(p, give[p]);
      }
      expectTrue(give[0].every(e.hands[1].contains), 'P0 passes left to P1');
      expect(e.received[1].length, 3);
      expect(e.phase, HeartsPhase.playing);
    });
    test('pass direction cycles left, right, across, hold', () {
      final e = HeartsEngine();
      final dirs = <PassDirection>[];
      for (var i = 0; i < 4; i++) {
        e.handNumber = i;
        dirs.add(e.passDirection);
      }
      expect(dirs, [PassDirection.left, PassDirection.right, PassDirection.across, PassDirection.hold]);
    });

    void playOut(HeartsEngine e, List<HeartsAi> ais) {
      if (e.phase == HeartsPhase.passing) {
        for (var p = 0; p < 4; p++) {
          e.selectPass(p, ais[p].choosePass(e, p));
        }
      }
      while (e.phase == HeartsPhase.playing) {
        final p = e.currentPlayer;
        e.play(p, ais[p].choosePlay(e, p));
      }
    }

    test('shooting the moon gives others 26', () {
      final e = HeartsEngine();
      expect(e.adjustForMoon([0, 0, 0, 26]), [26, 26, 26, 0]);
      expect(e.adjustForMoon([5, 8, 13, 0]), [5, 8, 13, 0]);
    });
    test('moon option: shooter takes -26 when +26 to others would lose the game', () {
      final e = HeartsEngine(rules: const HeartsRules(moon: MoonScoring.chooseBest));
      e.scores.setAll(0, [95, 60, 70, 80]);
      // Adding 26 ends the game but the shooter (P0, 95) would still lose.
      expect(e.adjustForMoon([26, 0, 0, 0]), [-26, 0, 0, 0]);
      e.scores.setAll(0, [10, 20, 30, 40]);
      expect(e.adjustForMoon([26, 0, 0, 0]), [0, 26, 26, 26]);
    });
    test('100 full AI games finish with 26 points per normal hand', () {
      var games = 0;
      for (var seed = 0; seed < 100; seed++) {
        final rng = GameRng(seed);
        final diffs = [Difficulty.beginner, Difficulty.intermediate, Difficulty.intermediate, Difficulty.beginner];
        final ais = [for (final d in diffs) HeartsAi(d, rng: GameRng(rng.nextInt(99999)))];
        final e = HeartsEngine(rng: rng);
        var hands = 0;
        while (!e.isGameOver) {
          e.startHand();
          playOut(e, ais);
          final pts = e.history.last;
          final sum = pts.fold<int>(0, (s, x) => s + x);
          expectTrue(sum == 26 || sum == 78 || sum == -26, 'hand points $pts');
          expectTrue(e.hands.every((h) => h.isEmpty), 'all cards played');
          if (++hands > 60) throw StateError('game did not end');
        }
        expectTrue(e.scores.any((s) => s >= 100));
        expectTrue(e.winners.isNotEmpty);
        games++;
      }
      expect(games, 100);
    });

    test('advanced AI plays legal cards and completes hands', () {
      final rng = GameRng(77);
      final ais = [for (var i = 0; i < 4; i++) HeartsAi(i.isEven ? Difficulty.advanced : Difficulty.intermediate, rng: GameRng(i))];
      final e = HeartsEngine(rng: rng);
      for (var h = 0; h < 3; h++) {
        e.startHand();
        playOut(e, ais);
      }
      expect(e.history.length, 3);
    });

    test('advanced AI takes fewer points than beginner over many hands', () {
      var adv = 0, beg = 0;
      for (var seed = 0; seed < 40; seed++) {
        final e = HeartsEngine(rules: const HeartsRules(passing: false), rng: GameRng(seed + 1000));
        final ais = [
          HeartsAi(Difficulty.advanced, rng: GameRng(seed)),
          HeartsAi(Difficulty.beginner),
          HeartsAi(Difficulty.beginner),
          HeartsAi(Difficulty.beginner),
        ];
        e.startHand();
        playOut(e, ais);
        adv += e.handPoints[0];
        beg += e.handPoints[1];
      }
      expectTrue(adv < beg, 'advanced $adv vs beginner $beg');
    });
  });

  group('Spades rules', () {
    test('cannot lead spades until broken', () {
      final e = SpadesEngine(rng: GameRng(1));
      e.dealer = 3; // startHand advances dealer to 0, so player 1 leads
      e.startHand(presetHands: fixedHands());
      for (final p in [1, 2, 3, 0]) {
        e.bid(p, 3);
      }
      expect(e.phase, SpadesPhase.playing);
      expect(e.currentPlayer, 1);
      expectTrue(e.legalFor(1).every((x) => x.suit != Suit.spades));
    });
    test('player with only spades may lead them', () {
      final e = SpadesEngine(rng: GameRng(1));
      e.dealer = 2; // -> dealer 3, player 0 leads
      final hands = fixedHands();
      e.startHand(presetHands: [hands[3], hands[0], hands[1], hands[2]]);
      for (final p in [0, 1, 2, 3]) {
        e.bid(p, 3);
      }
      // P0 holds JH QH KH AH + spades: must lead a heart first.
      expectTrue(e.legalFor(0).every((x) => x.suit == Suit.hearts));
    });
    test('trump wins and breaks spades', () {
      final e = SpadesEngine(rng: GameRng(1));
      e.dealer = 3;
      e.startHand(presetHands: fixedHands());
      for (final p in [1, 2, 3, 0]) {
        e.bid(p, 3);
      }
      e.play(1, PlayingCard.parse('7D'));
      e.play(2, PlayingCard.parse('JD'));
      e.play(3, PlayingCard.parse('6S')); // void in diamonds: trump
      e.play(0, PlayingCard.parse('2D'));
      expect(e.tricksWon[3], 1);
      expect(e.spadesBroken, true);
    });
    test('scoring: made bid, bags, set, nil', () {
      final e = SpadesEngine();
      e.bids = [3, 4, 0, 2];
      e.tricksWon = [5, 5, 0, 3];
      final s = e.computeHandScore();
      // Team 0: P0 bid 3 took 5 => 32, P2 nil made => +100 → 132, bags 2.
      expect(s.points[0], 132);
      expect(s.bagsAdded[0], 2);
      // Team 1: bid 6 took 8 => 62, bags 2.
      expect(s.points[1], 62);
      e.bids = [5, 4, 0, 2];
      e.tricksWon = [3, 4, 1, 5];
      final s2 = e.computeHandScore();
      expect(s2.points[0], -150, 'set -50 and failed nil -100');
      expect(s2.bagsAdded[0], 1, 'failed nil tricks count as bags');
    });
    test('10 bags cost 100', () {
      final e = SpadesEngine(rng: GameRng(2));
      e.teamBags[0] = 9;
      e.startHand();
      e.bids = [1, 1, 1, 1];
      e.phase = SpadesPhase.playing;
      e.trick = Trick(e.currentPlayer);
      // Play out with beginner AIs.
      final ai = SpadesAi(Difficulty.beginner);
      while (e.phase == SpadesPhase.playing) {
        e.play(e.currentPlayer, ai.choosePlay(e, e.currentPlayer));
      }
      final over = (e.tricksWon[0] + e.tricksWon[2]) - 2;
      if (over >= 1) {
        expectTrue(e.teamBags[0] < 10, 'bags wrapped');
        expectTrue(e.lastHandScore!.notes.any((n) => n.contains('10 bags')));
      }
    });
    test('100 full AI games end correctly with 13 tricks per hand', () {
      for (var seed = 0; seed < 100; seed++) {
        final rng = GameRng(seed);
        final ais = [
          for (var i = 0; i < 4; i++) SpadesAi([Difficulty.beginner, Difficulty.intermediate][i % 2], rng: GameRng(seed * 7 + i)),
        ];
        final e = SpadesEngine(rng: rng);
        var hands = 0;
        while (!e.isGameOver) {
          e.startHand();
          while (e.phase == SpadesPhase.bidding) {
            final p = e.currentPlayer;
            e.bid(p, ais[p].chooseBid(e, p));
          }
          while (e.phase == SpadesPhase.playing) {
            final p = e.currentPlayer;
            e.play(p, ais[p].choosePlay(e, p));
          }
          expect(e.tricksWon.fold<int>(0, (s, x) => s + x), 13);
          if (++hands > 200) throw StateError('game did not end');
        }
        expectTrue(e.winningTeam != null);
      }
    });
    test('advanced spades AI completes hands', () {
      final e = SpadesEngine(rng: GameRng(11));
      final ais = [for (var i = 0; i < 4; i++) SpadesAi(Difficulty.advanced, rng: GameRng(i))];
      e.startHand();
      while (e.phase == SpadesPhase.bidding) {
        e.bid(e.currentPlayer, ais[e.currentPlayer].chooseBid(e, e.currentPlayer));
      }
      while (e.phase == SpadesPhase.playing) {
        e.play(e.currentPlayer, ais[e.currentPlayer].choosePlay(e, e.currentPlayer));
      }
      expectTrue(e.phase == SpadesPhase.handOver || e.phase == SpadesPhase.gameOver);
    });
    test('bid estimate: strong hand bids more than weak hand', () {
      final strong = c('AS KS QS JS 10S AH KH AD KD AC 2C 3C 4C');
      final weak = c('2S 3H 4H 5H 6H 2D 3D 4D 7D 2C 3C 5C 6C');
      expectTrue(estimateTricks(strong) > 8);
      expectTrue(estimateTricks(weak) < 1);
      expect(goodNilHand(weak), true);
    });
  });
}
