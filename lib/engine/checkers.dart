import 'game.dart';

/// Standard checkers on the dark squares of an 8x8 board: 12 men each,
/// diagonal moves, one-step kings. Capturing is mandatory, but the player may
/// choose which capture to make.
///
/// Codes: 1 man, 2 king; positive is white (seat 0, moves up the board).
class CheckersGame extends Game with DuelRules {
  CheckersGame() {
    board = List.generate(64, (i) {
      final r = i ~/ 8;
      if ((r + i % 8).isEven) return 0;
      return r < 3 ? -1 : (r > 4 ? 1 : 0);
    });
    countPosition(positionKey());
  }

  CheckersGame.position(this.board, int seat) {
    turn = seat;
    countPosition(positionKey());
  }

  CheckersGame.fromJson(Json j) {
    board = List<int>.from(j['board'] as List);
    quiet = j['quiet'] as int;
    history = List<String>.from(j['hist'] as List);
    last = j['last'] == null ? null : List<int>.from(j['last'] as List);
    readDuel(j);
  }

  late List<int> board;

  /// Moves by either side since the last capture or man move.
  int quiet = 0;
  List<int>? last;

  /// Moves in words, such as c3-d4 or Kc3xe5.
  List<String> history = [];

  static const _dirs = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
  static bool _in(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

  String positionKey() => '${board.join(',')}|$turn';

  int count(int seat) => board.where((p) => seat == 0 ? p > 0 : p < 0).length;

  void _captures(List<int> b, int at, int piece, List<int> path, List<List<int>> out) {
    final s = piece.sign;
    final r = at ~/ 8, c = at % 8;
    var extended = false;
    for (final (dr, dc) in _dirs) {
      if (piece.abs() == 1 && dr == s) continue; // men never go backwards
      if (!_in(r + 2 * dr, c + 2 * dc)) continue;
      final victim = (r + dr) * 8 + c + dc, land = (r + 2 * dr) * 8 + c + 2 * dc;
      if (b[victim] * s >= 0 || b[land] != 0) continue;
      extended = true;
      final nb = List.of(b);
      nb[victim] = 0;
      _captures(nb, land, piece, [...path, land], out);
    }
    if (!extended && path.length > 1) out.add(path);
  }

  /// Every legal move as the list of squares the piece stops on. A capture has
  /// to be carried on until no more pieces can be taken.
  List<List<int>> legalMoves() {
    final s = turn == 0 ? 1 : -1;
    final caps = <List<int>>[], steps = <List<int>>[];
    for (var f = 0; f < 64; f++) {
      if (board[f] * s <= 0) continue;
      final b = List.of(board);
      b[f] = 0;
      _captures(b, f, board[f], [f], caps);
      for (final (dr, dc) in _dirs) {
        if (board[f].abs() == 1 && dr == s) continue;
        final r = f ~/ 8 + dr, c = f % 8 + dc;
        if (_in(r, c) && board[r * 8 + c] == 0) steps.add([f, r * 8 + c]);
      }
    }
    return caps.isNotEmpty ? caps : steps;
  }

  bool get mustCapture {
    final m = legalMoves();
    return m.isNotEmpty && victimBetween(m[0][0], m[0][1]) != null;
  }

  /// The square jumped over between two stops, or null for a plain step.
  static int? victimBetween(int a, int b) => (a ~/ 8 - b ~/ 8).abs() == 2 ? (a + b) ~/ 2 : null;

  /// The board after playing the legal move [path].
  static List<int> after(List<int> board, List<int> path) {
    final b = List.of(board);
    final piece = b[path.first];
    b[path.first] = 0;
    for (var i = 1; i < path.length; i++) {
      final v = victimBetween(path[i - 1], path[i]);
      if (v != null) b[v] = 0;
    }
    final crowned = piece.abs() == 1 && path.last ~/ 8 == (piece > 0 ? 0 : 7);
    b[path.last] = crowned ? piece * 2 : piece;
    return b;
  }

  static String squareName(int s) => '${'abcdefgh'[s % 8]}${8 - s ~/ 8}';

  @override
  void apply(int player, Json move) {
    if (applyDuelAction(player, move)) return;
    final raw = move['path'];
    final path = raw is List ? raw.join(',') : '';
    final m = legalMoves().where((x) => x.join(',') == path).firstOrNull;
    if (m == null) {
      throw mustCapture
          ? const GameError('Taş yemek zorundasın.', 'You must capture.')
          : const GameError('Bu hamle geçerli değil.', 'That move is not legal.');
    }
    final piece = board[m.first];
    final took = victimBetween(m[0], m[1]) != null;
    board = after(board, m);
    history.add('${piece.abs() == 2 ? 'K' : ''}${m.map(squareName).join(took ? 'x' : '-')}');
    quiet = took || piece.abs() == 1 ? 0 : quiet + 1;
    last = m;
    if (drawOfferBy == 1 - player) drawOfferBy = null;
    turn = 1 - turn;
    final repeated = countPosition(positionKey());
    final next = legalMoves();
    if (count(turn) == 0) {
      finish(player, 'captured');
    } else if (next.isEmpty) {
      finish(player, 'blocked');
    } else if (count(0) == 1 && count(1) == 1 && !mustCapture && board.every((p) => p.abs() != 1)) {
      finish(null, 'material');
    } else if (quiet >= 80) {
      finish(null, 'fifty');
    } else if (repeated) {
      finish(null, 'repetition');
    }
  }

  @override
  Json view(int viewer) => {'board': board, 'quiet': quiet, 'last': last, 'hist': history, ...duelJson()};
}
