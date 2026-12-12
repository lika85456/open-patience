import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show appFlavor;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/game_catalog.dart';
import '../l10n/app_strings.dart';
import '../persistence/records_repository.dart';
import '../persistence/settings_repository.dart';
import '../presentation/bloc/game_bloc.dart';
import '../presentation/sound/sound_effects.dart';
import '../presentation/suit_pip.dart';
import 'debug_deals.dart';
import 'game_options_screen.dart';
import 'game_screen.dart';
import 'theme/game_fonts.dart';
import 'theme/game_palette.dart';
import 'theme/widgets.dart';
import 'variant_labels.dart';
import 'widgets/menu_banner.dart';

/// The entry screen: a Continue section (every in-progress deal, one-tap
/// resume) above the list of games. Selecting a game opens its options page.
/// The menu holds no game logic — it only navigates, builds blocs, and
/// reloads its saves after returning from a pushed route so the Continue
/// section always reflects the repository's current state.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({
    required this.repository,
    this.autoTick,
    this.settings,
    this.sound = const SilentSoundEffects(),
    super.key,
  });

  final RecordsRepository repository;

  /// Forwarded to each [GameScreen]; null in tests to avoid pending timers.
  final Duration? autoTick;

  /// Forwarded to [GameScreen] for the menu's Sound toggle.
  final SettingsRepository? settings;

  /// Handed to every [GameBloc] this page creates.
  final SoundEffects sound;

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  // Null while the first load is in flight; the resolved list otherwise. Held in
  // state (rather than fed as a Future) so a swipe-to-delete can remove a row
  // synchronously, as Dismissible requires.
  List<SavedGame>? _saves;

  // Tapping the banner logo 10 times in a row reveals the debug "Test win"
  // trigger on any build, not just local debug runs. Session-only: it resets
  // on the next app launch.
  static const int _logoTapsToUnlock = 10;
  static const Duration _logoTapWindow = Duration(seconds: 2);
  int _logoTapCount = 0;
  DateTime? _lastLogoTapAt;
  bool _debugModeUnlocked = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final List<SavedGame> saves = await widget.repository.loadAllSaves();
    if (mounted) {
      setState(() => _saves = saves);
    }
  }

  void _deleteSave(SavedGame saved) {
    // Remove from the model synchronously (Dismissible has already animated the
    // row out), then clear the persisted slot.
    setState(() => _saves?.remove(saved));
    widget.repository.clearSave(saved.variant);
  }

  Future<void> _openGame(BuildContext context, String gameId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => GameOptionsScreen(
          gameId: gameId,
          repository: widget.repository,
          autoTick: widget.autoTick,
          debugDeals:
              shouldShowDebugDeals(debugMode: kDebugMode, flavor: appFlavor) ||
              _debugModeUnlocked,
          settings: widget.settings,
          sound: widget.sound,
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  void _onLogoTapped() {
    final DateTime now = DateTime.now();
    final DateTime? lastTap = _lastLogoTapAt;
    if (lastTap == null || now.difference(lastTap) > _logoTapWindow) {
      _logoTapCount = 0;
    }
    _lastLogoTapAt = now;
    _logoTapCount++;
    if (_logoTapCount < _logoTapsToUnlock || _debugModeUnlocked) {
      return;
    }
    setState(() => _debugModeUnlocked = true);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(S(context).debugModeEnabled)));
  }

  Future<void> _resume(BuildContext context, SavedGame saved) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => BlocProvider<GameBloc>(
          create: (BuildContext context) => GameBloc(
            variant: saved.variant,
            repository: widget.repository,
            seed: saved.seed,
            state: saved.state,
            sound: widget.sound,
          ),
          child: GameScreen(
            autoTick: widget.autoTick,
            settings: widget.settings,
          ),
        ),
      ),
    );
    if (mounted) {
      _reload();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Landscape phones are short on height; the full-height hero banner and
    // wordmark would crowd the games list off the bottom, so the header
    // shrinks to a compact variant there.
    final bool isLandscape =
        MediaQuery.of(context).orientation == Orientation.landscape;
    return Scaffold(
      body: FeltBackground(
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              GestureDetector(
                onTap: _onLogoTapped,
                child: MenuBanner(height: isLandscape ? 84 : 168),
              ),
              GameWordmark(compact: isLandscape),
              Expanded(
                child: MenuWidthLimit(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: <Widget>[
                      _ContinueSection(
                        saves: _saves ?? const <SavedGame>[],
                        onResume: (SavedGame s) => _resume(context, s),
                        onDelete: _deleteSave,
                      ),
                      SectionHeading(S(context).games),
                      for (int i = 0; i < GameCatalog.games.length; i++)
                        _GameTile(
                          title: gameTitle(GameCatalog.games[i].id, S(context)),
                          suitIndex: i,
                          onTap: () =>
                              _openGame(context, GameCatalog.games[i].id),
                        ),
                    ],
                  ),
                ),
              ),
              const GameSignature(),
            ],
          ),
        ),
      ),
    );
  }
}

class _GameTile extends StatelessWidget {
  const _GameTile({
    required this.title,
    required this.suitIndex,
    required this.onTap,
  });

  final String title;
  final int suitIndex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool redSuit = suitIndex % 4 == 1 || suitIndex % 4 == 2;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: <Widget>[
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: GamePalette.feltGreenMid.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Center(
                  child: SuitPip.index(
                    index: suitIndex,
                    color: redSuit
                        ? GamePalette.cardRed
                        : GamePalette.feltGreenDark,
                    size: 22,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: GameFonts.display,
                    color: GamePalette.feltGreenDark,
                    fontSize: 20,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: GamePalette.gold.withValues(alpha: 0.28),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chevron_right,
                  color: GamePalette.feltGreenDark,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The "Continue playing" block: one resume row per in-progress deal, hidden
/// entirely when there are no saves. Each row can be swiped away to discard that
/// game. Dumb — it renders the saves it is handed and forwards resume/delete
/// requests upward.
class _ContinueSection extends StatelessWidget {
  const _ContinueSection({
    required this.saves,
    required this.onResume,
    required this.onDelete,
  });

  final List<SavedGame> saves;
  final void Function(SavedGame) onResume;
  final void Function(SavedGame) onDelete;

  @override
  Widget build(BuildContext context) {
    if (saves.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SectionHeading(S(context).continuePlaying),
        for (final SavedGame saved in saves)
          Dismissible(
            key: ValueKey<String>('continue-${saved.variant}'),
            direction: DismissDirection.endToStart,
            onDismissed: (DismissDirection _) => onDelete(saved),
            // Transparent reveal (just the trash icon over the felt): a coloured
            // panel behind the rounded card let the felt peek at its corners
            // mid-swipe, which read as an artefact.
            background: Container(
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: const Icon(Icons.delete, color: GamePalette.cardRed),
            ),
            child: Card(
              margin: const EdgeInsets.only(bottom: 10),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onResume(saved),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Text(
                              variantTitle(saved.variant, S(context)),
                              style: const TextStyle(
                                color: GamePalette.cardInk,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${formatDuration(saved.state.elapsedSeconds)} · '
                              '${formatMoves(saved.state.moveCount, S(context))}',
                              style: TextStyle(
                                color: GamePalette.cardInk.withValues(
                                  alpha: 0.72,
                                ),
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => onResume(saved),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.play_arrow, size: 20),
                        label: Text(S(context).resume),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 8),
      ],
    );
  }
}
