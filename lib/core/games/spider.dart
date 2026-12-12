import '../card.dart';
import '../deck.dart';
import '../game_rules.dart';
import '../game_state.dart';
import '../move.dart';
import '../pile.dart';

/// Spider solitaire, supporting 1-suit, 2-suit, and 4-suit variants via
/// [suitCount].
///
/// Pile layout (canonical index order):
/// * `0`       — stock (50 cards, dealt 10 at a time onto the tableau)
/// * `1`..`8`  — eight foundations (each holds one completed K..A suit run)
/// * `9`..`18` — ten tableau columns (first 4 get 6 cards, last 6 get 5 cards)
class SpiderRules implements GameRules {
  SpiderRules({this.suitCount = 1})
    : assert(
        suitCount == 1 || suitCount == 2 || suitCount == 4,
        'suitCount must be 1, 2, or 4',
      );

  static const int stockIndex = 0;
  static const int firstFoundation = 1;
  static const int foundationCount = 8;
  static const int firstTableau = 9;
  static const int tableauCount = 10;

  final int suitCount;

  @override
  String get id => 'spider-suit$suitCount';

  @override
  int get openingMaxTableau => 6;

  @override
  Deck createDeck() => Deck.spider(suitCount);

  @override
  List<Pile> deal(Deck deck) {
    final List<Pile> piles = <Pile>[
      Pile(kind: PileKind.stock),
      for (int i = 0; i < foundationCount; i++) Pile(kind: PileKind.foundation),
    ];
    for (int col = 0; col < tableauCount; col++) {
      final int count = col < 4 ? 6 : 5;
      final List<Card> dealt = deck.deal(count);
      final List<Card> column = <Card>[
        for (int i = 0; i < dealt.length; i++)
          i == dealt.length - 1 ? dealt[i].faceUpCard : dealt[i].faceDownCard,
      ];
      piles.add(Pile(kind: PileKind.tableau, cards: column));
    }
    piles[stockIndex] = Pile(
      kind: PileKind.stock,
      cards: deck.deal(deck.length).map((Card c) => c.faceDownCard).toList(),
    );
    return piles;
  }

  @override
  List<Pile> dealAlmostWon() {
    List<Card> fullRun(Suit suit, int deckId) => <Card>[
      for (int rank = kingRank; rank >= aceRank; rank--)
        Card(suit: suit, rank: rank, faceUp: true, deckId: deckId),
    ];
    final List<Suit> suits = switch (suitCount) {
      1 => const <Suit>[Suit.spades],
      2 => const <Suit>[Suit.spades, Suit.hearts],
      _ => Suit.values,
    };
    final List<Pile> piles = <Pile>[Pile(kind: PileKind.stock)];
    // Fill 7 foundations with completed runs; leave the 8th one move away.
    for (int i = 0; i < foundationCount - 1; i++) {
      final Suit suit = suits[i % suits.length];
      final int deckId = i ~/ suits.length;
      piles.add(Pile(kind: PileKind.foundation, cards: fullRun(suit, deckId)));
    }
    piles.add(Pile(kind: PileKind.foundation));

    final Suit lastSuit = suits[(foundationCount - 1) % suits.length];
    final int lastDeckId = (foundationCount - 1) ~/ suits.length;
    piles.add(
      Pile(
        kind: PileKind.tableau,
        cards: <Card>[
          for (int rank = kingRank; rank >= 2; rank--)
            Card(suit: lastSuit, rank: rank, faceUp: true, deckId: lastDeckId),
        ],
      ),
    );
    piles.add(
      Pile(
        kind: PileKind.tableau,
        cards: <Card>[
          Card(suit: lastSuit, rank: aceRank, faceUp: true, deckId: lastDeckId),
        ],
      ),
    );
    for (int col = 2; col < tableauCount; col++) {
      piles.add(Pile(kind: PileKind.tableau));
    }
    return piles;
  }

  @override
  bool isLegalMove(
    GameState state,
    int fromPile,
    List<Card> cards,
    int toPile,
  ) {
    if (cards.isEmpty || !_isSameSuitDescending(cards)) {
      return false;
    }
    final Pile dest = state.pileAt(toPile);
    if (dest.kind != PileKind.tableau) {
      return false;
    }
    if (dest.isEmpty) {
      return true;
    }
    final Card top = dest.topCard!;
    return top.faceUp && top.rank == cards.first.rank + 1;
  }

  @override
  bool canPickUp(GameState state, int fromPile, int cardIndex) {
    if (fromPile < 0 || fromPile >= state.piles.length) {
      return false;
    }
    final Pile source = state.pileAt(fromPile);
    if (source.isEmpty || cardIndex < 0 || cardIndex >= source.length) {
      return false;
    }
    if (source.kind != PileKind.tableau) {
      return false;
    }
    return _isSameSuitDescending(source.cards.sublist(cardIndex));
  }

  @override
  bool isWon(GameState state) {
    for (int i = firstFoundation; i < firstFoundation + foundationCount; i++) {
      if (state.pileAt(i).length != kingRank) {
        return false;
      }
    }
    return true;
  }

  @override
  List<int> autoTargets(GameState state, int fromPile, {int? cardIndex}) {
    final Pile source = state.pileAt(fromPile);
    if (source.isEmpty) {
      return const <int>[];
    }
    final int index = cardIndex ?? source.length - 1;
    if (index < 0 || index >= source.length) {
      return const <int>[];
    }
    final List<Card> moving = source.cards.sublist(index);
    if (!_isSameSuitDescending(moving)) {
      return const <int>[];
    }
    final List<int> sameSuit = <int>[];
    final List<int> otherSuit = <int>[];
    final List<int> emptyCols = <int>[];
    for (int to = firstTableau; to < firstTableau + tableauCount; to++) {
      if (to == fromPile) {
        continue;
      }
      if (!isLegalMove(state, fromPile, moving, to)) {
        continue;
      }
      final Pile dest = state.pileAt(to);
      if (dest.isEmpty) {
        emptyCols.add(to);
      } else if (dest.topCard!.suit == moving.first.suit) {
        sameSuit.add(to);
      } else {
        otherSuit.add(to);
      }
    }
    return <int>[...sameSuit, ...otherSuit, ...emptyCols];
  }

  @override
  int maxMovable(GameState state, {int? toPile}) => kingRank;

  @override
  Move? advanceStock(GameState state) {
    final Pile stock = state.pileAt(stockIndex);
    if (stock.isEmpty) {
      return null;
    }
    final int dealCount = stock.length < tableauCount
        ? stock.length
        : tableauCount;
    // Deal from the physical top of the stock (end of list) across tableau
    // columns 0..dealCount-1, one face-up card per column.
    final List<Move> steps = <Move>[];
    for (int i = 0; i < dealCount; i++) {
      final Card card = stock.cards[stock.length - 1 - i].faceUpCard;
      steps.add(
        Move(
          fromPile: stockIndex,
          toPile: firstTableau + i,
          cards: <Card>[card],
          flipMovedCards: true,
        ),
      );
    }
    return steps.first.copyWith(followUps: steps.sublist(1));
  }

  @override
  List<Move> completionMoves(GameState state) {
    final List<Move> moves = <Move>[];
    int nextFoundation = _nextEmptyFoundation(state, firstFoundation);
    if (nextFoundation < 0) {
      return moves;
    }
    for (int col = firstTableau; col < firstTableau + tableauCount; col++) {
      final Pile pile = state.pileAt(col);
      if (pile.length < kingRank) {
        continue;
      }
      final List<Card> tail = pile.topN(kingRank);
      if (tail.first.rank == kingRank &&
          tail.last.rank == aceRank &&
          _isSameSuitDescending(tail)) {
        moves.add(Move(fromPile: col, toPile: nextFoundation, cards: tail));
        nextFoundation = _nextEmptyFoundation(state, nextFoundation + 1);
        if (nextFoundation < 0) {
          break;
        }
      }
    }
    return moves;
  }

  static int _nextEmptyFoundation(GameState state, int startIndex) {
    for (int i = startIndex; i < firstFoundation + foundationCount; i++) {
      if (state.pileAt(i).isEmpty) {
        return i;
      }
    }
    return -1;
  }

  static bool _isSameSuitDescending(List<Card> cards) {
    if (cards.isEmpty || !cards.first.faceUp) {
      return false;
    }
    for (int i = 1; i < cards.length; i++) {
      final Card prev = cards[i - 1];
      final Card curr = cards[i];
      if (!curr.faceUp ||
          curr.suit != prev.suit ||
          curr.rank != prev.rank - 1) {
        return false;
      }
    }
    return true;
  }
}
