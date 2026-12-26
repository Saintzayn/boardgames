import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/checkers.dart';
import '../engine/chess.dart';
import '../engine/game.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'match.dart';
import 'retro.dart';
import 'theme.dart';

/// Chess and checkers share this screen: an 8x8 board, two players.
class DuelView extends StatefulWidget {
  const DuelView(this.session, {super.key});
  final GameSession session;
  @override
  State<DuelView> createState() => _DuelViewState();
}

class _DuelViewState extends State<DuelView> with SingleTickerProviderStateMixin {
  GameSession get s => widget.session;
  bool get chess => s.gameId == 'chess';

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
    value: 1,
  );
  String _lastKey = '';

  /// Squares chosen so far: the piece, then each stop of a multiple capture.
  List<int> _path = [];
  bool _turned = false;

  late DuelRules _g;
  late List<int> _board;
  late List<int>? _last;
  List<List<int>> _moves = const [];

  bool get _mine => !_g.over && (s.shared || s.seat == _g.turn);

  void _read() {
    if (chess) {
      final g = ChessGame.fromJson(s.view);
      _g = g;
      _board = g.board;
      _last = g.last;
      _moves = _mine
          ? [
              for (final m in g.legalMoves()) [m.from, m.to],
            ]
          : const [];
    } else {
      final g = CheckersGame.fromJson(s.view);
      _g = g;
      _board = g.board;
      _last = g.last;
      _moves = _mine ? g.legalMoves() : const [];
    }
    final key = '$_last${_g.turn}${_board.join()}';
    if (key != _lastKey) {
      _lastKey = key;
      _path = [];
      if (_last != null) _slide.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  List<String> get _history => chess ? (_g as ChessGame).history : (_g as CheckersGame).history;

  bool _startsWith(List<int> m, List<int> p) {
    if (m.length < p.length) return false;
    for (var i = 0; i < p.length; i++) {
      if (m[i] != p[i]) return false;
    }
    return true;
  }

  Set<int> get _targets => _path.isEmpty
      ? const {}
      : {
          for (final m in _moves)
            if (m.length > _path.length && _startsWith(m, _path)) m[_path.length],
        };

  Future<void> _tap(int sq) async {
    if (!_mine) return;
    if (_targets.contains(sq)) {
      final path = [..._path, sq];
      if (!_moves.any((m) => m.length == path.length && _startsWith(m, path))) {
        setState(() => _path = path); // more captures to pick
        return;
      }
      setState(() => _path = []);
      if (!chess) return s.send({'path': path});
      int? promo;
      if (_board[path[0]].abs() == 1 && (sq < 8 || sq > 55)) {
        promo = await _askPromotion(_g.turn == 0 ? 1 : -1);
        if (promo == null) return;
      }
      s.send({'f': path[0], 't': sq, 'p': promo ?? 0});
      return;
    }
    if (_moves.any((m) => m[0] == sq)) {
      setState(() => _path = _path.length == 1 && _path[0] == sq ? [] : [sq]);
      return;
    }
    if (!chess && _board[sq] * (_g.turn == 0 ? 1 : -1) > 0) {
      if ((_g as CheckersGame).mustCapture) {
        toast(
          context,
          tx(
            'Taş yemek zorundasın. Oynayabilenler işaretli.',
            'You must capture. Pieces that can are marked.',
          ),
        );
      }
    }
    setState(() => _path = []);
  }

  Future<int?> _askPromotion(int sign) => showDialog<int>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(tx('Terfi', 'Promote')),
          content: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final p in const [5, 4, 3, 2])
                InkWell(
                  onTap: () => Navigator.pop(c, p),
                  child: Drawing(
                    p,
                    (cv, z) => drawChessPiece(cv, p * sign, z.center(Offset.zero), 60),
                    width: 62,
                  ),
                ),
            ],
          ),
        ),
      );

  Future<void> _resign() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tx('Pes edilsin mi?', 'Resign?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx('Vazgeç', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tx('Pes et', 'Resign'))),
        ],
      ),
    );
    if (yes == true) s.send({'a': 'resign'}, as: s.shared ? _g.turn : null);
  }

  String get _reason => switch (_g.reason) {
        'mate' => tx('Şah mat', 'Checkmate'),
        'stalemate' => tx('Pat', 'Stalemate'),
        'resign' => tx('Rakip pes etti', 'Opponent resigned'),
        'agreed' => tx('Anlaşmayla', 'By agreement'),
        'repetition' => tx('Aynı konum üç kez tekrarlandı', 'The position repeated three times'),
        'fifty' => tx('Uzun süre taş alınmadı', 'No progress for too long'),
        'material' => tx('Kazanmaya yetecek taş kalmadı', 'Not enough pieces to win'),
        'blocked' => tx('Rakibin hamlesi kalmadı', 'The opponent has no moves'),
        'captured' => tx('Bütün taşlar yendi', 'Every piece was captured'),
        _ => '',
      };

  Widget _player(int seat) {
    final active = !_g.over && _g.turn == seat;
    final taken = _taken(seat);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(color: active ? kPaper : kPanel, borderRadius: cut(12)),
      child: Row(
        children: [
          Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: seat == 0 ? const Color(0xFFFFFBEF) : const Color(0xFF2B2A30),
              border: Border.all(color: active ? kInk : kMuted, width: 2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              s.names[seat],
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: active ? kInk : kPaper),
            ),
          ),
          if (s.isBot(seat)) Icon(Icons.smart_toy, size: 18, color: active ? kInk : kMuted),
          if (!s.online(seat)) Icon(Icons.wifi_off, size: 18, color: active ? kInk : kMuted),
          const SizedBox(width: 8),
          if (chess)
            Drawing(
              taken.join(','),
              (c, z) {
                for (final (i, p) in taken.indexed) {
                  drawChessPiece(c, p, Offset(12 + i * 12, z.height / 2), 24);
                }
              },
              width: 12.0 * taken.length + 12,
              height: 24,
            )
          else
            Text(
              '${(_g as CheckersGame).count(seat)}',
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: active ? kInk : kPaper),
            ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }

  /// Enemy pieces [seat] has captured, strongest first.
  List<int> _taken(int seat) {
    if (!chess) return const [];
    final sign = seat == 0 ? -1 : 1;
    const start = [0, 8, 2, 2, 2, 1];
    return [
      for (var p = 5; p > 0; p--)
        for (var i = _board.where((x) => x == p * sign).length; i < start[p]; i++) p * sign,
    ];
  }

  @override
  Widget build(BuildContext context) {
    _read();
    final flip = (s.seat == 1 && !s.shared) != _turned;
    final top = flip ? 0 : 1;
    final offer = _g.drawOfferBy;
    final playing = s.seat >= 0;
    final controls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_g.over)
          ResultBar(
            s,
            _g.winner == null
                ? tx('Berabere', 'Draw')
                : tx('${s.names[_g.winner!]} kazandı!', '${s.names[_g.winner!]} wins!'),
            _reason,
          )
        else ...[
          if (chess && (_g as ChessGame).inCheck(_g.turn))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                tx('Şah!', 'Check!'),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFFFB3A7), fontWeight: FontWeight.w800, fontSize: 17),
              ),
            ),
          if (offer != null && playing && (s.shared || offer != s.seat)) ...[
            Text(
              tx('${s.names[offer]} beraberlik öneriyor.', '${s.names[offer]} offers a draw.'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => s.send({'a': 'draw'}, as: 1 - offer),
                    child: Text(tx('Kabul et', 'Accept')),
                  ),
                ),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => s.send({'a': 'nodraw'}, as: 1 - offer),
                    child: Text(tx('Reddet', 'Decline')),
                  ),
                ),
              ],
            ),
          ] else if (playing)
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed:
                        offer != null ? null : () => s.send({'a': 'draw'}, as: s.shared ? _g.turn : null),
                    child: Text(offer != null ? tx('Önerildi', 'Offered') : tx('Berabere?', 'Draw?')),
                  ),
                ),
                Expanded(
                  child: OutlinedButton(onPressed: _resign, child: Text(tx('Pes et', 'Resign'))),
                ),
                IconButton(
                  tooltip: tx('Tahtayı çevir', 'Flip the board'),
                  onPressed: () => setState(() => _turned = !_turned),
                  icon: const Icon(Icons.swap_vert),
                ),
              ],
            ),
        ],
      ],
    );

    final board = LayoutBuilder(
      builder: (context, b) {
        final size = min(b.maxWidth, b.maxHeight);
        return Center(
          child: GestureDetector(
            key: const ValueKey('board'),
            onTapUp: (d) {
              final q = size / 8;
              final x = (d.localPosition.dx ~/ q).clamp(0, 7), y = (d.localPosition.dy ~/ q).clamp(0, 7);
              final sq = y * 8 + x;
              _tap(flip ? 63 - sq : sq);
            },
            child: ClipRRect(
              borderRadius: cut(8),
              child: CustomPaint(
                size: Size.square(size),
                painter: BoardPainter(
                  chess: chess,
                  board: _board,
                  last: _last,
                  path: _path,
                  targets: _targets,
                  movable: !chess && _mine && _path.isEmpty && (_g as CheckersGame).mustCapture
                      ? {for (final m in _moves) m[0]}
                      : const {},
                  check: chess && (_g as ChessGame).inCheck(_g.turn)
                      ? _board.indexOf(_g.turn == 0 ? 6 : -6)
                      : -1,
                  flip: flip,
                  slide: _slide,
                ),
              ),
            ),
          ),
        );
      },
    );

    return LayoutBuilder(
      builder: (context, b) {
        if (b.maxWidth > b.maxHeight * 1.05 && b.maxWidth > 640) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(child: AspectRatio(aspectRatio: 1, child: board)),
                  const SizedBox(width: 22),
                  SizedBox(
                    width: min(340, b.maxWidth * .36),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _player(top),
                        const SizedBox(height: 12),
                        Expanded(child: _MoveList(_history, chess)),
                        const SizedBox(height: 12),
                        controls,
                        const SizedBox(height: 12),
                        _player(1 - top),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
          child: Column(
            children: [
              _player(top),
              const SizedBox(height: 8),
              Expanded(child: board),
              SizedBox(
                height: 36,
                child: ListView(
                  reverse: true,
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = _history.length - 1; i >= max(0, _history.length - 30); i--)
                      Center(child: _Move(_history[i], chess, i.isEven, latest: i == _history.length - 1)),
                  ],
                ),
              ),
              _player(1 - top),
              const SizedBox(height: 10),
              controls,
            ],
          ),
        );
      },
    );
  }
}

/// One move: the piece that moved, then where it went.
class _Move extends StatelessWidget {
  const _Move(this.text, this.chess, this.white, {this.latest = false});
  final String text;
  final bool chess;
  final bool white;
  final bool latest;

  @override
  Widget build(BuildContext context) {
    final sign = white ? 1 : -1;
    final letter = chess ? 'PNBRQK'.indexOf(text[0]) : (text[0] == 'K' ? 1 : 0);
    final castling = chess && text[0] == 'O';
    final piece = castling ? 6 : max(letter, 0) + 1;
    final label = !castling && letter > 0 ? text.substring(1) : text;
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 3, 9, 3),
      decoration: BoxDecoration(
        color: latest ? kTile : Colors.transparent,
        borderRadius: cut(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Drawing(
            (piece, white, chess),
            (c, s) => chess
                ? drawChessPiece(c, piece * sign, s.center(Offset.zero), 27)
                : drawStone(c, s.center(Offset.zero), 9.5, white, piece == 2),
            width: 26,
          ),
          const SizedBox(width: 5),
          Text(label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
        ],
      ),
    );
  }
}

class _MoveList extends StatelessWidget {
  const _MoveList(this.moves, this.chess);
  final List<String> moves;
  final bool chess;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: kTableDeep, borderRadius: cut(12)),
        child: moves.isEmpty
            ? Center(
                child: Text(
                  tx('Hamleler burada görünecek.', 'Moves will appear here.'),
                  style: const TextStyle(color: kMuted),
                ),
              )
            : ListView(
                reverse: true,
                padding: const EdgeInsets.all(10),
                children: [
                  for (var i = (moves.length - 1) ~/ 2; i >= 0; i--)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 1),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 34,
                            child: Text('${i + 1}.', style: const TextStyle(color: kMuted)),
                          ),
                          for (final j in [i * 2, i * 2 + 1])
                            Expanded(
                              child: j < moves.length
                                  ? FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerLeft,
                                      child: _Move(moves[j], chess, j.isEven, latest: j == moves.length - 1),
                                    )
                                  : const SizedBox(),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
      );
}

/// Draws an 8x8 board; also used by the rules lessons.
class BoardPainter extends CustomPainter {
  BoardPainter({
    required this.chess,
    required this.board,
    required this.last,
    required this.path,
    required this.targets,
    required this.movable,
    required this.check,
    required this.flip,
    required this.slide,
  }) : super(repaint: slide);

  final bool chess;
  final List<int> board;
  final List<int>? last;
  final List<int> path;
  final Set<int> targets;
  final Set<int> movable;
  final int check;
  final bool flip;
  final Animation<double> slide;

  @override
  void paint(Canvas c, Size size) => Retro.paint(c, size, _paint, facets: .3);

  void _paint(Canvas c, Size size) {
    final q = size.width / 8;
    int at(int i) => flip ? 63 - i : i;
    Offset mid(int sq) => Offset((at(sq) % 8 + .5) * q, (at(sq) ~/ 8 + .5) * q);
    Rect cell(int sq) => Rect.fromCenter(center: mid(sq), width: q, height: q);
    final light = Paint()..color = chess ? const Color(0xFFDDD0AC) : const Color(0xFFE3CC9F);
    final dark = Paint()..color = chess ? const Color(0xFF6D8068) : const Color(0xFF9C5A3E);
    c.drawRect(Offset.zero & size, light);
    for (var i = 0; i < 64; i++) {
      if ((i ~/ 8 + i % 8).isOdd) c.drawRect(cell(i), dark);
    }
    // Every square is a tile with chamfered edges.
    for (var i = 0; i < 64; i++) {
      final r = cell(i), e = q * .055;
      final n = r.deflate(e);
      void side(List<Offset> p, Color col) => c.drawPath(Path()..addPolygon(p, true), Paint()..color = col);
      side([r.topLeft, r.topRight, n.topRight, n.topLeft], const Color(0x40FFF6DC));
      side([r.topLeft, n.topLeft, n.bottomLeft, r.bottomLeft], const Color(0x26FFF6DC));
      side([r.topRight, r.bottomRight, n.bottomRight, n.topRight], const Color(0x2E1C1226));
      side([r.bottomLeft, n.bottomLeft, n.bottomRight, r.bottomRight], const Color(0x471C1226));
    }
    final glow = Paint()..color = kSun.withValues(alpha: .45);
    if (last != null) {
      c.drawRect(cell(last!.first), glow);
      c.drawRect(cell(last!.last), glow);
    }
    if (check >= 0) c.drawRect(cell(check), Paint()..color = kCoral.withValues(alpha: .75));
    for (final p in path) {
      c.drawRect(cell(p), Paint()..color = kSun.withValues(alpha: .85));
    }
    if (chess) {
      for (var i = 0; i < 8; i++) {
        final col = i.isEven ? const Color(0xFF6D8068) : const Color(0xFFDDD0AC);
        drawText(
          c,
          'abcdefgh'[flip ? 7 - i : i],
          Offset((i + .9) * q, size.height - q * .11),
          q * .17,
          i.isEven ? const Color(0xFFDDD0AC) : const Color(0xFF6D8068),
        );
        drawText(c, '${flip ? i + 1 : 8 - i}', Offset(q * .09, (i + .13) * q), q * .17, col);
      }
    }

    void piece(int code, Offset o) =>
        chess ? drawChessPiece(c, code, o, q) : drawStone(c, o, q * .38, code > 0, code.abs() == 2);

    // While a capture is being picked, show the piece on its latest stop.
    final held = path.length > 1 ? path.first : -1;
    final moving = slide.value < 1 && last != null ? last!.last : -1;
    for (var i = 0; i < 64; i++) {
      if (board[i] == 0 || i == held || i == moving) continue;
      piece(board[i], mid(i));
    }
    if (held >= 0) piece(board[held], mid(path.last));
    if (moving >= 0 && board[moving] != 0) {
      final legs = last!.length - 1;
      final t = Curves.easeOut.transform(slide.value) * legs;
      final leg = min(t.floor(), legs - 1);
      piece(board[moving], Offset.lerp(mid(last![leg]), mid(last![leg + 1]), t - leg)!);
    }
    final ring = Paint()
      ..color = kSun
      ..style = PaintingStyle.stroke
      ..strokeWidth = q * .07;
    for (final m in movable) {
      c.drawCircle(mid(m), q * .44, ring);
    }
    for (final t in targets) {
      if (board[t] != 0) {
        c.drawCircle(mid(t), q * .44, ring..color = kInk.withValues(alpha: .55));
      } else {
        c.drawCircle(mid(t), q * .17, Paint()..color = kInk.withValues(alpha: .6));
      }
    }
  }

  @override
  bool shouldRepaint(BoardPainter old) => true;
}
