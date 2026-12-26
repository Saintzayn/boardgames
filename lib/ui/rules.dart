import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/catan.dart';
import '../engine/checkers.dart';
import '../engine/chess.dart';
import '../engine/game.dart';
import '../engine/land.dart';
import '../engine/vault.dart';
import 'app_state.dart';
import 'art.dart';
import 'colony_view.dart';
import 'duel_view.dart';
import 'land_view.dart';
import 'theme.dart';
import 'vault_art.dart';
import 'vault_view.dart';
import 'widgets.dart';
import 'words_view.dart';

/// Short illustrated lessons; chess and checkers ones can be played with.
void showLessons(BuildContext context, String game) => showPanel<void>(context, (_) => LessonPanel(game));

/// Lets the player pick which game to read about.
void showLessonMenu(BuildContext context) => showPanel<void>(
      context,
      (c) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Text(tx('Kuralları öğren', 'Learn the rules'), style: kDisplay.copyWith(fontSize: 27)),
          for (final id in gameCatalog.keys)
            OptionTile(
              icon: gameIcon(id),
              title: gameName(id),
              subtitle: tx('${lessonCount(id)} kısa sayfa', '${lessonCount(id)} short pages'),
              onTap: () => showLessons(c, id),
            ),
        ],
      ),
    );

int lessonCount(String id) => _lessonsFor(id).length;

List<_Lesson> _lessonsFor(String id) => switch (id) {
      'chess' => _chess(),
      'checkers' => _checkers(),
      'words' => _words(),
      'land' => _land(),
      'vault' => _vault(),
      _ => _colony(),
    };

class _Lesson {
  const _Lesson(this.title, this.text, this.picture);
  final String title;
  final String text;
  final Widget picture;
}

class LessonPanel extends StatefulWidget {
  const LessonPanel(this.game, {super.key});
  final String game;
  @override
  State<LessonPanel> createState() => _LessonPanelState();
}

class _LessonPanelState extends State<LessonPanel> {
  int _at = 0;

  @override
  Widget build(BuildContext context) {
    final lessons = _lessonsFor(widget.game);
    final l = lessons[_at];
    final last = _at == lessons.length - 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${gameName(widget.game)}  ${_at + 1}/${lessons.length}',
          style: const TextStyle(color: kMuted, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(l.title, style: kDisplay.copyWith(fontSize: 26)),
        const SizedBox(height: 14),
        // A fixed height keeps the buttons in place from page to page.
        SizedBox(
          height: 280,
          child: Center(key: ValueKey('${widget.game}$_at'), child: l.picture),
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 92),
          child: Text(l.text, style: const TextStyle(fontSize: 16, height: 1.42)),
        ),
        const SizedBox(height: 10),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _at == 0 ? null : () => setState(() => _at--),
                child: Text(tx('Geri', 'Back')),
              ),
            ),
            Expanded(
              child: FilledButton(
                onPressed: () => last ? Navigator.pop(context) : setState(() => _at++),
                child: Text(last ? tx('Anladım', 'Got it') : tx('İleri', 'Next')),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

// ---- Chess and checkers ----

/// A small board on which one piece can be moved over and over.
class _TryBoard extends StatefulWidget {
  const _TryBoard.chess(this.fen, this.piece) : men = null;
  const _TryBoard.checkers(this.men, this.piece) : fen = null;

  final String? fen;
  final Map<int, int>? men;

  /// Square of the piece to move, or -1 for a picture only.
  final int piece;
  @override
  State<_TryBoard> createState() => _TryBoardState();
}

class _TryBoardState extends State<_TryBoard> with SingleTickerProviderStateMixin {
  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late ChessGame _chess;
  late CheckersGame _checkers;
  late int _piece;
  List<int> _path = [];
  List<int>? _last;

  bool get _isChess => widget.fen != null;
  List<int> get _board => _isChess ? _chess.board : _checkers.board;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  void _reset() {
    if (_isChess) {
      _chess = ChessGame.fen(widget.fen!);
    } else {
      _checkers = CheckersGame.position([for (var i = 0; i < 64; i++) widget.men![i] ?? 0], 0);
    }
    _piece = widget.piece;
    _path = [_piece];
    _last = null;
  }

  List<List<int>> get _moves {
    if (_piece < 0) return const [];
    if (!_isChess) return _checkers.legalMoves().where((m) => m[0] == _piece).toList();
    return [
      for (final m in _chess.legalMoves())
        if (m.from == _piece && _board[m.to] != -6) [m.from, m.to],
    ];
  }

  Set<int> get _targets => {
        for (final m in _moves)
          if (m.length > _path.length && m.take(_path.length).join(',') == _path.join(',')) m[_path.length],
      };

  void _tap(int sq) {
    if (!_targets.contains(sq)) return;
    final path = [..._path, sq];
    setState(() {
      if (_moves.any((m) => m.length > path.length && m.take(path.length).join(',') == path.join(','))) {
        _path = path;
        return;
      }
      if (_isChess) {
        final m = _chess.legalMoves().firstWhere((m) => m.from == _piece && m.to == sq);
        _chess.play(m);
        _chess.turn = 0; // the learner keeps moving
      } else {
        _checkers.apply(0, {'path': path});
        _checkers
          ..isOver = false
          ..turn = 0;
      }
      _last = path;
      _piece = sq;
      _path = [sq];
      _slide.forward(from: 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    const size = 240.0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          key: const ValueKey('try-board'),
          onTapUp: (d) => _tap(
            (d.localPosition.dy ~/ (size / 8)).clamp(0, 7) * 8 +
                (d.localPosition.dx ~/ (size / 8)).clamp(0, 7),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CustomPaint(
              size: const Size.square(size),
              painter: BoardPainter(
                chess: _isChess,
                board: _board,
                last: _last,
                path: _piece < 0 ? const [] : _path,
                targets: _targets,
                movable: const {},
                check: _isChess && _chess.inCheck(1) ? _board.indexOf(-6) : -1,
                flip: false,
                slide: _slide,
              ),
            ),
          ),
        ),
        SizedBox(
          height: 36,
          child: _last == null
              ? Center(
                  child: Text(
                    _piece < 0
                        ? ''
                        : tx('Dene: işaretli karelerden birine dokun.', 'Try it: tap a marked square.'),
                    style: const TextStyle(color: kSun, fontWeight: FontWeight.w600),
                  ),
                )
              : TextButton.icon(
                  style: TextButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: () => setState(_reset),
                  icon: const Icon(Icons.refresh, size: 18),
                  label: Text(tx('Baştan', 'Reset')),
                ),
        ),
      ],
    );
  }
}

List<_Lesson> _chess() => [
      _Lesson(
        tx('Piyon', 'Pawn'),
        tx(
          'Bir kare ileri gider, ilk hamlesinde isterse iki kare. Taşı ise çapraz ileriden alır.',
          'Moves one square forward, or two on its first move. It captures diagonally forward.',
        ),
        const _TryBoard.chess('k7/8/8/8/8/3p4/4P3/7K w - - 0 1', 52),
      ),
      _Lesson(
        tx('At', 'Knight'),
        tx(
          'L çizer: iki kare düz, bir kare yana. Taşların üstünden atlayabilen tek taştır.',
          'Moves in an L: two squares straight, one to the side. It is the only piece that can jump over others.',
        ),
        const _TryBoard.chess('k7/8/2p5/2PpP3/3N4/2PPP3/8/7K w - - 0 1', 35),
      ),
      _Lesson(
        tx('Fil', 'Bishop'),
        tx(
          'Çapraz gider, istediği kadar. Hep aynı renkteki karelerde kalır.',
          'Moves diagonally, as far as it likes. It always stays on squares of one colour.',
        ),
        const _TryBoard.chess('k7/8/8/8/3B4/8/8/7K w - - 0 1', 35),
      ),
      _Lesson(
        tx('Kale', 'Rook'),
        tx(
          'Düz gider: ileri, geri ve yanlara, istediği kadar.',
          'Moves straight: forward, back and sideways, any distance.',
        ),
        const _TryBoard.chess('k7/8/8/8/3R4/8/8/7K w - - 0 1', 35),
      ),
      _Lesson(
        tx('Vezir', 'Queen'),
        tx(
          'En güçlü taş. Hem kale hem fil gibi gider.',
          'The strongest piece. It moves like a rook and a bishop combined.',
        ),
        const _TryBoard.chess('k7/8/8/8/3Q4/8/8/7K w - - 0 1', 35),
      ),
      _Lesson(
        tx('Şah', 'King'),
        tx(
          'Her yöne bir kare gider. Rakibin saldırdığı bir kareye giremez.',
          'Moves one square in any direction. It can never step onto an attacked square.',
        ),
        const _TryBoard.chess('k7/8/8/8/3K4/8/8/8 w - - 0 1', 35),
      ),
      _Lesson(
        tx('Rok', 'Castling'),
        tx(
          'Şahı iki kare yana oynat, kale öbür yanına geçer. Şah ve kale hiç oynamamış, araları boş olmalı. Şah tehdit altındayken yapılamaz.',
          'Move the king two squares sideways and the rook hops over. Neither may have moved, the squares between must be empty, and the king may not be in check.',
        ),
        const _TryBoard.chess('2k5/8/8/8/8/8/5PPP/R3K2R w KQ - 0 1', 60),
      ),
      _Lesson(
        tx('Terfi', 'Promotion'),
        tx(
          'Son sıraya ulaşan piyon başka bir taşa dönüşür. Oyunda hangisi olacağını sen seçersin, genelde vezir.',
          'A pawn that reaches the last row becomes another piece. In a game you choose which, usually a queen.',
        ),
        const _TryBoard.chess('8/4P3/8/8/8/8/8/k6K w - - 0 1', 12),
      ),
      _Lesson(
        tx('Geçerken alma', 'En passant'),
        tx(
          'Rakip piyon iki kare atlayıp yanına gelirse, hemen sonraki hamlede onu çaprazdan alabilirsin.',
          'If an enemy pawn lands beside yours with a two-square step, you may capture it diagonally on the very next move.',
        ),
        const _TryBoard.chess('k7/8/8/3pP3/8/8/8/7K w - d6 0 1', 28),
      ),
      _Lesson(
        tx('Şah mat', 'Checkmate'),
        tx(
          'Şah tehdit altındaysa kurtarmak zorunludur. Kurtuluş yoksa şah mat olur ve oyun biter. Kaleyi en üst sıraya götür: siyah şahın kaçacak yeri kalmaz.',
          'A king in check must be saved. If it cannot be, that is checkmate and the game ends. Take the rook to the top row: the black king has nowhere to go.',
        ),
        const _TryBoard.chess('6k1/5ppp/8/8/8/8/8/R6K w - - 0 1', 56),
      ),
      _Lesson(
        tx('Beraberlik', 'Draws'),
        tx(
          'Burada sıra siyahta: şahı tehdit altında değil ama oynayacak hamlesi yok. Buna pat denir ve oyun berabere biter. Aynı konumun üç kez tekrarı ve anlaşma da beraberliktir.',
          'Black is to move here: the king is not in check but has no legal move. This is stalemate, a draw. Repeating a position three times or agreeing also draws.',
        ),
        const _TryBoard.chess('7k/5Q2/6K1/8/8/8/8/8 w - - 0 1', -1),
      ),
    ];

List<_Lesson> _checkers() => [
      _Lesson(
        tx('Hareket', 'Moving'),
        tx(
          'Yalnız koyu karelerde oynanır. Taşlar çapraz ve bir kare ileri gider.',
          'Only the dark squares are used. Men move one square diagonally forward.',
        ),
        const _TryBoard.checkers({42: 1}, 42),
      ),
      _Lesson(
        tx('Taş yeme', 'Capturing'),
        tx(
          'Çaprazındaki rakibin arkası boşsa üstünden atlayıp onu yersin. Yiyebiliyorsan yemek zorundasın. Birkaç seçenek varsa istediğini seçersin.',
          'If the square behind a diagonal neighbour is empty, jump over it to capture. When you can capture you must, but you may choose which capture.',
        ),
        const _TryBoard.checkers({42: 1, 35: -1}, 42),
      ),
      _Lesson(
        tx('Zincirleme', 'Chains'),
        tx(
          'Yedikten sonra yeni bir taş yiyebiliyorsan aynı hamlede devam edersin. Her durağa sırayla dokun.',
          'If you can capture again after a jump, you carry on in the same move. Tap each stop in turn.',
        ),
        const _TryBoard.checkers({58: 1, 51: -1, 37: -1, 21: -1}, 58),
      ),
      _Lesson(
        tx('Dama olmak', 'Becoming a king'),
        tx(
          'Son sıraya ulaşan taş dama olur ve taç alır. Dama yine birer kare gider ama geriye de oynayabilir.',
          'A man that reaches the last row becomes a king and gets a crown. Kings still move one square, but backwards too.',
        ),
        const _TryBoard.checkers({10: 1}, 10),
      ),
      _Lesson(
        tx('Kazanmak', 'Winning'),
        tx(
          'Beyaz başlar. Rakibin bütün taşlarını yiyen ya da onu hamlesiz bırakan kazanır.',
          'White moves first. You win by capturing every enemy piece or leaving your opponent without a move.',
        ),
        _TryBoard.checkers({
          for (var i = 0; i < 64; i++)
            if ((i ~/ 8 + i % 8).isOdd && (i < 24 || i > 39)) i: i < 24 ? -1 : 1,
        }, -1),
      ),
    ];

// ---- Colony ----

Widget _canvas(String id, void Function(Canvas c, Offset o) draw) =>
    Drawing(id, (c, s) => draw(c, s.center(Offset.zero)), width: 340, height: 270);

Offset _corner(Offset o, double r, int i) => o + Offset(sin(pi / 3 * i), -cos(pi / 3 * i)) * r;

Widget _row(Widget left, String text, [Widget? right]) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 58, height: 34, child: Center(child: left)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          ),
          if (right != null) right,
        ],
      ),
    );

Widget _points(int n) => Text(
      '$n',
      style: const TextStyle(color: kSun, fontWeight: FontWeight.w800, fontSize: 20),
    );

Widget _cost(List<int> cost) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var r = 0; r < 5; r++)
          for (var i = 0; i < cost[r]; i++)
            Container(
              width: 28,
              height: 28,
              margin: const EdgeInsets.only(left: 3),
              decoration: BoxDecoration(color: kTerrain[r], borderRadius: BorderRadius.circular(6)),
              child: Center(child: ResourceIcon(r, size: 21)),
            ),
      ],
    );

Widget _piece(String kind) => Drawing(
      kind,
      (c, s) {
        final o = s.center(Offset.zero);
        final col = kSeatColors[0];
        switch (kind) {
          case 'road':
            drawRoad(c, o - const Offset(24, 0), o + const Offset(24, 0), 8, col);
          case 'settle':
            drawHouse(c, o, 20, col);
          default:
            drawCity(c, o + const Offset(0, 3), 21, col);
        }
      },
      width: 50,
      height: 34,
    );

List<_Lesson> _colony() => [
      _Lesson(
        tx('Amaç: 10 puan', 'Goal: 10 points'),
        tx(
          'Kendi sıranda 10 puana ilk ulaşan kazanır. En uzun yol en az 5 parça, en büyük ordu en az 3 şövalye ister ve başkası geçerse el değiştirir.',
          'The first to reach 10 points on their own turn wins. Longest road needs at least 5 pieces and largest army 3 knights; both change hands when someone beats you.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _row(_piece('settle'), tx('Köy', 'Settlement'), _points(1)),
            _row(_piece('city'), tx('Şehir', 'City'), _points(2)),
            _row(_piece('road'), tx('En uzun yol', 'Longest road'), _points(2)),
            _row(const Icon(Icons.shield, size: 28), tx('En büyük ordu', 'Largest army'), _points(2)),
            _row(
              const Icon(Icons.auto_awesome, size: 26),
              tx('Zafer puanı kartı', 'Victory point card'),
              _points(1),
            ),
          ],
        ),
      ),
      _Lesson(
        tx('Kaynak toplamak', 'Getting resources'),
        tx(
          'Turuna zar atarak başlarsın. Gelen sayının altıgenine komşu her köy 1, her şehir 2 kart alır. Burada 8 gelirse kırmızı 1, mavi 2 buğday alır.',
          'You start your turn by rolling. Every settlement touching a hex with that number gets 1 card, every city gets 2. If an 8 is rolled here, red gets 1 wheat and blue gets 2.',
        ),
        _canvas('gain', (c, o) {
          const r = 92.0;
          drawTile(c, 3, o, r);
          drawNumber(c, 8, o, r);
          drawHouse(c, _corner(o, r, 5), 30, kSeatColors[0]);
          drawCity(c, _corner(o, r, 2), 31, kSeatColors[1]);
        }),
      ),
      _Lesson(
        tx('Nereye kurulur?', 'Where to build'),
        tx(
          'Köyler köşelere, yollar kenarlara kurulur. Bir köyün hemen yanındaki köşeler kapalıdır (kırmızı); en az iki yol uzağa kurabilirsin (sarı). Yeni köy kendi yoluna bağlı olmalı.',
          'Settlements go on corners, roads on edges. The corners right next to a settlement are closed (red); you can build two or more roads away (yellow). New ones must touch your own road.',
        ),
        _canvas('place', (c, o) {
          const r = 92.0;
          drawTile(c, 0, o, r);
          drawNumber(c, 5, o, r);
          drawRoad(c, _corner(o, r, 0), _corner(o, r, 1), 12, kSeatColors[0]);
          drawRoad(c, _corner(o, r, 1), _corner(o, r, 2), 12, kSeatColors[0]);
          drawHouse(c, _corner(o, r, 0), 30, kSeatColors[0]);
          for (final i in const [1, 5]) {
            final p = _corner(o, r, i);
            final x = Paint()
              ..color = kPaper
              ..strokeWidth = 4
              ..strokeCap = StrokeCap.round;
            c.drawCircle(p, 14, Paint()..color = const Color(0xFFC42B1F));
            c.drawLine(p - const Offset(5, 5), p + const Offset(5, 5), x);
            c.drawLine(p + const Offset(5, -5), p + const Offset(-5, 5), x);
          }
          final ok = _corner(o, r, 2);
          c.drawCircle(ok, 14, Paint()..color = kInk);
          c.drawCircle(ok, 10, Paint()..color = kSun);
        }),
      ),
      _Lesson(
        tx('İnşa etmek', 'Building'),
        tx(
          'Zar attıktan sonra kaynağın yettiği kadar inşa edebilirsin. Şehir, var olan bir köyün yerine kurulur.',
          'After rolling you can build as much as you can pay for. A city replaces one of your settlements.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _row(_piece('road'), tx('Yol', 'Road'), _cost(kRoadCost)),
            _row(_piece('settle'), tx('Köy', 'Settlement'), _cost(kSettlementCost)),
            _row(_piece('city'), tx('Şehir', 'City'), _cost(kCityCost)),
            _row(const Icon(Icons.auto_awesome, size: 26), tx('Kart', 'Card'), _cost(kCardCost)),
          ],
        ),
      ),
      _Lesson(
        tx('Yedi ve haydut', 'Sevens and the robber'),
        tx(
          '7 gelince kimse kaynak almaz ve 7’den fazla kartı olan yarısını atar. Zarı atan haydudu taşır, oradaki bir oyuncudan kart çalar. Haydudun durduğu altıgen kaynak vermez.',
          'On a 7 nobody gets resources, and anyone holding more than 7 cards discards half. The roller moves the robber and steals a card from a player there. The hex under the robber produces nothing.',
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [Die(3, size: 52), SizedBox(height: 12), Die(4, size: 52, red: true)],
            ),
            const SizedBox(width: 26),
            Drawing(
              'robber',
              (c, s) {
                final o = s.center(Offset.zero);
                drawTile(c, 4, o, 90);
                drawNumber(c, 10, o + const Offset(-14, 0), 90);
                drawRobber(c, o + const Offset(34, 2), 52);
              },
              width: 170,
              height: 200,
            ),
          ],
        ),
      ),
      _Lesson(
        tx('Takas', 'Trading'),
        tx(
          'Kendi sıranda diğer oyunculara istediğin takası önerebilirsin. Bankayla 4 aynı kart karşılığında 1 kart alırsın; liman köşesinde köyün varsa daha ucuza.',
          'On your turn you can offer the others any trade. The bank takes 4 equal cards for 1 of your choice, or fewer if you have a settlement at a harbour.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (name, give) in [
              (tx('Banka', 'Bank'), const [4, 0, 0, 0, 0]),
              (tx('3:1 liman', '3:1 harbour'), const [0, 0, 3, 0, 0]),
              (tx('2:1 liman', '2:1 harbour'), const [0, 2, 0, 0, 0]),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(name, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                    ),
                    _cost(give),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 8),
                      child: Icon(Icons.arrow_forward, size: 20, color: kSun),
                    ),
                    _cost(const [0, 0, 0, 0, 1]),
                  ],
                ),
              ),
          ],
        ),
      ),
      _Lesson(
        tx('Gelişim kartları', 'Development cards'),
        tx(
          'Turda bir kart oynayabilirsin ama yeni aldığın kartı bir sonraki turuna saklarsın. Zafer puanı kendiliğinden sayılır.',
          'You can play one card per turn, but a card you just bought has to wait until your next turn. Victory points count by themselves.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final k in const [kKnight, kRoads, kPlenty, kMonopoly])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cardName(k),
                      style: const TextStyle(fontWeight: FontWeight.w800, color: kSun, fontSize: 16),
                    ),
                    Text(cardText(k), style: const TextStyle(fontSize: 15)),
                  ],
                ),
              ),
          ],
        ),
      ),
    ];

// ---- Hidden words ----

Widget _wordRow(List<(String, int?)> cards) => Drawing(
      cards.toString(),
      (c, s) {
        const w = 96.0, h = 64.0, gap = 10.0;
        final x0 = s.width / 2 - (cards.length * w + (cards.length - 1) * gap) / 2;
        for (final (i, (word, owner)) in cards.indexed) {
          drawWordCard(c, Rect.fromLTWH(x0 + i * (w + gap), 0, w, h), word, owner);
        }
      },
      width: 320,
      height: 70,
    );

List<_Lesson> _words() => [
      _Lesson(
        tx('Amaç', 'Goal'),
        tx(
          'Kırmızı ve mavi takım, masadaki 25 kelimeden kendilerine ait olanları bulmaya çalışır. Bütün kelimeleri ilk açılan takım kazanır.',
          'The red and blue teams look for their own words among the 25 on the table. The first team with all its words open wins.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            _wordRow([(tx('köprü', 'bridge'), 0), (tx('deniz', 'sea'), 1), (tx('roket', 'rocket'), 0)]),
            _wordRow([(tx('elma', 'apple'), null), (tx('kedi', 'cat'), 2), (tx('ay', 'moon'), null)]),
            _wordRow([(tx('şapka', 'hat'), 1), (tx('sis', 'fog'), null), (tx('hayalet', 'ghost'), 3)]),
          ],
        ),
      ),
      _Lesson(
        tx('İpucu vermek', 'Giving clues'),
        tx(
          'Her takımda bir kişi renkleri görür. Tek kelimelik bir ipucu ve bir sayı verir: sayı, ipucunun kaç kelimeyi anlattığıdır. Masadaki kelimeler ipucu olamaz.',
          'One person per team sees the colours. They give a one-word clue and a number: how many words the clue is about. Words on the table cannot be clues.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
              decoration: BoxDecoration(color: kPaper, borderRadius: BorderRadius.circular(12)),
              child: Text(tx('uzay, 2', 'space, 2'), style: kDisplay.copyWith(color: kInk, fontSize: 30)),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Icon(Icons.arrow_downward, color: kSun),
            ),
            _wordRow([(tx('roket', 'rocket'), 0), (tx('ay', 'moon'), 0)]),
          ],
        ),
      ),
      _Lesson(
        tx('Tahmin etmek', 'Guessing'),
        tx(
          'Takım konuşup kelimeleri tek tek açar. Doğru oldukça devam eder, sayının bir fazlasına kadar deneyebilir. Rakibin ya da kimsenin olmayan bir kelime açılırsa sıra geçer.',
          'The team talks and opens words one by one. It may go on while it is right, up to one more than the number. Opening a word that is not yours ends the turn.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (o, text) in [
              (0, tx('Takımının: devam et', 'Yours: go on')),
              (1, tx('Rakibin: sıra geçer', "The rival's: turn over")),
              (2, tx('Kimsenin: sıra geçer', "Nobody's: turn over")),
              (3, tx('Tuzak: oyunu kaybedersin', 'The trap: you lose')),
            ])
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Container(
                      width: 58,
                      height: 42,
                      decoration:
                          BoxDecoration(color: kOwnerColors[o], borderRadius: BorderRadius.circular(8)),
                      child: Center(
                        child: Drawing(
                          ('mark', o),
                          (c, s) => drawOwnerMark(c, o, s.center(Offset.zero), 20, o == 2 ? kInk : kPaper),
                          width: 20,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
      _Lesson(
        tx('2-3 kişiyle', 'With 2 or 3 players'),
        tx(
          'Az kişiyseniz tek takım olursunuz. Rakip her turun sonunda kendi kelimelerinden birini açar. O bitirmeden siz bitirin.',
          'With few people you are one team. After every turn the rival opens one of its own words. Finish before it does.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          spacing: 10,
          children: [
            _wordRow([(tx('köprü', 'bridge'), 0), (tx('roket', 'rocket'), 0), (tx('ay', 'moon'), null)]),
            _wordRow([(tx('deniz', 'sea'), 1), (tx('şapka', 'hat'), null), (tx('sis', 'fog'), null)]),
          ],
        ),
      ),
    ];

// ---- Property game ----

Widget _streets(String id, List<(int, int?, int)> cards) => Drawing(
      ('streets', id, app.turkish),
      (c, s) {
        const w = 84.0, h = 112.0, gap = 10.0;
        final x0 = s.width / 2 - (cards.length * w + (cards.length - 1) * gap) / 2;
        for (final (i, (sq, owner, level)) in cards.indexed) {
          drawStreetCard(c, Rect.fromLTWH(x0 + i * (w + gap), 0, w, h), sq, owner, level);
        }
      },
      width: 320,
      height: 116,
    );

Widget _iconRow(IconData i, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 42,
            decoration: BoxDecoration(color: kPaper, borderRadius: BorderRadius.circular(8)),
            child: Icon(i, color: kInk),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16, height: 1.25)),
          ),
        ],
      ),
    );

List<_Lesson> _land() => [
      _Lesson(
        tx('Amaç', 'Goal'),
        tx(
          'Başta piyonunu seç. Mülk al, kira topla, rakiplerini iflas ettir. $kLastRound. turun sonunda hâlâ birden fazla kişi varsa en zengin olan kazanır.',
          'Choose a piece first. Buy property, collect rent, and bankrupt the others. If more than one player is left after round $kLastRound, the richest wins.',
        ),
        _streets('goal', const [(1, null, 0), (14, 1, 2), (39, 0, 5)]),
      ),
      _Lesson(
        tx('Sıran gelince', 'Your turn'),
        tx(
          'Zar at ve ilerle. Çift atarsan bir daha oynarsın, üst üste üç çift ise hapse götürür. Başlangıçtan her geçişte ${money(kSalary)} alırsın.',
          'Roll and move. Doubles give you another go, but three in a row send you to jail. You get ${money(kSalary)} each time you pass the start.',
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Die(4, size: 66), SizedBox(width: 16), Die(4, size: 66, red: true)],
        ),
      ),
      _Lesson(
        tx('Satın almak', 'Buying'),
        tx(
          'Sahipsiz bir yere gelirsen satın alabilirsin. Almazsan açık artırmaya çıkar, en çok veren alır. Başkasının yerine gelirsen kira ödersin.',
          'Land on something nobody owns and you may buy it. If you do not, it is auctioned to the highest bidder. On somebody else’s property you pay rent.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _iconRow(Icons.home, tx('Şehirler: 8 renk, her renkte 2 ya da 3', 'Cities: 8 colours of 2 or 3')),
            _iconRow(Icons.train,
                tx('Garlar: ne kadar çoksa kira o kadar yüksek', 'Stations: the more, the higher the rent')),
            _iconRow(Icons.bolt, tx('İdareler: kira zara göre', 'Companies: rent depends on the dice')),
          ],
        ),
      ),
      _Lesson(
        tx('Ev ve otel', 'Houses and hotels'),
        tx(
          'Bir rengin bütün şehirleri seninse ev kurabilirsin. Evler eşit dağılır: ikinci evi kurmadan önce hepsinde bir ev olmalı. Dört evden sonra otel gelir.',
          'Own every city of a colour and you can build. Houses go up evenly: every city needs one before any gets a second. After four houses comes a hotel.',
        ),
        _streets('build', const [(14, 0, 2), (17, 0, 2), (18, 0, 1)]),
      ),
      _Lesson(
        tx('Paran yetmezse', 'Short of money'),
        tx(
          'Ev satabilir ya da mülkünü ipotek edip yarı fiyatını alabilirsin. İpotekli yer kira getirmez. Hiçbir şey yetmezse iflas edersin.',
          'You can sell houses, or mortgage a property for half its price. Mortgaged property earns no rent. If nothing is enough, you are bankrupt.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _iconRow(Icons.sell, tx('Ev sat: yarı fiyatına', 'Sell a house: half its price')),
            _iconRow(Icons.block, tx('İpotek et: yerin yarı fiyatı', 'Mortgage: half the property’s price')),
            _iconRow(Icons.swap_horiz, tx('Takas et: diğer oyuncularla', 'Trade: with the other players')),
          ],
        ),
      ),
      _Lesson(
        tx('Hapis', 'Jail'),
        tx(
          'Çıkmak için ${money(kBail)} öde, çıkış kartını kullan ya da çift at. Üçüncü denemede de çift gelmezse ödeyip çıkarsın.',
          'To get out, pay ${money(kBail)}, use a card, or roll doubles. If the third try fails too, you pay and leave.',
        ),
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _iconRow(Icons.local_police, tx('Hapse Git karesine gelirsen', 'Landing on Go to Jail')),
            _iconRow(Icons.question_mark, tx('Hapis kartı çekersen', 'Drawing the jail card')),
            _iconRow(Icons.casino, tx('Üst üste üç çift atarsan', 'Rolling three doubles in a row')),
          ],
        ),
      ),
    ];

// ---- Dark Vault ----

Widget _cards(List<Widget> all) => FittedBox(
      child: Row(mainAxisSize: MainAxisSize.min, spacing: 10, children: all),
    );

int _loot(String en) => kLoot.indexWhere((c) => c.en == en);

List<_Lesson> _vault() => [
      _Lesson(
        tx('Amaç', 'Goal'),
        tx(
          'Mahzende canavar yenerek seviye atla. $kTopLevel. seviyeye gelince mahzenin bekçisiyle dövüşebilirsin. Bekçiyi ilk yenen kazanır.',
          'Gain levels by beating monsters. At level $kTopLevel you may face the guardian of the vault. The first to beat it wins.',
        ),
        _cards(const [
          VaultCard.door(18, width: 96),
          VaultCard.door(19, width: 96),
          VaultCard.door(20, width: 96),
        ]),
      ),
      _Lesson(
        tx('Kahramanlar', 'Heroes'),
        tx(
          'Başta herkes bir kahraman seçer. Her birinin ayrı bir yeteneği var. Oyuncunun kutusuna dokunursan yeteneğini ve üstündekileri görürsün.',
          'Everybody chooses a hero with a talent of its own. Tap a player to see their talent and what they wear.',
        ),
        FittedBox(child: Row(children: [for (var h = 0; h < kHeroes; h++) HeroIcon(h, size: 84)])),
      ),
      _Lesson(
        tx('Kapı seç', 'Choose a door'),
        tx(
          'Her turda iki kapıdan birini açarsın. Rengi ve sesi tehlikeyi belli eder: yeşil zayıf, turuncu orta, kırmızı güçlü canavar. Mavi kapıda canavar yok, ama tuzak olabilir.',
          'Each turn you open one of two doors. The light tells the danger: green is a weak monster, orange a middling one, red a strong one. Blue hides no monster, but perhaps a trap.',
        ),
        FittedBox(
          child: Row(
            spacing: 12,
            children: [
              for (var d = 0; d < 4; d++)
                Drawing(('lesson-door', d), (c, s) => drawVaultDoor(c, (Offset.zero & s).deflate(2), d),
                    width: 84, height: 118),
            ],
          ),
        ),
      ),
      _Lesson(
        tx('Dövüş', 'Fighting'),
        tx(
          'Gücün, seviyen artı eşyaların artı şans zarın. Canavarı geçersen kazanırsın, eşitlik yetmez. Geride kalırsan iksir at ya da birinden ganimet karşılığı yardım iste.',
          'Your strength is your level plus gear plus the luck die. You need more than the monster; a tie is not enough. If you are behind, play a brew or offer somebody loot for their help.',
        ),
        _cards([
          const VaultCard.door(9, width: 92),
          VaultCard.loot(_loot('Short Sword'), width: 92),
          VaultCard.loot(_loot('Potion of Might'), width: 92),
        ]),
      ),
      _Lesson(
        tx('Karışmak', 'Interfering'),
        tx(
          'Başkasının dövüşünde de kart atabilirsin: canavarı güçlendir, ikinci bir canavar çağır ya da iksirini canavara ver. Kan ve unutuş gibi lanetler ise kendi turunda atılır.',
          'You can play cards in other fights too: strengthen the monster, call a second one, or give it your brew. Curses are used on your own turn.',
        ),
        _cards([
          for (final n in const ['Blood Rage', 'Calling Horn', 'Curse of Decay'])
            VaultCard.loot(_loot(n), width: 92),
        ]),
      ),
      _Lesson(
        tx('Kaçmak ve can', 'Escaping and hearts'),
        tx(
          'Kaybedersen kaçmak için zar atarsın, genelde $kFleeTarget ya da 6 gerekir. Kaçamazsan canın gider. $kHearts canın da biterse elindeki kartları ve en iyi eşyanı bırakıp yeniden başlarsın, seviyen kalır.',
          'If you lose, you roll to escape and usually need $kFleeTarget or 6. Fail and you lose hearts. When all $kHearts are gone you drop your hand and your best item but keep your level.',
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Die(5, size: 62),
            SizedBox(width: 20),
            Icon(Icons.favorite, size: 48, color: kCoral),
            Icon(Icons.favorite, size: 48, color: kCoral),
            Icon(Icons.favorite, size: 48, color: kLine),
          ],
        ),
      ),
      _Lesson(
        tx('Altın', 'Gold'),
        tx(
          'İstemediğin kartları sat. $kHealCost altın 1 can, $kTrainCost altın 1 seviye verir. Tur sonunda elinde en çok $kHandLimit kart kalabilir.',
          'Sell what you do not need. $kHealCost gold buys a heart, $kTrainCost gold a level. You may keep at most $kHandLimit cards when your turn ends.',
        ),
        _cards([
          for (final n in const ['Leather Cap', 'Drake Scale', 'Sun Seal'])
            VaultCard.loot(_loot(n), width: 92),
        ]),
      ),
      _Lesson(
        tx('Bekçi', 'The guardian'),
        tx(
          'Bekçiyle tek başına dövüşürsün, kimse yardım edemez ama herkes karışabilir. Kazandığı her dövüş onu kalıcı olarak 1 zayıflatır. $kVaultRounds. turda kimse yenememişse en yüksek seviye kazanır.',
          'You face the guardian alone: nobody can join you, but anyone can interfere. Every fight it wins weakens it by 1 for good. If it still stands after round $kVaultRounds, the highest level wins.',
        ),
        _cards(const [VaultCard.door(18, width: 120)]),
      ),
    ];
