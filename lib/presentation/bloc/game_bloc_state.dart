import 'package:equatable/equatable.dart';

import '../../core/card.dart';
import '../../core/game_state.dart';

/// A card (and the movable run above it) currently selected by tap-to-place.
class CardSelection extends Equatable {
  const CardSelection({required this.pileIndex, required this.cardIndex});

  final int pileIndex;
  final int cardIndex;

  @override
  List<Object?> get props => <Object?>[pileIndex, cardIndex];
}

/// One rejected tap-to-place attempt, naming the cards that should play the
/// horizontal wiggle cue. [id] increments on every rejection so consecutive
/// mistakes on the same card still trigger a fresh wiggle.
class MoveRejection extends Equatable {
  const MoveRejection({required this.id, required this.cards});

  final int id;
  final List<Card> cards;

  @override
  List<Object?> get props => <Object?>[id, cards];
}

/// UI-facing state emitted by the [GameBloc]. Both variants carry an immutable
/// snapshot of the board; widgets rebuild off it via `BlocBuilder`. Equality is
/// value-based (through the snapshot's own [GameState] equality) so an emit that
/// leaves the board unchanged is de-duplicated by `flutter_bloc`.
sealed class GameBlocState extends Equatable {
  const GameBlocState(this.state);

  /// The board snapshot to render. Always a `copy()` taken by the bloc, so it
  /// is safe to compare against the previous state for `buildWhen`.
  final GameState state;

  @override
  List<Object?> get props => <Object?>[state];
}

/// A game still being played. [canAutoSolve] is `true` when the board is
/// trivially (greedily) solvable, which drives the top-bar solve button.
class GameInProgress extends GameBlocState {
  const GameInProgress(
    super.state, {
    this.canAutoSolve = false,
    this.selection,
    this.rejection,
  });

  final bool canAutoSolve;
  final CardSelection? selection;
  final MoveRejection? rejection;

  @override
  List<Object?> get props => <Object?>[
    state,
    canAutoSolve,
    selection,
    rejection,
  ];
}

/// A completed win. Carries the final [elapsed] seconds and [moves] so the HUD
/// and records screen can display the result without re-deriving it.
class GameWon extends GameBlocState {
  const GameWon(super.state, {required this.elapsed, required this.moves});

  final int elapsed;
  final int moves;

  @override
  List<Object?> get props => <Object?>[state, elapsed, moves];
}
