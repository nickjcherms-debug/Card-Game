// Original, vector-drawn playing cards (no image assets needed).
import 'package:flutter/material.dart';

import '../../core/cards.dart';

class CardStyle {
  const CardStyle({this.fourColor = false, this.highContrast = false});
  final bool fourColor;
  final bool highContrast;

  Color suitColor(Suit s) {
    if (fourColor) {
      return switch (s) {
        Suit.spades => const Color(0xFF111111),
        Suit.hearts => highContrast ? const Color(0xFFB00020) : const Color(0xFFD32F2F),
        Suit.diamonds => const Color(0xFF1565C0),
        Suit.clubs => const Color(0xFF1B7F3B),
      };
    }
    return s.isRed ? (highContrast ? const Color(0xFFB00020) : const Color(0xFFD32F2F)) : const Color(0xFF111111);
  }
}

/// Inherited card style so every card in the tree follows the settings.
class CardStyleScope extends InheritedWidget {
  const CardStyleScope({super.key, required this.style, required super.child});
  final CardStyle style;
  static CardStyle of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<CardStyleScope>()?.style ?? const CardStyle();
  @override
  bool updateShouldNotify(CardStyleScope oldWidget) =>
      oldWidget.style.fourColor != style.fourColor || oldWidget.style.highContrast != style.highContrast;
}

class SuitIcon extends StatelessWidget {
  const SuitIcon(this.suit, {super.key, this.size = 16, this.color, this.flip = false});
  final Suit suit;
  final double size;
  final Color? color;
  final bool flip;

  @override
  Widget build(BuildContext context) {
    final c = color ?? CardStyleScope.of(context).suitColor(suit);
    Widget w = CustomPaint(size: Size.square(size), painter: _SuitPainter(suit, c));
    if (flip) w = Transform.rotate(angle: 3.14159265, child: w);
    return SizedBox.square(dimension: size, child: w);
  }
}

class _SuitPainter extends CustomPainter {
  _SuitPainter(this.suit, this.color);
  final Suit suit;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width, size.height);
    final p = suitPath(suit);
    canvas.drawPath(p, Paint()..color = color);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SuitPainter old) => old.suit != suit || old.color != color;
}

/// Suit outline in a unit square.
Path suitPath(Suit s) {
  final p = Path();
  switch (s) {
    case Suit.diamonds:
      p
        ..moveTo(0.5, 0.0)
        ..lineTo(0.92, 0.5)
        ..lineTo(0.5, 1.0)
        ..lineTo(0.08, 0.5)
        ..close();
    case Suit.hearts:
      p
        ..moveTo(0.5, 0.28)
        ..cubicTo(0.5, 0.02, 0.0, 0.0, 0.02, 0.36)
        ..cubicTo(0.04, 0.62, 0.32, 0.76, 0.5, 0.97)
        ..cubicTo(0.68, 0.76, 0.96, 0.62, 0.98, 0.36)
        ..cubicTo(1.0, 0.0, 0.5, 0.02, 0.5, 0.28)
        ..close();
    case Suit.spades:
      p
        ..moveTo(0.5, 0.0)
        ..cubicTo(0.32, 0.24, 0.02, 0.36, 0.02, 0.6)
        ..cubicTo(0.02, 0.8, 0.28, 0.86, 0.46, 0.72)
        ..lineTo(0.36, 1.0)
        ..lineTo(0.64, 1.0)
        ..lineTo(0.54, 0.72)
        ..cubicTo(0.72, 0.86, 0.98, 0.8, 0.98, 0.6)
        ..cubicTo(0.98, 0.36, 0.68, 0.24, 0.5, 0.0)
        ..close();
    case Suit.clubs:
      p
        ..addOval(Rect.fromCircle(center: const Offset(0.5, 0.27), radius: 0.23))
        ..addOval(Rect.fromCircle(center: const Offset(0.25, 0.6), radius: 0.23))
        ..addOval(Rect.fromCircle(center: const Offset(0.75, 0.6), radius: 0.23))
        ..moveTo(0.5, 0.45)
        ..lineTo(0.36, 1.0)
        ..lineTo(0.64, 1.0)
        ..close();
  }
  return p;
}

const double _w = 100, _h = 140;

// Pip positions (x, y, upside-down) on a 100×140 card.
const Map<int, List<(double, double, bool)>> _pips = {
  2: [(50, 26, false), (50, 114, true)],
  3: [(50, 26, false), (50, 70, false), (50, 114, true)],
  4: [(31, 26, false), (69, 26, false), (31, 114, true), (69, 114, true)],
  5: [(31, 26, false), (69, 26, false), (50, 70, false), (31, 114, true), (69, 114, true)],
  6: [(31, 26, false), (69, 26, false), (31, 70, false), (69, 70, false), (31, 114, true), (69, 114, true)],
  7: [(31, 26, false), (69, 26, false), (50, 48, false), (31, 70, false), (69, 70, false), (31, 114, true), (69, 114, true)],
  8: [
    (31, 26, false),
    (69, 26, false),
    (50, 48, false),
    (31, 70, false),
    (69, 70, false),
    (50, 92, true),
    (31, 114, true),
    (69, 114, true),
  ],
  9: [
    (31, 26, false),
    (69, 26, false),
    (31, 55, false),
    (69, 55, false),
    (50, 70, false),
    (31, 85, true),
    (69, 85, true),
    (31, 114, true),
    (69, 114, true),
  ],
  10: [
    (31, 26, false),
    (69, 26, false),
    (50, 41, false),
    (31, 55, false),
    (69, 55, false),
    (31, 85, true),
    (69, 85, true),
    (50, 99, true),
    (31, 114, true),
    (69, 114, true),
  ],
};

/// A single playing card. [card] == null or [faceUp] == false shows the back.
class PlayingCardView extends StatelessWidget {
  const PlayingCardView({
    super.key,
    this.card,
    this.width = 64,
    this.faceUp = true,
    this.selected = false,
    this.dimmed = false,
    this.highlight,
    this.onTap,
  });

  final PlayingCard? card;
  final double width;
  final bool faceUp;
  final bool selected;
  final bool dimmed;
  final Color? highlight;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = CardStyleScope.of(context);
    final showFace = faceUp && card != null;
    final h = width * _h / _w;
    final borderColor = highlight ?? (selected ? Colors.amber : (style.highContrast ? Colors.black : Colors.black26));
    Widget body = Container(
      width: width,
      height: h,
      decoration: BoxDecoration(
        color: showFace ? Colors.white : const Color(0xFF1A3A6B),
        borderRadius: BorderRadius.circular(width * 0.08),
        border: Border.all(color: borderColor, width: (selected || highlight != null) ? width * 0.05 : (style.highContrast ? 1.6 : 0.8)),
        boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 3, offset: Offset(1, 2))],
      ),
      clipBehavior: Clip.antiAlias,
      child: FittedBox(
        fit: BoxFit.fill,
        child: SizedBox(
          width: _w,
          height: _h,
          child: MediaQuery.withNoTextScaling(child: showFace ? _CardFace(card!, style) : const _CardBack()),
        ),
      ),
    );
    if (dimmed) body = Opacity(opacity: 0.45, child: body);
    body = AnimatedSlide(offset: selected ? const Offset(0, -0.18) : Offset.zero, duration: const Duration(milliseconds: 120), child: body);
    return Semantics(
      label: showFace ? card!.spoken : 'Face-down card',
      button: onTap != null,
      selected: selected,
      enabled: !dimmed,
      child: GestureDetector(onTap: onTap, behavior: HitTestBehavior.opaque, child: body),
    );
  }
}

class _CardFace extends StatelessWidget {
  const _CardFace(this.card, this.style);
  final PlayingCard card;
  final CardStyle style;

  @override
  Widget build(BuildContext context) {
    final color = style.suitColor(card.suit);
    final label = card.rank.label;
    final corner = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(color: color, fontSize: label.length > 1 ? 19 : 22, fontWeight: FontWeight.w800, height: 1.0, letterSpacing: -1),
        ),
        const SizedBox(height: 2),
        SuitIcon(card.suit, size: 13, color: color),
      ],
    );
    final children = <Widget>[
      Positioned(left: 4, top: 5, child: SizedBox(width: 20, child: corner)),
      Positioned(
        right: 4,
        bottom: 5,
        child: SizedBox(width: 20, child: Transform.rotate(angle: 3.14159265, child: corner)),
      ),
    ];
    final v = card.rank.value;
    if (v >= 2 && v <= 10) {
      for (final (x, y, flip) in _pips[v]!) {
        children.add(
          Positioned(
            left: x - 9,
            top: y - 10,
            child: SuitIcon(card.suit, size: 19, color: color, flip: flip),
          ),
        );
      }
    } else if (card.rank == Rank.ace) {
      children.add(
        Center(
          child: SuitIcon(card.suit, size: card.suit == Suit.spades ? 52 : 42, color: color),
        ),
      );
    } else {
      children.add(
        Positioned(
          left: 22,
          top: 22,
          right: 22,
          bottom: 22,
          child: Container(
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.07),
              border: Border.all(color: color.withValues(alpha: 0.6), width: 1.5),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                SuitIcon(card.suit, size: 16, color: color),
                Text(
                  label,
                  style: TextStyle(color: color, fontSize: 40, fontWeight: FontWeight.w900, fontFamily: 'serif', height: 1),
                ),
                Text(
                  card.rank.name2.toUpperCase(),
                  style: TextStyle(color: color, fontSize: 8, fontWeight: FontWeight.w700, letterSpacing: 1),
                ),
                SuitIcon(card.suit, size: 16, color: color, flip: true),
              ],
            ),
          ),
        ),
      );
    }
    return Stack(children: children);
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BackPainter(), size: const Size(_w, _h));
}

class _BackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final inner = RRect.fromRectAndRadius(Rect.fromLTWH(7, 7, size.width - 14, size.height - 14), const Radius.circular(5));
    canvas.drawRRect(inner, Paint()..color = const Color(0xFF8E1B1B));
    canvas.save();
    canvas.clipRRect(inner);
    final line = Paint()
      ..color = const Color(0x66FFD54F)
      ..strokeWidth = 1.2;
    for (double d = -size.height; d < size.width + size.height; d += 9) {
      canvas.drawLine(Offset(d, 0), Offset(d + size.height, size.height), line);
      canvas.drawLine(Offset(d, size.height), Offset(d + size.height, 0), line);
    }
    canvas.restore();
    canvas.drawRRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFFFFD54F)
        ..strokeWidth = 2,
    );
    final c = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(c, 16, Paint()..color = const Color(0xFF8E1B1B));
    canvas.drawCircle(
      c,
      16,
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFFFFD54F)
        ..strokeWidth = 2,
    );
    canvas.save();
    canvas.translate(c.dx - 10, c.dy - 10);
    canvas.scale(20, 20);
    canvas.drawPath(suitPath(Suit.spades), Paint()..color = const Color(0xFFFFD54F));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Overlapping row of cards that fits the available width.
class CardRow extends StatelessWidget {
  const CardRow({
    super.key,
    required this.cards,
    this.cardWidth = 64,
    this.maxOverlap = 0.7,
    this.faceUp = true,
    this.selected = const {},
    this.enabled,
    this.onTap,
    this.alignment = MainAxisAlignment.center,
  });

  final List<PlayingCard?> cards;
  final double cardWidth;
  final double maxOverlap;
  final bool faceUp;
  final Set<PlayingCard> selected;
  final bool Function(PlayingCard)? enabled;
  final void Function(PlayingCard)? onTap;
  final MainAxisAlignment alignment;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final n = cards.length;
        if (n == 0) return SizedBox(height: cardWidth * 1.4);
        final avail = box.maxWidth.isFinite ? box.maxWidth : n * cardWidth;
        var w = cardWidth;
        double stepFor(double cw) => n == 1 ? 0 : ((avail - cw) / (n - 1)).clamp(0, cw + 4).toDouble();
        var step = stepFor(w);
        if (n > 1 && step < w * (1 - maxOverlap)) {
          // Shrink the cards so they fit with the maximum allowed overlap.
          w = (avail / (1 + (n - 1) * (1 - maxOverlap))).clamp(24, cardWidth).toDouble();
          step = stepFor(w);
        }
        final total = n == 1 ? w : w + step * (n - 1);
        final h = w * 1.4 + w * 0.2;
        return SizedBox(
          height: h,
          width: avail,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < n; i++)
                Positioned(
                  left: (alignment == MainAxisAlignment.center ? (avail - total) / 2 : 0) + i * step,
                  top: w * 0.2,
                  child: PlayingCardView(
                    card: cards[i],
                    width: w,
                    faceUp: faceUp && cards[i] != null,
                    selected: cards[i] != null && selected.contains(cards[i]),
                    dimmed: cards[i] != null && enabled != null && !enabled!(cards[i]!),
                    onTap: (cards[i] != null && onTap != null && (enabled == null || enabled!(cards[i]!))) ? () => onTap!(cards[i]!) : null,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Parses a space-separated card code string for lessons ("AS 10H").
List<PlayingCard> cardsFromCodes(String codes) => codes.trim().isEmpty ? const [] : PlayingCard.parseList(codes);
