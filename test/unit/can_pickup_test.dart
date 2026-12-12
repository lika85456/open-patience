import 'package:flutter_test/flutter_test.dart';
import 'package:open_patience/core/card.dart';
import 'package:open_patience/core/game_state.dart';
import 'package:open_patience/core/games/freecell.dart';
import 'package:open_patience/core/games/klondike.dart';
import 'package:open_patience/core/games/spider.dart';
import 'package:open_patience/core/pile.dart';

Card _up(Suit s, int r) => Card(suit: s, rank: r, faceUp: true);
Card _down(Suit s, int r) => Card(suit: s, rank: r);

void main() {
  group('KlondikeRules.canPickUp', () {
    final KlondikeRules rules = KlondikeRules();

    test('allows waste top, foundation top, and valid tableau runs', () {
      final GameState state = GameState(
        piles: <Pile>[
          Pile(kind: PileKind.stock, cards: <Card>[_down(Suit.spades, 2)]),
          Pile(
            kind: PileKind.waste,
            cards: <Card>[_up(Suit.clubs, 3), _up(Suit.hearts, 4)],
          ),
          Pile(kind: PileKind.foundation, cards: <Card>[_up(Suit.spades, 1)]),
          Pile(kind: PileKind.foundation),
          Pile(kind: PileKind.foundation),
          Pile(kind: PileKind.foundation),
          Pile(
            kind: PileKind.tableau,
            cards: <Card>[
              _down(Suit.clubs, 9),
              _up(Suit.spades, 8),
              _up(Suit.hearts, 7),
            ],
          ),
          for (int i = 0; i < 6; i++) Pile(kind: PileKind.tableau),
        ],
      );

      expect(rules.canPickUp(state, KlondikeRules.stockIndex, 0), isFalse);
      expect(rules.canPickUp(state, KlondikeRules.wasteIndex, 0), isFalse);
      expect(rules.canPickUp(state, KlondikeRules.wasteIndex, 1), isTrue);
      expect(rules.canPickUp(state, KlondikeRules.firstFoundation, 0), isTrue);
      expect(rules.canPickUp(state, KlondikeRules.firstTableau, 0), isFalse);
      expect(rules.canPickUp(state, KlondikeRules.firstTableau, 1), isTrue);
      expect(rules.canPickUp(state, KlondikeRules.firstTableau, 2), isTrue);
    });
  });

  group('FreecellRules.canPickUp', () {
    final FreecellRules rules = FreecellRules();

    test('respects maxMovable supermove capacity', () {
      // All 4 free cells occupied and no empty tableau columns => maxMovable = 1.
      final GameState tight = GameState(
        piles: <Pile>[
          for (int i = 0; i < 4; i++)
            Pile(
              kind: PileKind.freecell,
              cards: <Card>[_up(Suit.clubs, i + 2)],
            ),
          for (int i = 0; i < 4; i++) Pile(kind: PileKind.foundation),
          Pile(
            kind: PileKind.tableau,
            cards: <Card>[_up(Suit.spades, 8), _up(Suit.hearts, 7)],
          ),
          for (int i = 0; i < 7; i++)
            Pile(
              kind: PileKind.tableau,
              cards: <Card>[_up(Suit.diamonds, i + 2)],
            ),
        ],
      );

      expect(rules.canPickUp(tight, 0, 0), isTrue); // free cell top
      expect(rules.canPickUp(tight, rules.firstTableau, 1), isTrue);
      expect(
        rules.canPickUp(tight, rules.firstTableau, 0),
        isFalse,
        reason: '2-card run exceeds maxMovable(1)',
      );
    });
  });

  group('SpiderRules.canPickUp', () {
    final SpiderRules rules = SpiderRules(suitCount: 2);

    test('allows only same-suit descending tableau runs', () {
      final GameState state = GameState(
        piles: <Pile>[
          Pile(kind: PileKind.stock, cards: <Card>[_down(Suit.spades, 2)]),
          Pile(
            kind: PileKind.foundation,
            cards: <Card>[
              for (int r = kingRank; r >= aceRank; r--) _up(Suit.spades, r),
            ],
          ),
          for (int i = 1; i < SpiderRules.foundationCount; i++)
            Pile(kind: PileKind.foundation),
          Pile(
            kind: PileKind.tableau,
            cards: <Card>[
              _up(Suit.hearts, 9),
              _up(Suit.spades, 8),
              _up(Suit.spades, 7),
            ],
          ),
          for (int i = 1; i < SpiderRules.tableauCount; i++)
            Pile(kind: PileKind.tableau),
        ],
      );

      expect(rules.canPickUp(state, SpiderRules.stockIndex, 0), isFalse);
      expect(rules.canPickUp(state, SpiderRules.firstFoundation, 12), isFalse);
      // 9♥ -> 8♠ -> 7♠ is mixed suit, so index 0 is not movable, while 8♠ -> 7♠ is.
      expect(rules.canPickUp(state, SpiderRules.firstTableau, 0), isFalse);
      expect(rules.canPickUp(state, SpiderRules.firstTableau, 1), isTrue);
      expect(rules.canPickUp(state, SpiderRules.firstTableau, 2), isTrue);
    });
  });
}
