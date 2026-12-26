import '../engine/bot.dart';
import '../engine/catan.dart';
import '../engine/game.dart';
import '../engine/land.dart';
import '../engine/vault.dart';
import 'think_web.dart' if (dart.library.io) 'think_io.dart';

/// Plays the bot seats of one match. Used by rooms and by solo games alike.
class BotDriver {
  BotDriver(this.gameId, this.game, this.levels, this.onMove);

  final String gameId;
  final Game game;

  /// Seat -> difficulty.
  final Map<int, int> levels;
  final void Function() onMove;
  bool _busy = false;
  bool _stopped = false;
  int _failures = 0;

  void stop() => _stopped = true;

  /// The bot that should do something now, if any.
  int? get _next {
    if (game.over) return null;
    final g = game;
    if (g is DuelRules) {
      final offer = g.drawOfferBy;
      if (offer != null && levels.containsKey(1 - offer)) return 1 - offer;
    }
    if (g is CatanGame) {
      final o = g.offer;
      if (o != null) {
        for (final s in levels.keys) {
          if (s != g.turn && !o.answers.containsKey(s)) return s;
        }
      }
    }
    return g.waitingFor.where(levels.containsKey).firstOrNull;
  }

  /// Call after every change; does nothing when no bot has to act.
  Future<void> poke() async {
    if (_busy) return;
    _busy = true;
    try {
      while (!_stopped && _failures < 20) {
        final seat = _next;
        if (seat == null) return;
        // A short pause lets people follow what the bots are doing.
        final pause =
            Future<void>.delayed(Duration(milliseconds: game is VaultGame ? 1000 : game is CatanGame || game is LandGame ? 650 : 500));
        final move = await think(gameId, botView(game, seat), seat, levels[seat]!);
        await pause;
        if (_stopped) return;
        try {
          game.apply(seat, move);
          _failures = 0;
        } on GameError {
          // Someone else changed the game while the bot was thinking.
          _failures++;
          continue;
        }
        onMove();
      }
    } finally {
      _busy = false;
    }
  }
}
