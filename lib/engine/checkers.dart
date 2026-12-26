import 'game.dart';

/// Turkish draughts (Türk daması): 16 men each, straight moves only, flying
/// kings, and capturing the largest possible number of pieces is mandatory.
///
/// Codes: 1 man, 2 king; positive is white (seat 0, moves up the board).
class CheckersGame extends Game with DuelRules {
  CheckersGame() {
    board = List.generate(64, (i) {
      final r = i ~/ 8;
      return r == 1 || r == 2 ? -1 : (r == 5 || r == 6 ? 1 : 0);
    });
    countPosition(_key());
  }

  CheckersGame.position(this.board, int seat) {
    turn = seat;
    countPosition(_key());
  }

  CheckersGame.fromJson(Json j) {
    board = List<int>.from(j['board'] as List);
    quiet = j['quiet'] as int;
    last = j['last'] == null ? null : List<int>.from(j['last'] as List);
    readDuel(j);
  }

  late List<int> board;

  /// Moves by either side since the last capture or man move.
  int quiet = 0;
  List<int>? last;

  static const _dirs = [(-1, 0), (1, 0), (0, -1), (0, 1)];
  static bool _in(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

  String _key() => '${board.join(',')}|$turn';

  int count(int seat) => board.where((p) => seat == 0 ? p > 0 : p < 0).length;

  void _captures(List<int> b, int at, int piece, (int, int)? prev, List<int> path, List<List<int>> out) {
    final s = piece.sign;
    final r = at ~/ 8, c = at % 8;
    var extended = false;
    for (final (dr, dc) in _dirs) {
      if (piece.abs() == 1 && dr == s) continue; // men never go backwards
      if (prev != null && dr == -prev.$1 && dc == -prev.$2) continue; // no U-turn
      var k = 1;
      if (piece.abs() == 2) {
        while (_in(r + dr * k, c + dc * k) && b[(r + dr * k) * 8 + c + dc * k] == 0) {
          k++;
        }
      }
      if (!_in(r + dr * k, c + dc * k)) continue;
      final victim = (r + dr * k) * 8 + c + dc * k;
      if (b[victim] * s >= 0) continue;
      for (var j = k + 1; _in(r + dr * j, c + dc * j); j++) {
        final land = (r + dr * j) * 8 + c + dc * j;
        if (b[land] != 0) break;
        extended = true;
        final nb = List.of(b);
        nb[victim] = 0; // pieces leave the board at once
        _captures(nb, land, piece, (dr, dc), [...path, land], out);
        if (piece.abs() == 1) break;
      }
    }
    if (!extended && path.length > 1) out.add(path);
  }

  /// Every legal move as the list of squares the piece stops on.
  List<List<int>> legalMoves() {
    final s = turn == 0 ? 1 : -1;
    final caps = <List<int>>[];
    for (var f = 0; f < 64; f++) {
      if (board[f] * s <= 0) continue;
      final b = List.of(board);
      b[f] = 0;
      _captures(b, f, board[f], null, [f], caps);
    }
    if (caps.isNotEmpty) {
      final best = caps.map((p) => p.length).reduce((a, b) => a > b ? a : b);
      return caps.where((p) => p.length == best).toList();
    }
    final out = <List<int>>[];
    for (var f = 0; f < 64; f++) {
      if (board[f] * s <= 0) continue;
      final king = board[f].abs() == 2;
      for (final (dr, dc) in _dirs) {
        if (!king && dr == s) continue;
        for (var k = 1; k <= (king ? 7 : 1); k++) {
          final r = f ~/ 8 + dr * k, c = f % 8 + dc * k;
          if (!_in(r, c) || board[r * 8 + c] != 0) break;
          out.add([f, r * 8 + c]);
        }
      }
    }
    return out;
  }

  bool get mustCapture {
    final m = legalMoves();
    return m.isNotEmpty && victimBetween(board, m[0][0], m[0][1], turn) != null;
  }

  /// The enemy piece jumped when going from [a] to [b], if any.
  static int? victimBetween(List<int> board, int a, int b, int seat) {
    final s = seat == 0 ? 1 : -1;
    final step = a ~/ 8 == b ~/ 8 ? (b > a ? 1 : -1) : (b > a ? 8 : -8);
    for (var x = a + step; x != b; x += step) {
      if (board[x] * s < 0) return x;
    }
    return null;
  }

  @override
  void apply(int player, Json move) {
    if (applyDuelAction(player, move)) return;
    final raw = move['path'];
    final path = raw is List ? raw.join(',') : '';
    final m = legalMoves().where((x) => x.join(',') == path).firstOrNull;
    if (m == null) {
      throw mustCapture
          ? const GameError(
              'En çok taşı yiyen hamleyi oynamalısın.',
              'You must take as many pieces as possible.',
            )
          : const GameError('Bu hamle geçerli değil.', 'That move is not legal.');
    }
    final piece = board[m.first];
    var took = false;
    for (var i = 1; i < m.length; i++) {
      final v = victimBetween(board, m[i - 1], m[i], turn);
      if (v != null) {
        board[v] = 0;
        took = true;
      }
    }
    board[m.first] = 0;
    final crowned = piece.abs() == 1 && m.last ~/ 8 == (piece > 0 ? 0 : 7);
    board[m.last] = crowned ? piece * 2 : piece;
    quiet = took || piece.abs() == 1 ? 0 : quiet + 1;
    last = m;
    if (drawOfferBy == 1 - player) drawOfferBy = null;
    turn = 1 - turn;
    final repeated = countPosition(_key());
    final next = legalMoves();
    if (count(turn) == 0) {
      finish(player, 'captured');
    } else if (next.isEmpty) {
      finish(player, 'blocked');
    } else if (count(0) == 1 && count(1) == 1 && !mustCapture && board.every((p) => p.abs() != 1)) {
      finish(null, 'material');
    } else if (quiet >= 60) {
      finish(null, 'fifty');
    } else if (repeated) {
      finish(null, 'repetition');
    }
  }

  @override
  Json view(int viewer) => {'board': board, 'quiet': quiet, 'last': last, ...duelJson()};
}
