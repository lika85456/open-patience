import 'game_rules.dart';
import 'games/freecell.dart';
import 'games/klondike.dart';
import 'games/spider.dart';

/// Maps a stable variant id to a fresh [GameRules] instance. Adding a variant
/// is a new `games/` file plus one case here — never a change to [GameState],
/// [Move] or any widget.
class GameRegistry {
  const GameRegistry._();

  static const String klondikeDraw1 = 'klondike-draw1';
  static const String klondikeDraw3 = 'klondike-draw3';
  static const String freecell = 'freecell';
  static const String freecellCells2 = 'freecell-cells2';
  static const String freecellCells6 = 'freecell-cells6';
  static const String spiderSuit1 = 'spider-suit1';
  static const String spiderSuit2 = 'spider-suit2';
  static const String spiderSuit4 = 'spider-suit4';

  /// All known variant ids, in menu order.
  static const List<String> ids = <String>[
    klondikeDraw1,
    klondikeDraw3,
    freecell,
    freecellCells2,
    freecellCells6,
    spiderSuit1,
    spiderSuit2,
    spiderSuit4,
  ];

  /// A fresh rules instance for [id]. Throws [ArgumentError] for an unknown id
  /// — that is a programmer error, not expected runtime input.
  static GameRules rulesFor(String id) {
    switch (id) {
      case klondikeDraw1:
        return KlondikeRules(drawCount: 1);
      case klondikeDraw3:
        return KlondikeRules(drawCount: 3);
      case freecell:
        return FreecellRules();
      case freecellCells2:
        return FreecellRules(freecellCount: 2);
      case freecellCells6:
        return FreecellRules(freecellCount: 6);
      case spiderSuit1:
        return SpiderRules(suitCount: 1);
      case spiderSuit2:
        return SpiderRules(suitCount: 2);
      case spiderSuit4:
        return SpiderRules(suitCount: 4);
      default:
        throw ArgumentError.value(id, 'id', 'Unknown variant');
    }
  }
}
