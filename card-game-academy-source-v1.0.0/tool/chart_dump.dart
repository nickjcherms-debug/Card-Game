// ignore_for_file: avoid_print
// Prints the computed basic-strategy charts for S17 and H17 (6 decks, DAS, LS).
import 'package:card_game_academy/games/blackjack/blackjack_engine.dart';
import 'package:card_game_academy/games/blackjack/blackjack_strategy.dart';

void main() {
  for (final h17 in [false, true]) {
    final s = BasicStrategy(BlackjackRules(dealerHitsSoft17: h17));
    print(h17 ? 'H17' : 'S17');
    print('      ${BasicStrategy.upcards.map((u) => (u == 1 ? 'A' : '$u').padLeft(3)).join()}');
    for (final r in [...s.hardChart(), ...s.softChart(), ...s.pairChart()]) {
      print('${r.label.padRight(6)}${r.codes.map((c) => c.padLeft(3)).join()}');
    }
    print('dealer bust %: ${BasicStrategy.upcards.map((u) => (s.dealerOutcome(u).bust * 100).toStringAsFixed(1)).join(' ')}');
  }
}
