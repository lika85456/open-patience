import 'package:flutter/material.dart' hide Card;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_patience/core/card.dart';
import 'package:open_patience/core/game_state.dart';
import 'package:open_patience/core/games/klondike.dart';
import 'package:open_patience/core/pile.dart';
import 'package:open_patience/persistence/shared_prefs_records_repository.dart';
import 'package:open_patience/presentation/bloc/game_bloc.dart';
import 'package:open_patience/presentation/bloc/game_bloc_state.dart';
import 'package:open_patience/presentation/board.dart';
import 'package:open_patience/presentation/card_view.dart';
import 'package:open_patience/presentation/sound/sound_cue.dart';
import 'package:open_patience/presentation/sound/sound_effects.dart';
import 'package:shared_preferences/shared_preferences.dart';

Card _up(Suit s, int r) => Card(suit: s, rank: r, faceUp: true);

Finder _cardFace(Suit s, int rank) => find.byWidgetPredicate(
  (Widget w) =>
      w is CardFace && w.card.suit == s && w.card.rank == rank && w.card.faceUp,
);

class _RecordingSound implements SoundEffects {
  final List<SoundCue> cues = <SoundCue>[];
  @override
  void play(SoundCue cue) => cues.add(cue);
}

Future<GameBloc> _pumpBoard(
  WidgetTester tester,
  GameState state, {
  SoundEffects sound = const SilentSoundEffects(),
  bool disableAnimations = false,
}) async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  final SharedPrefsRecordsRepository repo = SharedPrefsRecordsRepository(prefs);
  final GameBloc bloc = GameBloc(
    variant: 'klondike-draw1',
    repository: repo,
    seed: 1,
    state: state,
    sound: sound,
  );
  addTearDown(bloc.close);

  tester.view.physicalSize = const Size(400, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: const Size(400, 800),
        disableAnimations: disableAnimations,
      ),
      child: MaterialApp(
        home: BlocProvider<GameBloc>.value(
          value: bloc,
          child: const Scaffold(body: Board()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return bloc;
}

GameState _sampleBoard() => GameState(
  piles: <Pile>[
    Pile(kind: PileKind.stock),
    Pile(kind: PileKind.waste, cards: <Card>[_up(Suit.hearts, 7)]),
    Pile(kind: PileKind.foundation),
    Pile(kind: PileKind.foundation),
    Pile(kind: PileKind.foundation),
    Pile(kind: PileKind.foundation),
    Pile(kind: PileKind.tableau, cards: <Card>[_up(Suit.spades, 8)]),
    Pile(kind: PileKind.tableau, cards: <Card>[_up(Suit.diamonds, 9)]),
    Pile(
      kind: PileKind.tableau,
      cards: <Card>[_up(Suit.clubs, 6), _up(Suit.hearts, 5)],
    ),
    Pile(kind: PileKind.tableau, cards: <Card>[_up(Suit.hearts, kingRank)]),
    for (int i = 0; i < 3; i++) Pile(kind: PileKind.tableau),
  ],
);

void main() {
  testWidgets('tap source highlights card and tap valid target moves it', (
    WidgetTester tester,
  ) async {
    final GameBloc bloc = await _pumpBoard(tester, _sampleBoard());

    final Finder sevenHearts = _cardFace(Suit.hearts, 7);
    final Finder eightSpades = _cardFace(Suit.spades, 8);
    final double yBefore = tester.getTopLeft(sevenHearts).dy;

    await tester.tap(sevenHearts);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('card-selected-ring')), findsOneWidget);
    expect(tester.getTopLeft(sevenHearts).dy, lessThan(yBefore));

    await tester.tap(eightSpades);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('card-selected-ring')), findsNothing);
    expect(bloc.state.state.pileAt(KlondikeRules.wasteIndex).isEmpty, isTrue);
    expect(bloc.state.state.pileAt(KlondikeRules.firstTableau).cards, <Card>[
      _up(Suit.spades, 8),
      _up(Suit.hearts, 7),
    ]);
  });

  testWidgets(
    'tapping a mid-column tableau card selects and moves the full run',
    (WidgetTester tester) async {
      final GameBloc bloc = await _pumpBoard(tester, _sampleBoard());

      // First move 7♥ onto 8♠ so 6♣-5♥ can legally land on 7♥.
      await tester.tap(_cardFace(Suit.hearts, 7));
      await tester.pump();
      await tester.tap(_cardFace(Suit.spades, 8));
      await tester.pumpAndSettle();

      // Tap the exposed header strip of 6♣ (mid-column card) to select [6♣, 5♥].
      final Offset sixHeader =
          tester.getTopLeft(_cardFace(Suit.clubs, 6)) + const Offset(12, 12);
      await tester.tapAt(sixHeader);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('card-selected-ring')), findsNWidgets(2));

      // Tap the target column (7♥) to move both cards together.
      await tester.tap(_cardFace(Suit.hearts, 7));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('card-selected-ring')), findsNothing);
      expect(
        bloc.state.state.pileAt(KlondikeRules.firstTableau + 2).isEmpty,
        isTrue,
      );
      expect(bloc.state.state.pileAt(KlondikeRules.firstTableau).cards, <Card>[
        _up(Suit.spades, 8),
        _up(Suit.hearts, 7),
        _up(Suit.clubs, 6),
        _up(Suit.hearts, 5),
      ]);
    },
  );

  testWidgets('tap invalid target plays horizontal wiggle and red highlight', (
    WidgetTester tester,
  ) async {
    final _RecordingSound sound = _RecordingSound();
    final GameBloc bloc = await _pumpBoard(
      tester,
      _sampleBoard(),
      sound: sound,
    );

    final Finder sevenHearts = _cardFace(Suit.hearts, 7);
    final Finder nineDiamonds = _cardFace(Suit.diamonds, 9);
    final double restX = tester.getTopLeft(sevenHearts).dx;

    await tester.tap(sevenHearts);
    await tester.pump();
    await tester.tap(nineDiamonds);
    await tester.pump();

    // Mid-wiggle: wiggle widget and red outline are active, card shifts off restX.
    expect(find.byKey(const Key('card-wiggle')), findsOneWidget);
    expect(find.byKey(const Key('card-rejected-ring')), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 35));
    expect(
      (tester.getTopLeft(sevenHearts).dx - restX).abs(),
      greaterThan(1.0),
      reason: 'wiggle must translate the card horizontally',
    );

    // After wiggle finishes, red outline clears and card returns to restX.
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('card-wiggle')), findsNothing);
    expect(find.byKey(const Key('card-rejected-ring')), findsNothing);
    expect(tester.getTopLeft(sevenHearts).dx, closeTo(restX, 0.1));
    expect((bloc.state as GameInProgress).selection, isNull);
    expect(sound.cues, contains(SoundCue.illegal));
  });

  testWidgets('tapping an empty tableau slot moves a selected King there', (
    WidgetTester tester,
  ) async {
    final GameBloc bloc = await _pumpBoard(tester, _sampleBoard());

    await tester.tap(_cardFace(Suit.hearts, kingRank));
    await tester.pump();
    // Pile 10 is an empty tableau column.
    await tester.tap(find.byKey(const Key('tap-target-10')));
    await tester.pumpAndSettle();

    expect(bloc.state.state.pileAt(10).topCard, _up(Suit.hearts, kingRank));
    expect(bloc.state.state.pileAt(9).isEmpty, isTrue);
  });

  testWidgets('slow second tap on same card deselects cleanly', (
    WidgetTester tester,
  ) async {
    final _RecordingSound sound = _RecordingSound();
    await _pumpBoard(tester, _sampleBoard(), sound: sound);

    final Finder sevenHearts = _cardFace(Suit.hearts, 7);
    await tester.tap(sevenHearts);
    await tester.pump(const Duration(milliseconds: 450));
    expect(find.byKey(const Key('card-selected-ring')), findsOneWidget);

    await tester.tap(sevenHearts);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('card-selected-ring')), findsNothing);
    expect(find.byKey(const Key('card-wiggle')), findsNothing);
    expect(sound.cues, isEmpty);
  });

  testWidgets('reduce-motion skips wiggle animation on invalid target', (
    WidgetTester tester,
  ) async {
    final _RecordingSound sound = _RecordingSound();
    await _pumpBoard(
      tester,
      _sampleBoard(),
      sound: sound,
      disableAnimations: true,
    );

    await tester.tap(_cardFace(Suit.hearts, 7));
    await tester.pump();
    await tester.tap(_cardFace(Suit.diamonds, 9));
    await tester.pump();

    expect(find.byKey(const Key('card-wiggle')), findsNothing);
    expect(sound.cues, contains(SoundCue.illegal));
  });
}
