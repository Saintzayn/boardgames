import 'catan.dart';
import 'checkers.dart';
import 'chess.dart';
import 'hidden_words.dart';
import 'land.dart';
import 'vault.dart';

/// Thrown when a move is not allowed. Carries the text in both app languages.
class GameError implements Exception {
  const GameError(this.tr, this.en);
  final String tr;
  final String en;
  @override
  String toString() => en;
}

typedef Json = Map<String, dynamic>;

/// What every game module implements. The server, the local mode and the UI
/// only know this class, so adding a game means adding one subclass and
/// registering it in [gameCatalog].
abstract class Game {
  int get playerCount;

  /// The players the game is waiting for right now.
  List<int> get waitingFor;

  bool get over;

  /// Winning seat, or null while running or when the game is drawn.
  int? get winner;

  /// Validates and plays [move] for [player]; throws [GameError] if illegal.
  void apply(int player, Json move);

  /// The state as [viewer] may see it (-1 is a spectator). Hidden information
  /// such as other players' cards must never be part of the result.
  Json view(int viewer);
}

class GameInfo {
  const GameInfo(this.id, this.minPlayers, this.maxPlayers, this.create, {this.bots = true});
  final String id;
  final int minPlayers;
  final int maxPlayers;

  /// [language] is 'tr' or 'en'; only games with words of their own use it.
  final Game Function(int players, String language) create;

  /// Whether the computer can play this game.
  final bool bots;

  /// How many places everybody moves up for a rematch. In the word game two,
  /// so that teams stay together and somebody new gives the clues.
  int shift(int players) => id == 'words' && players >= 4 ? 2 : 1;
}

final Map<String, GameInfo> gameCatalog = {
  'chess': GameInfo('chess', 2, 2, (n, l) => ChessGame()),
  'checkers': GameInfo('checkers', 2, 2, (n, l) => CheckersGame()),
  'colony': GameInfo('colony', 2, 6, (n, l) => CatanGame(n)),
  'land': GameInfo('land', 2, 6, (n, l) => LandGame(n)),
  'vault': GameInfo('vault', 2, 6, (n, l) => VaultGame(n)),
  'words': GameInfo('words', 2, 10, (n, l) => HiddenWordsGame(n, l), bots: false),
};

/// Shared by the two-player abstract games: resigning, draw offers, results.
mixin DuelRules on Game {
  int turn = 0;
  int? drawOfferBy;
  bool isOver = false;
  int? winnerSeat;
  String? reason;
  final Map<String, int> seen = {};

  @override
  int get playerCount => 2;
  @override
  bool get over => isOver;
  @override
  int? get winner => winnerSeat;
  @override
  List<int> get waitingFor => isOver ? const [] : [turn];

  void finish(int? winner, String why) {
    isOver = true;
    winnerSeat = winner;
    reason = why;
    drawOfferBy = null;
  }

  /// Handles the moves that are not board moves. Returns true when handled.
  bool applyDuelAction(int player, Json move) {
    if (isOver) throw const GameError('Oyun bitti.', 'The game is over.');
    if (player != 0 && player != 1) {
      throw const GameError('Bu oyunda izleyicisin.', 'You are watching this game.');
    }
    switch (move['a']) {
      case 'resign':
        finish(1 - player, 'resign');
        return true;
      case 'draw':
        if (drawOfferBy == 1 - player) {
          finish(null, 'agreed');
        } else {
          drawOfferBy = player;
        }
        return true;
      case 'nodraw':
        if (drawOfferBy == 1 - player) drawOfferBy = null;
        return true;
    }
    if (player != turn) throw const GameError('Sıra sende değil.', 'It is not your turn.');
    return false;
  }

  bool countPosition(String key) => (seen[key] = (seen[key] ?? 0) + 1) >= 3;

  Json duelJson() => {
        'turn': turn,
        'draw': drawOfferBy,
        'over': isOver,
        'winner': winnerSeat,
        'reason': reason,
      };

  void readDuel(Json j) {
    turn = j['turn'] as int;
    drawOfferBy = j['draw'] as int?;
    isOver = j['over'] as bool;
    winnerSeat = j['winner'] as int?;
    reason = j['reason'] as String?;
  }
}
