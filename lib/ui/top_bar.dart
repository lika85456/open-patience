import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../l10n/app_strings.dart';
import '../presentation/bloc/game_bloc.dart';
import '../presentation/bloc/game_bloc_state.dart';
import '../presentation/bloc/game_event.dart';
import 'solve_reveal.dart';
import 'theme/game_palette.dart';

/// The slim play-screen top bar: a menu button on the left, undo/redo on the
/// right. Undo/redo enablement rebuilds only when it changes. An optional
/// [center] widget (the play stats in landscape) is overlaid dead-centre,
/// independent of the side buttons' widths.
class TopBar extends StatelessWidget {
  const TopBar({required this.onMenu, this.center, super.key});

  final VoidCallback onMenu;

  /// Centred content between the menu and undo/redo, e.g. the compact stats in
  /// landscape. Null leaves the middle empty.
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final GameBloc bloc = context.read<GameBloc>();
    final Widget bar = Row(
      children: <Widget>[
        _MenuButton(onMenu: onMenu),
        const Spacer(),
        BlocBuilder<GameBloc, GameBlocState>(
          buildWhen: (GameBlocState p, GameBlocState c) =>
              p.state.canUndo != c.state.canUndo ||
              p.state.canRedo != c.state.canRedo ||
              _canSolve(p) != _canSolve(c) ||
              p is GameWon != c is GameWon,
          builder: (BuildContext context, GameBlocState state) {
            // A won game keeps its undo/redo history, but neither action
            // should be available once play is over.
            final bool won = state is GameWon;
            return Row(
              children: <Widget>[
                // Always mounted so its animation state survives the
                // not-solvable → solvable edge and can play the reveal; while
                // not solvable it renders nothing and takes no space.
                SolveReveal(
                  visible: _canSolve(state),
                  child: Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _BarActionButton(
                      tooltip: S(context).solve,
                      icon: Icons.auto_fix_high,
                      highlighted: true,
                      onPressed: () => bloc.add(const AutoSolveRequested()),
                    ),
                  ),
                ),
                _BarActionButton(
                  tooltip: S(context).undo,
                  icon: Icons.undo,
                  onPressed: !won && state.state.canUndo
                      ? () => bloc.add(const UndoRequested())
                      : null,
                ),
                const SizedBox(width: 8),
                _BarActionButton(
                  tooltip: S(context).redo,
                  icon: Icons.redo,
                  onPressed: !won && state.state.canRedo
                      ? () => bloc.add(const RedoRequested())
                      : null,
                ),
              ],
            );
          },
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: center == null
          ? bar
          : Stack(
              alignment: Alignment.center,
              children: <Widget>[bar, center!],
            ),
    );
  }
}

bool _canSolve(GameBlocState state) =>
    state is GameInProgress && state.canAutoSolve;

class _BarActionButton extends StatelessWidget {
  const _BarActionButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.highlighted = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onPressed != null;
    final Color fill = highlighted
        ? GamePalette.gold
        : (enabled ? GamePalette.controlFill : GamePalette.controlDisabledFill);
    final Color foreground = highlighted
        ? GamePalette.feltGreenDark
        : GamePalette.gold;

    return Material(
      color: fill,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: highlighted
              ? GamePalette.gold
              : (enabled ? GamePalette.pillBorder : Colors.transparent),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: IconButton(
        tooltip: tooltip,
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 44, height: 44),
        iconSize: 24,
        color: foreground,
        disabledColor: GamePalette.controlDisabledIcon,
        icon: Icon(icon),
        onPressed: onPressed,
      ),
    );
  }
}

class _MenuButton extends StatelessWidget {
  const _MenuButton({required this.onMenu});

  final VoidCallback onMenu;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GamePalette.gold,
      elevation: 2,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onMenu,
        child: Tooltip(
          message: S(context).menu,
          child: const SizedBox(
            width: 44,
            height: 44,
            child: Icon(Icons.menu, size: 26, color: GamePalette.feltGreenDark),
          ),
        ),
      ),
    );
  }
}
