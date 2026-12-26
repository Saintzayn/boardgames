import 'game.dart';

/// Piece codes: 1 pawn, 2 knight, 3 bishop, 4 rook, 5 queen, 6 king.
/// Positive is white (seat 0), negative is black (seat 1).
/// Square 0 is a8, square 63 is h1.
class ChessMove {
  const ChessMove(this.from, this.to, [this.promo = 0]);
  final int from;
  final int to;
  final int promo;
}

class ChessGame extends Game with DuelRules {
  ChessGame() {
    _load('rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1');
  }

  ChessGame.fen(String fen) {
    _load(fen);
  }

  ChessGame.fromJson(Json j) {
    board = List<int>.from(j['board'] as List);
    castling = j['castling'] as String;
    ep = j['ep'] as int;
    halfmoves = j['half'] as int;
    history = List<String>.from(j['hist'] as List);
    last = j['last'] == null ? null : List<int>.from(j['last'] as List);
    readDuel(j);
  }

  late List<int> board;
  String castling = '';
  int ep = -1;
  int halfmoves = 0;
  List<String> history = [];
  List<int>? last;

  static const _letters = '.PNBRQK';

  void _load(String fen) {
    final p = fen.split(' ');
    board = [];
    for (final c in p[0].replaceAll('/', '').split('')) {
      final n = int.tryParse(c);
      if (n != null) {
        board.addAll(List.filled(n, 0));
      } else {
        final v = _letters.indexOf(c.toUpperCase());
        board.add(c == c.toUpperCase() ? v : -v);
      }
    }
    turn = p[1] == 'w' ? 0 : 1;
    castling = p[2] == '-' ? '' : p[2];
    ep = p[3] == '-' ? -1 : (8 - int.parse(p[3][1])) * 8 + 'abcdefgh'.indexOf(p[3][0]);
    halfmoves = int.parse(p[4]);
    countPosition(positionKey());
  }

  String positionKey() {
    // The en passant square only matters when a pawn can really use it.
    final usable = ep >= 0 && legalMoves().any((m) => m.to == ep && board[m.from].abs() == 1);
    return '${board.join(',')}|$turn|$castling|${usable ? ep : -1}';
  }

  static const _diag = [(-1, -1), (-1, 1), (1, -1), (1, 1)];
  static const _line = [(-1, 0), (1, 0), (0, -1), (0, 1)];
  static const _jumps = [(-2, -1), (-2, 1), (-1, -2), (-1, 2), (1, -2), (1, 2), (2, -1), (2, 1)];

  static bool _in(int r, int c) => r >= 0 && r < 8 && c >= 0 && c < 8;

  bool attacked(int sq, int bySeat) {
    final s = bySeat == 0 ? 1 : -1;
    final r = sq ~/ 8, c = sq % 8;
    for (final dc in const [-1, 1]) {
      if (_in(r + s, c + dc) && board[(r + s) * 8 + c + dc] == s) return true;
    }
    for (final (dr, dc) in _jumps) {
      if (_in(r + dr, c + dc) && board[(r + dr) * 8 + c + dc] == 2 * s) return true;
    }
    for (final (dirs, slider) in const [(_diag, 3), (_line, 4)]) {
      for (final (dr, dc) in dirs) {
        for (var k = 1; _in(r + dr * k, c + dc * k); k++) {
          final p = board[(r + dr * k) * 8 + c + dc * k];
          if (p == 0) continue;
          if (p == slider * s || p == 5 * s || (k == 1 && p == 6 * s)) return true;
          break;
        }
      }
    }
    return false;
  }

  bool inCheck(int seat) => attacked(board.indexOf(seat == 0 ? 6 : -6), 1 - seat);

  /// Moves that may still leave the own king in check.
  List<ChessMove> pseudoMoves() {
    final s = turn == 0 ? 1 : -1;
    final out = <ChessMove>[];
    for (var f = 0; f < 64; f++) {
      final p = board[f] * s;
      if (p <= 0) continue;
      final r = f ~/ 8, c = f % 8;
      if (p == 1) {
        final fr = r - s;
        void add(int t) {
          if (fr == 0 || fr == 7) {
            for (final q in const [5, 4, 3, 2]) {
              out.add(ChessMove(f, t, q));
            }
          } else {
            out.add(ChessMove(f, t));
          }
        }

        if (board[fr * 8 + c] == 0) {
          add(fr * 8 + c);
          if (r == (s == 1 ? 6 : 1) && board[(r - 2 * s) * 8 + c] == 0) {
            out.add(ChessMove(f, (r - 2 * s) * 8 + c));
          }
        }
        for (final dc in const [-1, 1]) {
          if (!_in(fr, c + dc)) continue;
          final t = fr * 8 + c + dc;
          if (board[t] * s < 0 || t == ep) add(t);
        }
        continue;
      }
      final dirs = switch (p) {
        2 => _jumps,
        3 => _diag,
        4 => _line,
        _ => const [..._diag, ..._line],
      };
      final reach = p == 2 || p == 6 ? 1 : 7;
      for (final (dr, dc) in dirs) {
        for (var k = 1; k <= reach && _in(r + dr * k, c + dc * k); k++) {
          final t = (r + dr * k) * 8 + c + dc * k;
          if (board[t] * s > 0) break;
          out.add(ChessMove(f, t));
          if (board[t] != 0) break;
        }
      }
      if (p == 6) {
        final home = turn == 0 ? 56 : 0;
        if (f == home + 4 && !attacked(f, 1 - turn)) {
          bool free(List<int> sq) => sq.every((x) => board[home + x] == 0);
          if (castling.contains(turn == 0 ? 'K' : 'k') &&
              free(const [5, 6]) &&
              !attacked(home + 5, 1 - turn)) {
            out.add(ChessMove(f, home + 6));
          }
          if (castling.contains(turn == 0 ? 'Q' : 'q') &&
              free(const [1, 2, 3]) &&
              !attacked(home + 3, 1 - turn)) {
            out.add(ChessMove(f, home + 2));
          }
        }
      }
    }
    return out;
  }

  /// Moves the pieces on [board] only; castling rights etc. are in [play].
  void _movePieces(ChessMove m) {
    final p = board[m.from];
    if (p.abs() == 1 && m.to == ep) board[m.to + (p > 0 ? 8 : -8)] = 0;
    if (p.abs() == 6 && (m.to - m.from).abs() == 2) {
      final right = m.to > m.from;
      final rook = right ? m.from + 3 : m.from - 4;
      board[right ? m.from + 1 : m.from - 1] = board[rook];
      board[rook] = 0;
    }
    board[m.to] = m.promo == 0 ? p : (p > 0 ? m.promo : -m.promo);
    board[m.from] = 0;
  }

  List<ChessMove> legalMoves() {
    final out = <ChessMove>[];
    final saved = board;
    for (final m in pseudoMoves()) {
      board = List.of(saved);
      _movePieces(m);
      if (!inCheck(turn)) out.add(m);
      board = saved;
    }
    return out;
  }

  /// Plays a legal move without looking for the end of the game.
  void play(ChessMove m) {
    final p = board[m.from];
    halfmoves = p.abs() == 1 || board[m.to] != 0 ? 0 : halfmoves + 1;
    _movePieces(m);
    ep = p.abs() == 1 && (m.to - m.from).abs() == 16 ? (m.from + m.to) ~/ 2 : -1;
    void lose(String c) => castling = castling.replaceAll(c, '');
    for (final sq in [m.from, m.to]) {
      switch (sq) {
        case 60:
          lose('K');
          lose('Q');
        case 4:
          lose('k');
          lose('q');
        case 63:
          lose('K');
        case 56:
          lose('Q');
        case 7:
          lose('k');
        case 0:
          lose('q');
      }
    }
    turn = 1 - turn;
  }

  static String squareName(int s) => '${'abcdefgh'[s % 8]}${8 - s ~/ 8}';

  String _san(ChessMove m, List<ChessMove> legal) {
    final p = board[m.from].abs();
    if (p == 6 && (m.to - m.from).abs() == 2) return m.to > m.from ? 'O-O' : 'O-O-O';
    final takes = board[m.to] != 0 || (p == 1 && m.to == ep);
    final b = StringBuffer();
    if (p == 1) {
      if (takes) b.write('abcdefgh'[m.from % 8]);
    } else {
      b.write(_letters[p]);
      final twins = legal.where((o) => o.to == m.to && o.from != m.from && board[o.from].abs() == p).toList();
      if (twins.isNotEmpty) {
        if (twins.every((o) => o.from % 8 != m.from % 8)) {
          b.write(squareName(m.from)[0]);
        } else if (twins.every((o) => o.from ~/ 8 != m.from ~/ 8)) {
          b.write(squareName(m.from)[1]);
        } else {
          b.write(squareName(m.from));
        }
      }
    }
    if (takes) b.write('x');
    b.write(squareName(m.to));
    if (m.promo != 0) b.write('=${_letters[m.promo]}');
    return b.toString();
  }

  bool get _deadPosition {
    final rest = <int>[];
    for (var i = 0; i < 64; i++) {
      if (board[i] != 0 && board[i].abs() != 6) rest.add(i);
    }
    if (rest.isEmpty) return true;
    if (rest.any((i) => board[i].abs() != 2 && board[i].abs() != 3)) return false;
    if (rest.length == 1) return true;
    // Only bishops, all on one square colour.
    return rest.every((i) => board[i].abs() == 3 && (i ~/ 8 + i % 8) % 2 == (rest[0] ~/ 8 + rest[0] % 8) % 2);
  }

  @override
  void apply(int player, Json move) {
    if (applyDuelAction(player, move)) return;
    final legal = legalMoves();
    final promo = move['p'] as int? ?? 0;
    final m = legal.where((x) => x.from == move['f'] && x.to == move['t'] && x.promo == promo).firstOrNull;
    if (m == null) throw const GameError('Bu hamle geçerli değil.', 'That move is not legal.');
    var san = _san(m, legal);
    play(m);
    last = [m.from, m.to];
    if (drawOfferBy == 1 - player) drawOfferBy = null;
    final check = inCheck(turn);
    final stuck = legalMoves().isEmpty;
    final repeated = countPosition(positionKey());
    if (stuck) {
      finish(check ? player : null, check ? 'mate' : 'stalemate');
    } else if (_deadPosition) {
      finish(null, 'material');
    } else if (halfmoves >= 100) {
      finish(null, 'fifty');
    } else if (repeated) {
      finish(null, 'repetition');
    }
    if (check) san += stuck ? '#' : '+';
    history.add(san);
  }

  @override
  Json view(int viewer) => {
    'board': board,
    'castling': castling,
    'ep': ep,
    'half': halfmoves,
    'hist': history,
    'last': last,
    ...duelJson(),
  };
}
