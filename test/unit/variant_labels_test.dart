import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_patience/l10n/app_strings.dart';
import 'package:open_patience/ui/variant_labels.dart';

void main() {
  test('variantTitle covers all variants', () {
    expect(variantTitle('klondike-draw1'), 'Klondike (Draw 1)');
    expect(variantTitle('klondike-draw3'), 'Klondike (Draw 3)');
    expect(variantTitle('freecell'), 'FreeCell');
    expect(variantTitle('freecell-cells2'), 'FreeCell (2 cells)');
    expect(variantTitle('freecell-cells6'), 'FreeCell (6 cells)');
    expect(variantTitle('spider-suit1'), 'Spider (1 suit)');
    expect(variantTitle('spider-suit2'), 'Spider (2 suits)');
    expect(variantTitle('spider-suit4'), 'Spider (4 suits)');
    const AppStrings cs = AppStrings(Locale('cs'));
    expect(variantTitle('spider-suit1', cs), 'Spider (1 barva)');
    expect(variantTitle('spider-suit2', cs), 'Spider (2 barvy)');
    expect(variantTitle('spider-suit4', cs), 'Spider (4 barvy)');
  });

  test('gameTitle names each game', () {
    expect(gameTitle('klondike'), 'Klondike');
    expect(gameTitle('freecell'), 'FreeCell');
    expect(gameTitle('spider'), 'Spider');
  });

  test('variantShortLabel and descriptor are defined per variant', () {
    expect(variantShortLabel('klondike-draw1'), 'Draw 1');
    expect(variantShortLabel('freecell'), 'Classic · 4 cells');
    expect(variantShortLabel('freecell-cells2'), '2 cells · hard');
    expect(variantShortLabel('freecell-cells6'), '6 cells · relaxed');
    expect(variantShortLabel('spider-suit1'), '1 suit · easy');
    expect(variantShortLabel('spider-suit2'), '2 suits · medium');
    expect(variantShortLabel('spider-suit4'), '4 suits · hard');
    expect(variantDescriptor('freecell'), isNotEmpty);
    expect(variantDescriptor('spider-suit1'), isNotEmpty);
  });
}
