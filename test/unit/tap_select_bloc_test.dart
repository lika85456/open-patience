import 'package:flutter_test/flutter_test.dart';
import 'package:open_patience/core/card.dart';
import 'package:open_patience/core/game_state.dart';
import 'package:open_patience/core/games/klondike.dart';
import 'package:open_patience/core/games/spider.dart';
import 'package:open_patience/core/pile.dart';
import 'package:open_patience/persistence/shared_prefs_records_repository.dart';
import 'package:open_patience/presentation/bloc/game_bloc.dart';
import 'package:open_patience/presentation/bloc/game_bloc_state.dart';
import 'package:open_patience/presentation/bloc/game_event.dart';
import 'package:open_patience/presentation/sound/sound_cue.dart';
import 'package:open_patience/presentation/sound/sound_effects.dart';
import 'package:shared_preferences/shared_preferences.dart';

Card _up(Suit s, int r) => Card(suit: s, rank: r, faceUp: true);
Card _down(Suit s, int r) => Card(suit: s, rank: r);

class _RecordingSound implements SoundEffects {
  final List<SoundCue> cues = <SoundCue>[];
  @override
  void play(SoundCue cue) => cues.add(cue);
}

Future<SharedPrefsRecordsRepository> _repo() async {
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final SharedPreferences prefs = await SharedPreferences.getInstance();
  return SharedPrefsRecordsRepository(prefs);
}

GameState _klondikeBoard() => GameState(
  piles: <Pile>[
    Pile(kind: PileKind.stock, cards: <Card>[_down(Suit.clubs, 5)]),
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
    for (int i = 0; i < 4; i++) Pile(kind: PileKind.tableau),
  ],
);

void main() {
  test(
    'tap source selects, tap valid target moves and clears selection',
    () async {
      final SharedPrefsRecordsRepository repo = await _repo();
      final _RecordingSound sound = _RecordingSound();
      final GameBloc bloc = GameBloc(
        variant: 'klondike-draw1',
        repository: repo,
        seed: 1,
        state: _klondikeBoard(),
        sound: sound,
      );
      addTearDown(bloc.close);

      // Tap waste top (7♥) -> selected.
      bloc.add(
        const PileTapped(pileIndex: KlondikeRules.wasteIndex, cardIndex: 0),
      );
      await Future<void>.delayed(Duration.zero);
      final GameInProgress selected = bloc.state as GameInProgress;
      expect(
        selected.selection,
        const CardSelection(pileIndex: KlondikeRules.wasteIndex, cardIndex: 0),
      );
      expect(selected.rejection, isNull);

      // Timer tick preserves selection.
      bloc.add(const Tick());
      await Future<void>.delayed(Duration.zero);
      expect(
        (bloc.state as GameInProgress).selection,
        const CardSelection(pileIndex: KlondikeRules.wasteIndex, cardIndex: 0),
      );

      // Tap tableau column 0 (8♠) -> 7♥ moves onto 8♠ and clears selection.
      bloc.add(
        const PileTapped(pileIndex: KlondikeRules.firstTableau, cardIndex: 0),
      );
      await Future<void>.delayed(Duration.zero);
      final GameInProgress moved = bloc.state as GameInProgress;
      expect(moved.selection, isNull);
      expect(moved.state.pileAt(KlondikeRules.wasteIndex).isEmpty, isTrue);
      expect(moved.state.pileAt(KlondikeRules.firstTableau).cards, <Card>[
        _up(Suit.spades, 8),
        _up(Suit.hearts, 7),
      ]);
      expect(sound.cues, contains(SoundCue.place));
    },
  );

  test(
    'tap invalid target wiggles selected cards, plays illegal sound, and clears selection',
    () async {
      final SharedPrefsRecordsRepository repo = await _repo();
      final _RecordingSound sound = _RecordingSound();
      final GameBloc bloc = GameBloc(
        variant: 'klondike-draw1',
        repository: repo,
        seed: 1,
        state: _klondikeBoard(),
        sound: sound,
      );
      addTearDown(bloc.close);

      // Select multi-card run [6♣, 5♥] in tableau col 2.
      bloc.add(
        const PileTapped(
          pileIndex: KlondikeRules.firstTableau + 2,
          cardIndex: 0,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(
        (bloc.state as GameInProgress).selection,
        const CardSelection(
          pileIndex: KlondikeRules.firstTableau + 2,
          cardIndex: 0,
        ),
      );

      // Tap invalid target tableau col 1 (9♦).
      bloc.add(
        const PileTapped(
          pileIndex: KlondikeRules.firstTableau + 1,
          cardIndex: 0,
        ),
      );
      await Future<void>.delayed(Duration.zero);
      final GameInProgress rejected = bloc.state as GameInProgress;
      expect(rejected.selection, isNull);
      expect(rejected.rejection, isNotNull);
      expect(rejected.rejection!.id, 1);
      expect(rejected.rejection!.cards, <Card>[
        _up(Suit.clubs, 6),
        _up(Suit.hearts, 5),
      ]);
      expect(sound.cues, contains(SoundCue.illegal));
    },
  );

  test(
    'tapping same selected card deselects without error or wiggle',
    () async {
      final SharedPrefsRecordsRepository repo = await _repo();
      final _RecordingSound sound = _RecordingSound();
      final GameBloc bloc = GameBloc(
        variant: 'klondike-draw1',
        repository: repo,
        seed: 1,
        state: _klondikeBoard(),
        sound: sound,
      );
      addTearDown(bloc.close);

      bloc.add(
        const PileTapped(pileIndex: KlondikeRules.wasteIndex, cardIndex: 0),
      );
      await Future<void>.delayed(Duration.zero);
      expect((bloc.state as GameInProgress).selection, isNotNull);

      bloc.add(
        const PileTapped(pileIndex: KlondikeRules.wasteIndex, cardIndex: 0),
      );
      await Future<void>.delayed(Duration.zero);
      final GameInProgress cleared = bloc.state as GameInProgress;
      expect(cleared.selection, isNull);
      expect(cleared.rejection, isNull);
      expect(sound.cues, isEmpty);
    },
  );

  test('tapping stock clears selection and draws', () async {
    final SharedPrefsRecordsRepository repo = await _repo();
    final GameBloc bloc = GameBloc(
      variant: 'klondike-draw1',
      repository: repo,
      seed: 1,
      state: _klondikeBoard(),
    );
    addTearDown(bloc.close);

    bloc.add(
      const PileTapped(pileIndex: KlondikeRules.firstTableau, cardIndex: 0),
    );
    await Future<void>.delayed(Duration.zero);
    expect((bloc.state as GameInProgress).selection, isNotNull);

    bloc.add(const PileTapped(pileIndex: KlondikeRules.stockIndex));
    await Future<void>.delayed(Duration.zero);
    final GameInProgress afterDraw = bloc.state as GameInProgress;
    expect(afterDraw.selection, isNull);
    expect(
      afterDraw.state.pileAt(KlondikeRules.wasteIndex).topCard,
      _up(Suit.clubs, 5),
    );
  });

  test(
    'tapping an unmovable mid-column card in 2-suit Spider wiggles it',
    () async {
      final SharedPrefsRecordsRepository repo = await _repo();
      final _RecordingSound sound = _RecordingSound();
      final GameState spider = GameState(
        piles: <Pile>[
          Pile(kind: PileKind.stock),
          for (int i = 0; i < SpiderRules.foundationCount; i++)
            Pile(kind: PileKind.foundation),
          Pile(
            kind: PileKind.tableau,
            cards: <Card>[_up(Suit.hearts, 9), _up(Suit.spades, 8)],
          ),
          for (int i = 1; i < SpiderRules.tableauCount; i++)
            Pile(kind: PileKind.tableau),
        ],
      );
      final GameBloc bloc = GameBloc(
        variant: 'spider-suit2',
        repository: repo,
        seed: 1,
        state: spider,
        sound: sound,
      );
      addTearDown(bloc.close);

      bloc.add(
        const PileTapped(pileIndex: SpiderRules.firstTableau, cardIndex: 0),
      );
      await Future<void>.delayed(Duration.zero);
      final GameInProgress after = bloc.state as GameInProgress;
      expect(after.selection, isNull);
      expect(after.rejection?.cards, <Card>[_up(Suit.hearts, 9)]);
      expect(sound.cues, contains(SoundCue.illegal));
    },
  );
}
