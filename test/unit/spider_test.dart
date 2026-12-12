import 'package:flutter_test/flutter_test.dart';
import 'package:open_patience/core/card.dart';
import 'package:open_patience/core/deck.dart';
import 'package:open_patience/core/game_state.dart';
import 'package:open_patience/core/games/spider.dart';
import 'package:open_patience/core/move.dart';
import 'package:open_patience/core/pile.dart';

Card _up(Suit s, int r, [int deckId = 0]) =>
    Card(suit: s, rank: r, faceUp: true, deckId: deckId);

Card _down(Suit s, int r, [int deckId = 0]) =>
    Card(suit: s, rank: r, faceUp: false, deckId: deckId);

GameState _spiderBoard({
  List<Card> stock = const <Card>[],
  List<List<Card>> foundations = const <List<Card>>[],
  List<List<Card>> tableau = const <List<Card>>[],
}) {
  return GameState(
    piles: <Pile>[
      Pile(kind: PileKind.stock, cards: stock),
      for (int i = 0; i < SpiderRules.foundationCount; i++)
        Pile(
          kind: PileKind.foundation,
          cards: i < foundations.length ? foundations[i] : const <Card>[],
        ),
      for (int i = 0; i < SpiderRules.tableauCount; i++)
        Pile(
          kind: PileKind.tableau,
          cards: i < tableau.length ? tableau[i] : const <Card>[],
        ),
    ],
  );
}

void main() {
  group('Deck.spider', () {
    test('creates 104 cards with unique (suit, rank, deckId) identities', () {
      for (final int suits in <int>[1, 2, 4]) {
        final Deck deck = Deck.spider(suits);
        expect(deck.length, 104);
        final Set<(Suit, int, int)> ids = <(Suit, int, int)>{
          for (final Card c in deck.cards) (c.suit, c.rank, c.deckId),
        };
        expect(ids.length, 104);
        expect(deck.cards.map((Card c) => c.suit).toSet().length, suits);
      }
    });
  });

  group('SpiderRules deal', () {
    test('deals 54 cards to 10 tableau columns and 50 to stock', () {
      final SpiderRules rules = SpiderRules(suitCount: 1);
      final GameState game = GameState.newGame(rules, seed: 42);

      expect(game.piles.length, 19);
      expect(game.pileAt(SpiderRules.stockIndex).length, 50);
      for (int i = 0; i < SpiderRules.foundationCount; i++) {
        expect(game.pileAt(SpiderRules.firstFoundation + i).isEmpty, isTrue);
      }
      for (int col = 0; col < SpiderRules.tableauCount; col++) {
        final Pile pile = game.pileAt(SpiderRules.firstTableau + col);
        expect(pile.length, col < 4 ? 6 : 5);
        for (int i = 0; i < pile.length - 1; i++) {
          expect(pile.cards[i].faceUp, isFalse);
        }
        expect(pile.topCard!.faceUp, isTrue);
      }
    });

    test('deal is deterministic for the same seed', () {
      final SpiderRules rules = SpiderRules(suitCount: 2);
      final GameState a = GameState.newGame(rules, seed: 7);
      final GameState b = GameState.newGame(rules, seed: 7);
      expect(a, b);
    });
  });

  group('SpiderRules moves', () {
    final SpiderRules rules = SpiderRules(suitCount: 2);

    test('allows stacking any suit onto one rank higher', () {
      final GameState state = _spiderBoard(
        tableau: <List<Card>>[
          <Card>[_up(Suit.hearts, 7)],
          <Card>[_up(Suit.spades, 8)],
        ],
      );
      expect(
        rules.isLegalMove(state, SpiderRules.firstTableau, <Card>[
          _up(Suit.hearts, 7),
        ], SpiderRules.firstTableau + 1),
        isTrue,
      );
    });

    test('only allows moving a descending same-suit run together', () {
      final GameState state = _spiderBoard(
        tableau: <List<Card>>[
          <Card>[_up(Suit.spades, 7), _up(Suit.spades, 6)],
          <Card>[_up(Suit.spades, 7), _up(Suit.hearts, 6)],
          <Card>[_up(Suit.hearts, 8)],
        ],
      );
      expect(
        rules.isLegalMove(state, SpiderRules.firstTableau, <Card>[
          _up(Suit.spades, 7),
          _up(Suit.spades, 6),
        ], SpiderRules.firstTableau + 2),
        isTrue,
      );
      expect(
        rules.isLegalMove(state, SpiderRules.firstTableau + 1, <Card>[
          _up(Suit.spades, 7),
          _up(Suit.hearts, 6),
        ], SpiderRules.firstTableau + 2),
        isFalse,
      );
    });

    test('allows placing any valid run onto an empty tableau column', () {
      final GameState state = _spiderBoard(
        tableau: <List<Card>>[
          <Card>[_up(Suit.spades, 5), _up(Suit.spades, 4)],
          const <Card>[],
        ],
      );
      expect(
        rules.isLegalMove(state, SpiderRules.firstTableau, <Card>[
          _up(Suit.spades, 5),
          _up(Suit.spades, 4),
        ], SpiderRules.firstTableau + 1),
        isTrue,
      );
    });

    test('rejects direct manual drops onto foundations', () {
      final GameState state = _spiderBoard(
        tableau: <List<Card>>[
          <Card>[_up(Suit.spades, aceRank)],
        ],
      );
      expect(
        rules.isLegalMove(state, SpiderRules.firstTableau, <Card>[
          _up(Suit.spades, aceRank),
        ], SpiderRules.firstFoundation),
        isFalse,
      );
    });

    test('autoTargets prefers same-suit target before mixed-suit or empty', () {
      final GameState state = _spiderBoard(
        tableau: <List<Card>>[
          <Card>[_up(Suit.spades, 7)],
          const <Card>[],
          <Card>[_up(Suit.hearts, 8)],
          <Card>[_up(Suit.spades, 8)],
        ],
      );
      final List<int> targets = rules.autoTargets(
        state,
        SpiderRules.firstTableau,
      );
      expect(targets.first, SpiderRules.firstTableau + 3);
      expect(targets[1], SpiderRules.firstTableau + 2);
      expect(targets[2], SpiderRules.firstTableau + 1);
    });
  });

  group('SpiderRules stock deal and undo', () {
    final SpiderRules rules = SpiderRules(suitCount: 1);

    test(
      'advanceStock deals one face-up card to each of the 10 columns and undoes atomically',
      () {
        final GameState game = GameState.newGame(rules, seed: 11);
        final GameState before = game.copy();

        final Move? deal = rules.advanceStock(game);
        expect(deal, isNotNull);
        game.applyMove(deal!, rules: rules);

        expect(game.moveCount, 1);
        expect(game.pileAt(SpiderRules.stockIndex).length, 40);
        for (int col = 0; col < SpiderRules.tableauCount; col++) {
          final Pile p = game.pileAt(SpiderRules.firstTableau + col);
          expect(p.length, (col < 4 ? 6 : 5) + 1);
          expect(p.topCard!.faceUp, isTrue);
        }

        game.undo();
        expect(game, before);
        expect(game.moveCount, 0);

        game.redo();
        expect(game.pileAt(SpiderRules.stockIndex).length, 40);
        expect(game.moveCount, 1);
      },
    );
  });

  group('SpiderRules auto-complete run and win', () {
    final SpiderRules rules = SpiderRules(suitCount: 1);

    test(
      'completing a K..A same-suit run sweeps it to foundation, flips under-card, and undoes atomically',
      () {
        final List<Card> kToTwo = <Card>[
          _down(Suit.spades, 5, 1),
          for (int r = kingRank; r >= 2; r--) _up(Suit.spades, r, 0),
        ];
        final GameState game = _spiderBoard(
          tableau: <List<Card>>[
            kToTwo,
            <Card>[_up(Suit.spades, aceRank, 0)],
          ],
        );
        final GameState before = game.copy();

        final bool moved = game.tryMove(
          Move(
            fromPile: SpiderRules.firstTableau + 1,
            toPile: SpiderRules.firstTableau,
            cards: <Card>[_up(Suit.spades, aceRank, 0)],
          ),
          rules,
        );
        expect(moved, isTrue);
        expect(game.pileAt(SpiderRules.firstFoundation).length, 13);
        expect(game.pileAt(SpiderRules.firstTableau).length, 1);
        expect(game.pileAt(SpiderRules.firstTableau).topCard!.faceUp, isTrue);
        expect(game.moveCount, 1);

        // JSON round-trip preserves compound move history and deckIds.
        final GameState roundTripped = GameState.fromJson(game.toJson());
        expect(roundTripped, game);
        roundTripped.undo();
        expect(roundTripped, before);

        game.undo();
        expect(game, before);
        expect(game.pileAt(SpiderRules.firstFoundation).isEmpty, isTrue);
        expect(
          game.pileAt(SpiderRules.firstTableau).cards.first.faceUp,
          isFalse,
        );

        game.redo();
        expect(game.pileAt(SpiderRules.firstFoundation).length, 13);
        expect(game.pileAt(SpiderRules.firstTableau).topCard!.faceUp, isTrue);
      },
    );

    test('dealAlmostWon reaches won in one move', () {
      final GameState game = GameState.newGame(rules, seed: 1, almostWon: true);
      expect(rules.isWon(game), isFalse);

      final bool moved = game.tryMove(
        Move(
          fromPile: SpiderRules.firstTableau + 1,
          toPile: SpiderRules.firstTableau,
          cards: <Card>[game.pileAt(SpiderRules.firstTableau + 1).topCard!],
        ),
        rules,
      );
      expect(moved, isTrue);
      expect(rules.isWon(game), isTrue);
    });
  });
}
