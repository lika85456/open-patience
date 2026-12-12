import 'dart:math';

import 'card.dart';

/// A mutable stack of cards used only during dealing.
///
/// Randomness is *injected*: [shuffle] takes a caller-supplied [Random] so a
/// seed fully determines the deal. Nothing in this class ever reaches for
/// global randomness — that guarantee is what makes deals reproducible and
/// tests deterministic.
class Deck {
  Deck(List<Card> cards) : _cards = List<Card>.of(cards);

  /// A standard 52-card deck in a fixed suit-major, ascending-rank order.
  /// Cards are face down by default; dealing decides final orientation.
  factory Deck.standard({bool faceUp = false}) {
    final List<Card> cards = <Card>[];
    for (final Suit suit in Suit.values) {
      for (int rank = aceRank; rank <= kingRank; rank++) {
        cards.add(Card(suit: suit, rank: rank, faceUp: faceUp));
      }
    }
    return Deck(cards);
  }

  /// A 104-card Spider deck (8 complete Ace..King runs) across [suitCount]
  /// suits (`1` = spades, `2` = spades + hearts, `4` = all four suits). Each
  /// duplicate suit run gets a distinct [Card.deckId] so every card keeps a
  /// unique identity for animations and undo.
  factory Deck.spider(int suitCount, {bool faceUp = false}) {
    final List<Suit> suits = switch (suitCount) {
      1 => const <Suit>[Suit.spades],
      2 => const <Suit>[Suit.spades, Suit.hearts],
      4 => Suit.values,
      _ => throw ArgumentError.value(
        suitCount,
        'suitCount',
        'must be 1, 2, or 4',
      ),
    };
    final int copiesPerSuit = 8 ~/ suits.length;
    final List<Card> cards = <Card>[];
    for (int copy = 0; copy < copiesPerSuit; copy++) {
      for (final Suit suit in suits) {
        for (int rank = aceRank; rank <= kingRank; rank++) {
          cards.add(Card(suit: suit, rank: rank, faceUp: faceUp, deckId: copy));
        }
      }
    }
    return Deck(cards);
  }

  final List<Card> _cards;

  int get length => _cards.length;

  bool get isEmpty => _cards.isEmpty;

  /// An immutable view of the current card order.
  List<Card> get cards => List<Card>.unmodifiable(_cards);

  /// In-place Fisher-Yates shuffle driven entirely by [random].
  void shuffle(Random random) {
    for (int i = _cards.length - 1; i > 0; i--) {
      final int j = random.nextInt(i + 1);
      final Card tmp = _cards[i];
      _cards[i] = _cards[j];
      _cards[j] = tmp;
    }
  }

  /// Removes and returns the top [n] cards (from the end of the deck).
  List<Card> deal(int n) {
    if (n < 0 || n > _cards.length) {
      throw RangeError('Cannot deal $n cards from a deck of ${_cards.length}');
    }
    final List<Card> dealt = _cards.sublist(_cards.length - n);
    _cards.removeRange(_cards.length - n, _cards.length);
    return dealt;
  }

  /// Removes and returns the single top card.
  Card dealOne() => deal(1).first;
}
