import 'package:flutter/material.dart' hide Card;
import 'package:flutter_test/flutter_test.dart';
import 'package:open_patience/core/card.dart';
import 'package:open_patience/presentation/card_view.dart';
import 'package:open_patience/presentation/suit_pip.dart';

Future<void> _pumpCard(
  WidgetTester tester,
  Card card, {
  Size size = const Size(54.6, 93.9),
  double textScale = 1.3,
}) async {
  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: MaterialApp(
        home: Scaffold(
          body: Center(
            child: CardFace(card: card, size: size),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets(
    'jumbo card face puts rank and suit side by side in the top header strip',
    (WidgetTester tester) async {
      const Size size = Size(54.6, 93.9);
      await _pumpCard(
        tester,
        const Card(suit: Suit.hearts, rank: 10, faceUp: true),
        size: size,
      );

      expect(tester.takeException(), isNull);
      final Rect cardRect = tester.getRect(find.byType(CardFace));
      // Only one rank label: no upside-down duplicate at the bottom-right.
      final Finder rankFinder = find.text('10');
      expect(rankFinder, findsOneWidget);
      final Rect rankRect = tester.getRect(rankFinder);

      // Two suit pips: one in the top header, one giant in the lower body.
      final Finder pipFinder = find.byType(SuitPip);
      expect(pipFinder, findsNWidgets(2));
      final List<Rect> pipRects = <Rect>[
        tester.getRect(pipFinder.at(0)),
        tester.getRect(pipFinder.at(1)),
      ]..sort((Rect a, Rect b) => a.top.compareTo(b.top));

      final Rect headerPip = pipRects.first;
      final Rect bodyPip = pipRects.last;

      // Header rank and suit sit on the same horizontal row, rank left of suit.
      expect(headerPip.left, greaterThan(rankRect.left));
      expect((headerPip.center.dy - rankRect.center.dy).abs(), lessThan(8.0));

      // Both fit cleanly inside the top 40% of the card so fanned cards below
      // never cover the rank or the suit.
      final double stripBottom = cardRect.top + size.height * 0.40;
      expect(rankRect.bottom, lessThanOrEqualTo(stripBottom));
      expect(headerPip.bottom, lessThanOrEqualTo(stripBottom));

      // Header pip is large and legible (>= 44% of card width).
      expect(headerPip.width, greaterThanOrEqualTo(size.width * 0.44));

      // Body pip is giant (>= 86% of card width) and stays below the 44% fan
      // line so its top tip never peeks above the next covered card.
      expect(bodyPip.width, greaterThanOrEqualTo(size.width * 0.86));
      expect(
        bodyPip.top,
        greaterThanOrEqualTo(cardRect.top + size.height * 0.44),
      );
    },
  );

  testWidgets('center suit pip uses high contrast instead of a faint ghost', (
    WidgetTester tester,
  ) async {
    await _pumpCard(
      tester,
      const Card(suit: Suit.spades, rank: 9, faceUp: true),
    );

    final List<SuitPip> pips = tester
        .widgetList<SuitPip>(find.byType(SuitPip))
        .toList();
    expect(pips, hasLength(2));
    for (final SuitPip pip in pips) {
      expect(pip.color.a, greaterThanOrEqualTo(0.85));
    }
  });

  testWidgets('face-up card draws a border so stacked cards stay distinct', (
    WidgetTester tester,
  ) async {
    await _pumpCard(
      tester,
      const Card(suit: Suit.diamonds, rank: 7, faceUp: true),
    );

    final Container container = tester.widget<Container>(
      find.descendant(
        of: find.byType(CardFace),
        matching: find.byType(Container),
      ),
    );
    final BoxDecoration decoration = container.decoration! as BoxDecoration;
    expect(decoration.border, isNotNull);
  });
}
