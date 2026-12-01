import 'package:flutter/material.dart';

import '../../core/cards.dart';
import '../../core/game.dart';
import '../cards/card_widget.dart';
import '../widgets/common.dart';

/// Shared 4-seat table layout for trick-taking games.
/// Seat 0 = you (bottom), 1 = West (left), 2 = North (top), 3 = East (right).
class FourSeatTable extends StatelessWidget {
  const FourSeatTable({
    super.key,
    required this.names,
    required this.details,
    required this.handCounts,
    required this.current,
    required this.trick,
    required this.myHand,
    required this.legal,
    required this.onPlay,
    required this.cardWidth,
    this.selected = const {},
    this.highlightWinner,
    this.centerOverlay,
  });

  final List<String> names;
  final List<String> details;
  final List<int> handCounts;
  final int current;
  final Trick? trick;
  final List<PlayingCard> myHand;
  final Set<PlayingCard> legal;
  final Set<PlayingCard> selected;
  final void Function(PlayingCard) onPlay;
  final double cardWidth;
  final int? highlightWinner;
  final Widget? centerOverlay;

  Widget _seat(int i) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      SeatTag(name: names[i], detail: details[i], active: current == i),
      const SizedBox(height: 4),
      if (handCounts[i] > 0)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PlayingCardView(faceUp: false, width: cardWidth * 0.42),
            const SizedBox(width: 4),
            Text('×${handCounts[i]}', style: const TextStyle(color: Colors.white70)),
          ],
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final w = cardWidth;
    Widget trickCard(int seat) {
      final c = trick?.cardOf(seat);
      if (c == null) return SizedBox(width: w * 0.85, height: w * 0.85 * 1.4);
      return PlayingCardView(card: c, width: w * 0.85, highlight: highlightWinner == seat ? tableGold : null);
    }

    return Column(
      children: [
        _seat(2),
        Expanded(
          child: Row(
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: _seat(1)),
                ),
              ),
              SizedBox(
                width: w * 0.85 * 2.6,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: SizedBox(
                        width: w * 0.85 * 2.6,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            trickCard(2),
                            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [trickCard(1), trickCard(3)]),
                            trickCard(0),
                          ],
                        ),
                      ),
                    ),
                    ?centerOverlay,
                  ],
                ),
              ),
              Expanded(
                child: Center(
                  child: FittedBox(fit: BoxFit.scaleDown, child: _seat(3)),
                ),
              ),
            ],
          ),
        ),
        SeatTag(name: names[0], detail: details[0], active: current == 0),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: CardRow(cards: sortForDisplay(myHand), cardWidth: w, selected: selected, enabled: (c) => legal.contains(c), onTap: onPlay),
        ),
      ],
    );
  }
}
