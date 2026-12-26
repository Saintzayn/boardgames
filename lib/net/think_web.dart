import '../engine/bot.dart';
import '../engine/game.dart';

/// Browsers have no extra thread for this, so the search is kept short.
Future<Json> think(String game, Json view, int seat, int level) =>
    Future(() => botMove(game, view, seat, level, const Duration(milliseconds: 400)));
