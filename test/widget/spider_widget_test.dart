import 'package:flutter/material.dart' hide Card;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_patience/core/card.dart';
import 'package:open_patience/core/game_registry.dart';
import 'package:open_patience/core/game_state.dart';
import 'package:open_patience/core/games/spider.dart';
import 'package:open_patience/persistence/records_repository.dart';
import 'package:open_patience/persistence/shared_prefs_records_repository.dart';
import 'package:open_patience/presentation/bloc/game_bloc.dart';
import 'package:open_patience/presentation/card_view.dart';
import 'package:open_patience/ui/game_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<RecordsRepository> _repo() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  return SharedPrefsRecordsRepository(await SharedPreferences.getInstance());
}

Future<GameBloc> _pumpSpider(
  WidgetTester tester,
  Size size, {
  String variant = GameRegistry.spiderSuit1,
  GameState? state,
}) async {
  final RecordsRepository repo = await _repo();
  final GameBloc bloc = GameBloc(
    variant: variant,
    repository: repo,
    seed: 42,
    state: state ?? GameState.newGame(GameRegistry.rulesFor(variant), seed: 42),
  );
  addTearDown(bloc.close);

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, disableAnimations: true),
      child: MaterialApp(
        home: BlocProvider<GameBloc>.value(
          value: bloc,
          child: const GameScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return bloc;
}

void main() {
  testWidgets(
    '1-suit Spider renders 104 cards with unique keys on phone portrait and deals a row on stock tap',
    (WidgetTester tester) async {
      final GameBloc bloc = await _pumpSpider(tester, const Size(390, 780));

      expect(tester.takeException(), isNull);
      expect(bloc.state.state.pileAt(SpiderRules.stockIndex).length, 50);

      // Tap the stock card (top-left face-down card) to deal 10 cards.
      final Finder stockCard = find
          .byWidgetPredicate((Widget w) => w is CardFace && !w.card.faceUp)
          .first;
      await tester.tap(stockCard);
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(bloc.state.state.pileAt(SpiderRules.stockIndex).length, 40);
      expect(bloc.state.state.moveCount, 1);

      // Undo reverts the entire 10-card row deal in one tap.
      await tester.tap(find.byTooltip('Undo'));
      await tester.pumpAndSettle();
      expect(bloc.state.state.pileAt(SpiderRules.stockIndex).length, 50);
      expect(bloc.state.state.moveCount, 0);
    },
  );

  testWidgets(
    'Spider on tablet landscape uses stacked top row so cards stay large',
    (WidgetTester tester) async {
      await _pumpSpider(tester, const Size(960, 600));

      expect(tester.takeException(), isNull);
      final Size cardSize = tester.getSize(find.byType(CardFace).first);
      expect(cardSize.width, greaterThanOrEqualTo(85));
    },
  );

  testWidgets('Spider tap-to-move completes a K..A run and reaches win state', (
    WidgetTester tester,
  ) async {
    final GameState almostWon = GameState.newGame(
      SpiderRules(suitCount: 1),
      seed: 1,
      almostWon: true,
    );
    final GameBloc bloc = await _pumpSpider(
      tester,
      const Size(390, 780),
      state: almostWon,
    );

    final Card ace = almostWon.pileAt(SpiderRules.firstTableau + 1).topCard!;
    final Card two = almostWon.pileAt(SpiderRules.firstTableau).topCard!;
    final Finder aceFinder = find.byWidgetPredicate(
      (Widget w) => w is CardFace && w.card == ace,
    );
    final Finder twoFinder = find.byWidgetPredicate(
      (Widget w) => w is CardFace && w.card == two,
    );
    await tester.tap(aceFinder);
    await tester.pump();
    await tester.tap(twoFinder);
    await tester.pumpAndSettle();

    expect(bloc.rules.isWon(bloc.state.state), isTrue);
  });
}
