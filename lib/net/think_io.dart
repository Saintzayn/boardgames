import 'dart:isolate';

import '../engine/bot.dart';
import '../engine/game.dart';

/// Thinks on another thread, so neither the screen nor other rooms freeze.
Future<Json> think(String game, Json view, int seat, int level) =>
    Isolate.run(() => botMove(game, view, seat, level, const Duration(milliseconds: 1200)));
