import 'lesson_model.dart';

const trickTakingIntro = LessonStep.info(
  'What is a trick?',
  'Each player plays one card, in turn, to the middle. The first card sets the "led suit". Everyone must follow that suit if they can. The highest card of the led suit wins the trick — unless a trump card is played. The winner leads the next trick.',
  cards: '5H KH 2S 10H',
  cardsCaption: 'Hearts were led: the King of Hearts wins (the 2♠ is not hearts)',
);

const heartsLessons = <Lesson>[
  Lesson(
    id: 'hearts.basics',
    gameId: 'hearts',
    level: LessonLevel.beginner,
    title: 'Hearts Basics',
    objective: 'Learn tricks, following suit, points and how a hand of Hearts works.',
    minutes: 7,
    steps: [
      trickTakingIntro,
      LessonStep.info(
        'Points are bad',
        'In Hearts you want to AVOID points. Every heart you win in a trick is 1 point. The Queen of Spades is 13 points. Lowest score wins.',
        cards: 'QS 2H 9H AH',
        cardsCaption: 'These cards are worth 13 + 1 + 1 + 1 = 16 points',
      ),
      LessonStep.info(
        'Passing',
        'Before play, everyone passes three cards: left on hand 1, right on hand 2, across on hand 3, no pass on hand 4, then repeat. Pass cards that are dangerous for you, like the Queen of Spades or high hearts.',
      ),
      LessonStep.info(
        'Starting the hand',
        'Whoever holds the 2 of Clubs leads it to the first trick. On the first trick, you may not play a heart or the Queen of Spades unless you have nothing else.',
      ),
      LessonStep.question(
        'Follow suit',
        'Clubs were led. You hold 9♣, K♥ and Q♠. Which cards may you play?',
        cards: '9C KH QS',
        options: ['Any of them', 'Only the 9♣', 'Only the K♥', 'Only the Q♠'],
        correct: 1,
        explanation: 'You must follow suit when you can. You have a club, so you must play it.',
      ),
      LessonStep.info(
        'Breaking hearts',
        'You cannot LEAD a heart until a heart has been played on an earlier trick ("hearts are broken") — unless your hand has only hearts.',
      ),
      LessonStep.question(
        'Leading',
        'No hearts have been played yet. You hold 4♥, 8♥ and 3♦. What can you lead?',
        cards: '4H 8H 3D',
        options: ['4♥', '8♥', '3♦', 'Anything'],
        correct: 2,
        explanation: 'Hearts are not broken and you have a non-heart, so you must lead the 3♦.',
      ),
      LessonStep.info(
        'Shooting the moon',
        'If one player takes ALL 13 hearts and the Queen of Spades (26 points), they score 0 and every other player gets 26. It is risky but dramatic!',
      ),
      LessonStep.question(
        'Points',
        'You won a trick containing 5♥, Q♠, 7♣ and J♥. How many points?',
        cards: '5H QS 7C JH',
        options: ['2', '13', '15', '16'],
        correct: 2,
        explanation: 'Two hearts (2) + the Queen of Spades (13) = 15.',
      ),
      LessonStep.practice('Play Hearts', 'Play a hand against friendly opponents.', practiceTarget: 'play:hearts'),
    ],
  ),
  Lesson(
    id: 'hearts.strategy',
    gameId: 'hearts',
    level: LessonLevel.intermediate,
    title: 'Hearts Strategy',
    objective: 'Pass wisely, avoid taking points and unload dangerous cards.',
    minutes: 6,
    steps: [
      LessonStep.info(
        'Passing ideas',
        '• Pass the Q♠, and the A♠/K♠ if you have few spades (they can capture the queen).\n• Keep low spades — they protect you.\n• Pass high cards from a short suit to create a "void" (no cards of a suit), so you can discard later.',
      ),
      LessonStep.question(
        'Pass',
        'Which card is usually the best to pass?',
        cards: 'QS 3S 2C 9D',
        options: ['Q♠', '3♠', '2♣', '9♦'],
        correct: 0,
        explanation: 'The Queen of Spades is worth 13 points. Passing it (with only one low spade to protect it) is usually wise.',
      ),
      LessonStep.info(
        'Duck under',
        'When following suit, play the highest card that will still LOSE the trick. You keep low cards for later and avoid taking points.',
      ),
      LessonStep.question(
        'Duck',
        'Diamonds led; the highest card so far is the J♦. You hold 10♦, 4♦ and K♦. Best play?',
        cards: '10D 4D KD',
        options: ['K♦', '10♦', '4♦'],
        correct: 1,
        explanation: 'The 10♦ loses to the Jack and gets rid of a fairly high card. Save the 4♦ for later.',
      ),
      LessonStep.info(
        'Discarding',
        'When you are void in the led suit you may play anything. Unload the Q♠ first, then high spades (A♠, K♠) if the queen is still out, then high hearts.',
      ),
      LessonStep.info(
        'Smoking out the queen',
        'If you do not hold the Q♠, K♠ or A♠, leading low spades can force the queen holder to play it on someone else\'s trick.',
      ),
    ],
  ),
  Lesson(
    id: 'hearts.tracking',
    gameId: 'hearts',
    level: LessonLevel.advanced,
    title: 'Card Tracking & Moon Defense',
    objective: 'Remember played cards, read voids and stop a moon shot.',
    minutes: 6,
    steps: [
      LessonStep.info(
        'Track the key cards',
        'Remember whether the Q♠, A♠ and K♠ have been played, and how many cards of each suit are gone. A suit has 13 cards: if 10 clubs have been played and you hold 2, only one is left.',
      ),
      LessonStep.question(
        'Counting',
        '9 hearts have been played and you hold 2. How many hearts are left in other players\' hands?',
        options: ['1', '2', '4', '13'],
        correct: 1,
        explanation: '13 − 9 − 2 = 2.',
      ),
      LessonStep.info(
        'Reading voids',
        'When a player does not follow suit, they are out of that suit (void). They can now dump points on any trick of that suit — be careful leading it.',
      ),
      LessonStep.info(
        'Stopping the moon',
        'If one player has taken every point so far and has lots of control, take ONE heart yourself to stop them, even if it costs you a point. One point is better than 26!',
      ),
      LessonStep.question(
        'Moon defense',
        'An opponent has taken 20 points and every heart so far. You can win this trick containing one heart. Should you?',
        options: ['Yes — taking 1 point stops a 26-point moon shot', 'No — never take points'],
        correct: 0,
        explanation: 'Taking a single heart guarantees they cannot shoot the moon.',
      ),
    ],
  ),
];

const spadesLessons = <Lesson>[
  Lesson(
    id: 'spades.basics',
    gameId: 'spades',
    level: LessonLevel.beginner,
    title: 'Spades Basics',
    objective: 'Learn partnerships, trump, bidding and scoring.',
    minutes: 7,
    steps: [
      trickTakingIntro,
      LessonStep.info('Partners', 'Four players, two teams. You sit across from your partner (North). Your team\'s tricks are combined.'),
      LessonStep.info(
        'Spades are trump',
        'Any spade beats any card of another suit. If you cannot follow the led suit, you may play a spade ("trump") to win the trick. You cannot LEAD spades until a spade has been played (spades are "broken"), unless you have only spades.',
        cards: 'AH KH 2S QH',
        cardsCaption: 'Hearts led, but the 2♠ wins — spades are trump',
      ),
      LessonStep.question(
        'Trump',
        'Diamonds are led. Plays: A♦, 3♠, K♦, 9♦. Who wins?',
        cards: 'AD 3S KD 9D',
        options: ['A♦', '3♠', 'K♦'],
        correct: 1,
        explanation: 'Any spade beats non-spades. The 3♠ wins.',
      ),
      LessonStep.info(
        'Bidding',
        'After the deal, each player bids how many tricks they expect to win. Partners\' bids are added: that is the team\'s contract.',
      ),
      LessonStep.info(
        'Scoring',
        '• Make your contract: 10 points per trick bid, plus 1 per extra trick.\n• Fail ("get set"): lose 10 points per trick bid.\n• Extra tricks are "bags". Every 10 bags costs 100 points.\n• Nil: bid zero tricks for +100, but lose 100 if you take any.',
      ),
      LessonStep.question(
        'Scoring',
        'Your team bid 5 and won 7 tricks. Score?',
        options: ['50', '52', '70', '−50'],
        correct: 1,
        explanation: '5 × 10 = 50, plus 2 bags = 52 (and 2 bags added to your count).',
      ),
      LessonStep.question(
        'Set',
        'Your team bid 6 and won 4 tricks. Score?',
        options: ['40', '−60', '−20', '0'],
        correct: 1,
        explanation: 'Failing the contract loses 10 × bid = −60.',
      ),
      LessonStep.practice('Play Spades', 'Try a game with your computer partner.', practiceTarget: 'play:spades'),
    ],
  ),
  Lesson(
    id: 'spades.bidding',
    gameId: 'spades',
    level: LessonLevel.intermediate,
    title: 'Bidding & Partnership Play',
    objective: 'Estimate tricks and help your partner make the contract.',
    minutes: 6,
    steps: [
      LessonStep.info(
        'Counting tricks',
        '• Each Ace: about 1 trick.\n• A King with at least one other card in the suit: most of a trick.\n• Spades beyond your third: each is a likely winner.\n• A void or singleton in a side suit, with spades to trump: extra tricks.',
      ),
      LessonStep.question(
        'Estimate',
        'About how many tricks is this hand worth?',
        cards: 'AS KS 7S 4S AH 9H 6H KD 5D 3C 8C 10C 2C',
        options: ['About 1', 'About 4', 'About 8'],
        correct: 1,
        explanation: 'A♠, K♠ (with length), A♥, K♦ (guarded) and a bit for the 4th spade: about 4.',
      ),
      LessonStep.info(
        'Don\'t overtake your partner',
        'If your partner is already winning the trick, play low. Save your high cards for tricks your team would otherwise lose.',
      ),
      LessonStep.info('Avoid bags', 'Once your team has made its contract, try to lose tricks. Ten bags cost 100 points!'),
      LessonStep.info(
        'Nil',
        'Bid nil with a weak hand: no high spades, no Aces, few spades. Your partner should try to protect you by winning tricks you might otherwise take.',
      ),
    ],
  ),
  Lesson(
    id: 'spades.advanced',
    gameId: 'spades',
    level: LessonLevel.advanced,
    title: 'Trump Control & Setting Opponents',
    objective: 'Manage trumps, count spades and defeat the opponents\' contract.',
    minutes: 5,
    steps: [
      LessonStep.info(
        'Count the spades',
        'There are 13 spades. Track how many have been played. When you hold the highest remaining spades, you control the hand.',
      ),
      LessonStep.info(
        'Pulling trump',
        'If your team has long, strong spades, leading spades removes opponents\' trumps so your side-suit winners are safe.',
      ),
      LessonStep.info(
        'Setting the opponents',
        'If the opponents bid high, every trick you take hurts them. Sometimes taking a few bags is worth it to set them for −10 per trick bid.',
      ),
      LessonStep.question(
        'Strategy',
        'Opponents bid 10 and have 8 tricks with 3 left. You can win one more trick at the cost of a bag. Should you?',
        options: ['Yes — setting them is worth far more than one bag', 'No — never take bags'],
        correct: 0,
        explanation: 'If they finish with 9, they lose 100 points. One bag is minor in comparison.',
      ),
    ],
  ),
];

const ginLessons = <Lesson>[
  Lesson(
    id: 'gin.basics',
    gameId: 'gin',
    level: LessonLevel.beginner,
    title: 'Gin Rummy Basics',
    objective: 'Learn melds, deadwood, drawing, discarding and knocking.',
    minutes: 7,
    steps: [
      LessonStep.info(
        'Melds',
        'A set is 3 or 4 cards of the same rank. A run is 3 or more cards of the same suit in order. Aces are LOW only (A-2-3 is a run, Q-K-A is not).',
        cards: '7H 7S 7D',
        cardsCaption: 'Set',
        secondCards: '4C 5C 6C 7C',
        secondCaption: 'Run',
      ),
      LessonStep.info(
        'Deadwood',
        'Cards that are not in a meld are "deadwood". Face cards count 10, Aces 1, others their number. You want low deadwood.',
        cards: 'KD 9S 2H',
        cardsCaption: 'Deadwood = 10 + 9 + 2 = 21',
      ),
      LessonStep.question(
        'Count deadwood',
        'Your unmatched cards are Q♣, 5♦ and A♠. Deadwood?',
        cards: 'QC 5D AS',
        options: ['16', '26', '17', '6'],
        correct: 0,
        explanation: '10 + 5 + 1 = 16.',
      ),
      LessonStep.info(
        'A turn',
        'Draw one card — from the face-down stock or the top of the discard pile — then discard one card face up. You cannot discard the card you just picked up from the discard pile.',
      ),
      LessonStep.info(
        'Knocking',
        'When your deadwood is 10 or less after discarding, you may knock to end the hand. If your deadwood is 0, that is GIN, worth a 25-point bonus.',
      ),
      LessonStep.info(
        'After a knock',
        'The other player lays down their melds and may "lay off" deadwood onto the knocker\'s melds (not after gin). The knocker scores the difference in deadwood. But if the defender\'s deadwood is equal or lower, that is an UNDERCUT: the defender scores the difference plus 25.',
      ),
      LessonStep.question(
        'Run or not?',
        'Which of these is a valid run?',
        options: ['Q♠ K♠ A♠', '4♥ 5♥ 6♥', '7♦ 8♣ 9♦', '2♠ 3♠'],
        correct: 1,
        explanation: 'Runs need 3+ cards of the same suit in order, and Ace is low only.',
      ),
      LessonStep.question(
        'Knock?',
        'After discarding, your deadwood is 8. Can you knock?',
        options: ['Yes', 'No — it must be 0'],
        correct: 0,
        explanation: 'You may knock with 10 or less. Only gin needs 0.',
      ),
      LessonStep.practice('Play Gin Rummy', 'Try a hand against the computer.', practiceTarget: 'play:gin'),
    ],
  ),
  Lesson(
    id: 'gin.strategy',
    gameId: 'gin',
    level: LessonLevel.intermediate,
    title: 'Discards & Knock Timing',
    objective: 'Choose safe discards and decide when to knock.',
    minutes: 6,
    steps: [
      LessonStep.info(
        'Throw high cards early',
        'Unmatched Kings and Queens cost 10 each if your opponent knocks. Discard high deadwood early unless it is close to a meld.',
      ),
      LessonStep.info(
        'Keep flexible cards',
        'A 6♥ with a 6♣ AND a 7♥ can join a set or a run — that card is valuable. Isolated cards (no same rank, nothing nearby in suit) are good discards.',
      ),
      LessonStep.question(
        'Discard',
        'Which card is the best discard?',
        cards: '6H 6C 7H KS 2D 3D 4D',
        options: ['K♠', '6♥', '2♦', '7♥'],
        correct: 0,
        explanation: 'The K♠ is high and unconnected. The others are in or near melds.',
      ),
      LessonStep.info(
        'Watch what your opponent takes',
        'If your opponent picks up the 8♣ from the discard pile, they probably have 8s or clubs near 8. Avoid discarding those cards.',
      ),
      LessonStep.info(
        'When to knock',
        'Knock early when you can — your opponent has had less time to reduce deadwood. Late in the hand, knocking with high deadwood risks an undercut.',
      ),
    ],
  ),
  Lesson(
    id: 'gin.advanced',
    gameId: 'gin',
    level: LessonLevel.advanced,
    title: 'Reading Hands & Probability',
    objective: 'Count live cards and estimate your chances of completing melds.',
    minutes: 5,
    steps: [
      LessonStep.info(
        'Live cards',
        'A card is "live" if it has not been discarded and is not in your hand. To complete 7♥-8♥, the 6♥ and 9♥ are your outs. If the 9♥ was discarded, only the 6♥ remains: one out instead of two.',
      ),
      LessonStep.question(
        'Outs',
        'You hold 5♠ 5♦. The 5♣ was discarded earlier. How many cards complete a set?',
        options: ['0', '1', '2', '3'],
        correct: 1,
        explanation: 'Only the 5♥ remains live.',
      ),
      LessonStep.info(
        'Two-way cards',
        'Prefer partial melds with more live outs. A 2-card run in the middle of a suit (like 6-7) has two ends; an edge pair like A-2 has only one (3).',
      ),
      LessonStep.info(
        'Undercut risk',
        'Late in the hand, your opponent\'s deadwood is often low. Count the high cards they have discarded: if they keep throwing low cards, they may be close to gin.',
      ),
    ],
  ),
];
