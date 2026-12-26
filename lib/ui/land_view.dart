import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../engine/land.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'match.dart';
import 'theme.dart';
import 'widgets.dart';

const List<Color> kGroupColors = [
  Color(0xFF239C93),
  Color(0xFFE05A9C),
  Color(0xFFF08A24),
  Color(0xFFD8433B),
  Color(0xFFE3B21C),
  Color(0xFF3FA34D),
  Color(0xFF7A5133),
  Color(0xFF5B4BB7),
];

/// Names of the pieces, in the order [drawPiece] knows them.
String pieceName(int i) => switch (i) {
      0 => tx('Çay', 'Tea'),
      1 => tx('Simit', 'Simit'),
      2 => tx('Nazarlık', 'Lucky eye'),
      3 => tx('Martı', 'Seagull'),
      4 => tx('Kaplumbağa', 'Tortoise'),
      5 => tx('Roket', 'Rocket'),
      6 => tx('Balon', 'Balloon'),
      _ => tx('Lale', 'Tulip'),
    };

bool isPower(int sq) => kSquares[sq].en.startsWith('Power');

String squareTitle(int sq) => tx(kSquares[sq].tr, kSquares[sq].en);
String money(int n) => '${n < 0 ? '-' : ''}₺${n.abs()}';

String chanceText(int c) => switch (c) {
      0 => tx('Eski ceketinin cebinden para çıktı: ₺50 al.', 'You find money in an old coat: take ₺50.'),
      1 => tx('Yarışmada birinci oldun: ₺100 al.', 'You win a contest: take ₺100.'),
      2 => tx('Tablon satıldı: ₺150 al.', 'Your painting sells: take ₺150.'),
      3 => tx('Banka fazla kesmiş: ₺20 al.', 'The bank overcharged you: take ₺20.'),
      4 => tx('Çatı akıyor: ₺50 öde.', 'The roof leaks: pay ₺50.'),
      5 => tx('Araban bozuldu: ₺100 öde.', 'Your car breaks down: pay ₺100.'),
      6 => tx('Park cezası: ₺30 öde.', 'Parking fine: pay ₺30.'),
      7 => tx('Başlangıca git.', 'Go to the start.'),
      8 => tx('Hapse gir. Başlangıçtan geçmezsin.', 'Go to jail. You do not pass the start.'),
      9 => tx('Hapisten çıkış kartı. Sakla, lazım olur.', 'A get-out-of-jail card. Keep it for later.'),
      10 => tx('Doğum günün: herkes sana ₺25 verir.', 'It is your birthday: everyone gives you ₺25.'),
      11 => tx('Yemekler senden: herkese ₺25 ver.', 'Dinner is on you: give everyone ₺25.'),
      12 => tx('Bakım zamanı: ev başına ₺25, otel başına ₺100 öde.',
          'Repairs: pay ₺25 per house and ₺100 per hotel.'),
      13 => tx('En yakın gara git.', 'Go to the next station.'),
      14 => tx('Üç kare geri git.', 'Go back three squares.'),
      _ => tx('İstanbul’a git.', 'Go to Istanbul.'),
    };

String landLog(GameSession s, Map<String, dynamic> e) {
  final n = s.names[e['p'] as int];
  final sq = e['s'] is int ? squareTitle(e['s'] as int) : '';
  final amount = e['n'] is int ? money(e['n'] as int) : '';
  final to = e['to'] is int ? s.names[e['to'] as int] : tx('banka', 'the bank');
  switch (e['k']) {
    case 'roll':
      final d = List<int>.from(e['d'] as List);
      return tx('$n ${d[0] + d[1]} attı (${d[0]}+${d[1]})', '$n rolled ${d[0] + d[1]} (${d[0]}+${d[1]})');
    case 'salary':
      return tx('$n başlangıçtan geçti: $amount', '$n passed the start: $amount');
    case 'buy':
      return tx('$n aldı: $sq ($amount)', '$n bought $sq ($amount)');
    case 'auction':
      return tx('$sq açık artırmada', '$sq is up for auction');
    case 'won':
      return tx('$n açık artırmada aldı: $sq ($amount)', '$n won $sq for $amount');
    case 'unsold':
      return tx('$sq satılmadı', 'Nobody bought $sq');
    case 'pay':
      return e['why'] == 'rent'
          ? tx('$n, $to oyuncusuna kira ödedi: $amount', '$n paid $to rent: $amount')
          : tx('$n ödedi: $amount ($to)', '$n paid $amount ($to)');
    case 'owe':
      return tx('$n borçlandı: $amount ($to)', '$n owes $amount ($to)');
    case 'card':
      return '$n: ${chanceText(e['c'] as int)}';
    case 'jail':
      return tx('$n hapse girdi', '$n went to jail');
    case 'free':
      return tx('$n çift atıp hapisten çıktı', '$n rolled doubles and left jail');
    case 'bail':
      return tx('$n kefalet ödeyip çıktı', '$n paid bail');
    case 'key':
      return tx('$n kartla hapisten çıktı', '$n used a get-out-of-jail card');
    case 'build':
      return e['l'] == 5
          ? tx('$n otel kurdu: $sq', '$n built a hotel on $sq')
          : tx('$n ev kurdu: $sq (${e['l']})', '$n built on $sq (${e['l']})');
    case 'sell':
      return tx('$n ev sattı: $sq', '$n sold a house on $sq');
    case 'pledge':
      return tx('$n ipotek etti: $sq', '$n mortgaged $sq');
    case 'redeem':
      return tx('$n ipoteği kaldırdı: $sq', '$n lifted the mortgage on $sq');
    case 'trade':
      return tx('$n ile $to takas yaptı', '$n traded with $to');
    case 'refuse':
      return tx('$n, $to oyuncusunun teklifini reddetti', "$n turned down $to's offer");
    case 'out':
      return tx('$n iflas etti', '$n is bankrupt');
    case 'win':
      return tx('$n kazandı!', '$n wins!');
  }
  return '';
}

class LandView extends StatefulWidget {
  const LandView(this.session, {super.key});
  final GameSession session;
  @override
  State<LandView> createState() => _LandViewState();
}

class _LandViewState extends State<LandView> {
  GameSession get s => widget.session;
  late LandGame g;
  int? _open;

  /// Where the tokens are drawn; they walk to the real position.
  List<int> _shown = [];
  Timer? _walk;

  bool _sideways = false;

  // The long board needs a long screen, so phones play this one sideways.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_sideways || MediaQuery.sizeOf(context).shortestSide >= 600) return;
    _sideways = true;
    SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  }

  int get me => s.seat;
  bool get mine => me >= 0 && g.waitingFor.contains(me);

  @override
  void dispose() {
    _walk?.cancel();
    if (_sideways) SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  void _send(String a, [Map<String, dynamic> more = const {}]) => s.send({'a': a, ...more});

  void _step() {
    var busy = false;
    for (var p = 0; p < _shown.length; p++) {
      final gap = (g.pos[p] - _shown[p] + kBoardSize) % kBoardSize;
      if (gap == 0) continue;
      // Being sent to jail or back is a jump, everything else a walk.
      _shown[p] = g.jail[p] > 0 || gap > 35 ? g.pos[p] : (_shown[p] + 1) % kBoardSize;
      busy = busy || _shown[p] != g.pos[p];
    }
    if (!busy) {
      _walk?.cancel();
      _walk = null;
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    g = LandGame.fromJson(s.view);
    if (_shown.length != g.playerCount) _shown = List.of(g.pos);
    if (_walk == null && _shown.join() != g.pos.join()) {
      _walk = Timer.periodic(const Duration(milliseconds: 110), (_) => _step());
    }
    return LayoutBuilder(
      builder: (context, b) {
        final wide = b.maxWidth > b.maxHeight && b.maxWidth > 560;
        final low = b.maxHeight < 560;
        final panel = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _panel(),
        );
        final players = _players(wide || g.playerCount == 4 ? 2 : 3);
        if (wide) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 16, 14),
            child: Row(
              children: [
                Expanded(child: _board(stretch: low)),
                SizedBox(width: low ? 10 : 14),
                SizedBox(
                  width: low ? min(300, b.maxWidth * .34) : min(380, b.maxWidth * .4),
                  child: low
                      ? ListView(children: [players, const SizedBox(height: 8), panel])
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            players,
                            const SizedBox(height: 10),
                            Expanded(child: _Log(s, g)),
                            const SizedBox(height: 10),
                            ConstrainedBox(
                              constraints: BoxConstraints(maxHeight: b.maxHeight * .5),
                              child: SingleChildScrollView(child: panel),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
          child: Column(
            children: [
              players,
              const SizedBox(height: 6),
              Expanded(child: _board()),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showPanel<void>(context, (_) => SizedBox(height: 420, child: _Log(s, g))),
                child: SizedBox(
                  height: 28,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          g.log.isEmpty ? '' : landLog(s, g.log.last),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: kMuted, fontSize: 13),
                        ),
                      ),
                      const Icon(Icons.expand_less, size: 18, color: kMuted),
                    ],
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: b.maxHeight * .42),
                child: SingleChildScrollView(child: SizedBox(width: double.infinity, child: panel)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _players(int perRow) {
    final n = g.playerCount;
    final cols = min(perRow, n);
    return Column(
      spacing: 6,
      children: [
        for (var from = 0; from < n; from += cols)
          Row(
            spacing: 6,
            children: [
              for (var p = from; p < from + cols; p++) Expanded(child: p < n ? _player(p) : const SizedBox()),
            ],
          ),
      ],
    );
  }

  Widget _player(int p) {
    final active = g.waitingFor.contains(p);
    final ink = active ? kInk : kPaper;
    return Opacity(
      opacity: g.out[p] ? .45 : 1,
      child: Material(
        color: active ? kPaper : kPanel,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _showDeeds(p),
          child: Container(
            decoration: BoxDecoration(border: Border(left: BorderSide(color: kSeatColors[p], width: 6))),
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (g.piece[p] >= 0)
                      Padding(
                          padding: const EdgeInsets.only(right: 5), child: PieceIcon(g.piece[p], size: 22)),
                    Expanded(
                      child: Text(
                        s.names[p],
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: ink, fontWeight: FontWeight.w600, fontSize: 14),
                      ),
                    ),
                    if (g.jail[p] > 0) Icon(Icons.lock, size: 14, color: ink),
                    if (s.isBot(p)) Icon(Icons.smart_toy, size: 14, color: ink),
                    if (!s.online(p)) Icon(Icons.wifi_off, size: 14, color: ink),
                  ],
                ),
                Text(
                  g.out[p] ? tx('iflas', 'bankrupt') : money(g.cash[p]),
                  style: TextStyle(color: ink, fontWeight: FontWeight.w800, fontSize: 17),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ---- The board ----

  /// Square on big screens; [stretch] lets it fill a phone lying on its side.
  Widget _board({bool stretch = false}) => LayoutBuilder(
        builder: (context, b) {
          final h = min(b.maxHeight, b.maxWidth);
          final size = Size(stretch ? min(b.maxWidth, h * 1.75) : h, h);
          return Center(
            child: SizedBox.fromSize(
              size: size,
              child: InteractiveViewer(
                maxScale: 3,
                child: Stack(
                  children: [
                    GestureDetector(
                      key: const ValueKey('land-board'),
                      onTapUp: (d) {
                        for (var i = 0; i < kBoardSize; i++) {
                          if (LandPainter.cell(i, size).contains(d.localPosition)) {
                            setState(() => _open = _open == i ? null : i);
                            return;
                          }
                        }
                        setState(() => _open = null);
                      },
                      child: CustomPaint(
                        size: size,
                        painter: LandPainter(g, List.of(_shown), _open, app.turkish),
                      ),
                    ),
                    Positioned.fromRect(
                      rect: LandPainter.inner(size).deflate(6),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: _open != null ? _Deed(g, s, _open!) : _centre(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );

  Widget _centre() {
    final walking = _walk != null;
    final sq = g.pos[g.turn];
    return SizedBox(
      width: 250,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            tx('Tur ${min(g.round, kLastRound)}/$kLastRound',
                'Round ${min(g.round, kLastRound)}/$kLastRound'),
            style: const TextStyle(color: Color(0xFF4A6166), fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          if (g.dice != null)
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Die(g.dice![0], size: 50, red: true),
                const SizedBox(width: 10),
                _InkDie(g.dice![1])
              ],
            )
          else if (g.piece[g.turn] >= 0)
            PieceIcon(g.piece[g.turn], size: 84)
          else
            Drawing('land-logo', drawLogo, width: 84),
          const SizedBox(height: 12),
          Text(
            s.names[g.turn],
            textAlign: TextAlign.center,
            style: const TextStyle(color: kInk, fontWeight: FontWeight.w600, fontSize: 16),
          ),
          if (g.dice != null && !walking) ...[
            Text(
              squareTitle(sq),
              textAlign: TextAlign.center,
              style: kDisplay.copyWith(color: kInk, fontSize: 24),
            ),
            if (g.card != null)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: kSun, borderRadius: BorderRadius.circular(10)),
                child: Text(
                  chanceText(g.card!),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: kInk, fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ---- What to do now ----

  List<Widget> _panel() {
    if (g.over) {
      return [
        ResultBar(
          s,
          tx('${s.names[g.winner!]} kazandı!', '${s.names[g.winner!]} wins!'),
          [for (var p = 0; p < g.playerCount; p++) '${s.names[p]} ${money(g.worth(p))}'].join('  ·  '),
        ),
      ];
    }
    if (g.phase == 'pick') return _picker();
    final who = s.names[g.waitingFor.first];
    if (g.offer != null) return [_offerBox(g.offer!)];
    if (!mine) {
      return [
        _hint(
          g.debts.isNotEmpty
              ? tx('$who para bulmaya çalışıyor', '$who is raising money')
              : g.phase == 'auction'
                  ? tx('Açık artırma: sıra $who oyuncusunda', 'Auction: $who is next')
                  : tx('Sıra: $who', "$who's turn"),
          soft: true,
        ),
        if (g.phase == 'auction') _auctionLine(),
      ];
    }
    if (g.debts.isNotEmpty) {
      final d = g.debts.first;
      final enough = g.reserves(me) >= d.amount;
      return [
        _hint(
          tx(
            '${money(d.amount)} ödemelisin, ${money(d.amount - g.cash[me])} eksik',
            'You must pay ${money(d.amount)}; ${money(d.amount - g.cash[me])} short',
          ),
        ),
        const SizedBox(height: 4),
        Text(
          enough
              ? tx('Ev sat ya da ipotek et. Para yetince kendiliğinden ödenir.',
                  'Sell houses or mortgage. It is paid as soon as you have enough.')
              : tx('Her şeyi satsan da yetmiyor.', 'Even selling everything is not enough.'),
          style: const TextStyle(color: kSoft),
        ),
        const SizedBox(height: 10),
        _buttons([
          if (enough) (tx('Mülklerim', 'My properties'), () => _showDeeds(me), true),
          (tx('İflas et', 'Go bankrupt'), _quit, !enough),
        ]),
      ];
    }
    final manage = [
      (tx('Mülklerim', 'My properties'), () => _showDeeds(me), false),
      (tx('Takas', 'Trade'), g.offersMade < 5 ? _showTrade : null, false),
    ];
    switch (g.phase) {
      case 'buy':
        final sq = g.pos[me], price = kSquares[sq].price;
        final can = g.cash[me] >= price;
        return [
          _hint(tx('${squareTitle(sq)} satılık', '${squareTitle(sq)} is for sale')),
          const SizedBox(height: 10),
          _buttons([
            (tx('Açık artırma', 'Auction it'), () => _send('skip'), false),
            (
              tx('Satın al (${money(price)})', 'Buy (${money(price)})'),
              can ? () => _send('buy') : null,
              true
            ),
          ]),
          if (!can) ...[
            const SizedBox(height: 8),
            _buttons([manage.first])
          ],
        ];
      case 'auction':
        final a = g.auction!;
        VoidCallback? bid(int more) =>
            g.cash[me] >= a.bid + more ? () => _send('bid', {'n': a.bid + more}) : null;
        return [
          _hint(tx('Açık artırma: sıra sende', 'Auction: your bid')),
          _auctionLine(),
          const SizedBox(height: 10),
          _buttons([
            (tx('Çekil', 'Drop out'), () => _send('fold'), false),
            (money(a.bid + 10), bid(10), true),
            (money(a.bid + 50), bid(50), true),
            (money(a.bid + 100), bid(100), true),
          ]),
        ];
      case 'roll':
        if (g.jail[me] > 0) {
          return [
            _hint(tx('Hapistesin (${g.jail[me]}. deneme)', 'You are in jail (try ${g.jail[me]})')),
            const SizedBox(height: 10),
            _buttons([
              (
                tx('${money(kBail)} öde', 'Pay ${money(kBail)}'),
                g.cash[me] >= kBail ? () => _send('bail') : null,
                false
              ),
              if (g.keys[me] > 0) (tx('Kartı kullan', 'Use the card'), () => _send('key'), false),
              (tx('Çift dene', 'Try doubles'), () => _send('roll'), true),
            ]),
            const SizedBox(height: 8),
            _buttons(manage),
          ];
        }
        return [
          _hint(g.again ? tx('Çift attın, bir daha!', 'Doubles, go again!') : tx('Sıra sende', 'Your turn')),
          const SizedBox(height: 10),
          _buttons([...manage, (tx('Zar at', 'Roll'), _walk != null ? null : () => _send('roll'), true)]),
        ];
      default:
        return [
          _hint(tx('İnşa et, takas yap ya da turu bitir', 'Build, trade, or end your turn')),
          const SizedBox(height: 10),
          _buttons([...manage, (tx('Turu bitir', 'End turn'), () => _send('end'), true)]),
        ];
    }
  }

  List<Widget> _picker() => [
        _hint(
          mine
              ? tx('${s.shared ? '${s.names[me]}, p' : 'P'}iyonunu seç',
                  '${s.shared ? '${s.names[me]}, c' : 'C'}hoose your piece')
              : tx('Diğerleri piyon seçiyor', 'The others are choosing'),
          soft: !mine,
        ),
        const SizedBox(height: 8),
        for (var from = 0; from < kPieces; from += 4)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              spacing: 6,
              children: [for (var i = from; i < from + 4; i++) Expanded(child: _pieceTile(i))],
            ),
          ),
      ];

  Widget _pieceTile(int i) {
    final by = g.piece.indexOf(i);
    return Semantics(
      button: true,
      label: pieceName(i),
      child: Material(
        color: by >= 0 ? kSeatColors[by] : kTile,
        borderRadius: BorderRadius.circular(11),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('piece-$i'),
          onTap: mine && by < 0 ? () => _send('piece', {'i': i}) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 3),
            child: Column(
              children: [
                PieceIcon(i, size: 46),
                const SizedBox(height: 3),
                FittedBox(
                  child: Text(
                    by >= 0 ? s.names[by] : pieceName(i),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      color: by == 2 ? kInk : kPaper,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _hint(String text, {bool soft = false}) => Text(
        text,
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: soft ? kSoft : kSun),
      );

  Widget _auctionLine() {
    final a = g.auction!;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          _Strip(a.square),
          const SizedBox(width: 8),
          Expanded(child: Text(squareTitle(a.square), style: const TextStyle(fontWeight: FontWeight.w600))),
          Text(
            a.leader == null ? tx('teklif yok', 'no bids') : '${money(a.bid)} (${s.names[a.leader!]})',
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ],
      ),
    );
  }

  /// (label, action, main?) side by side.
  Widget _buttons(List<(String, VoidCallback?, bool)> list) => Row(
        spacing: 8,
        children: [
          for (final (label, go, main) in list)
            Expanded(
              child: main
                  ? FilledButton(
                      style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                      onPressed: go,
                      child: FittedBox(child: Text(label)),
                    )
                  : OutlinedButton(
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                      onPressed: go,
                      child: FittedBox(child: Text(label)),
                    ),
            ),
        ],
      );

  Future<void> _quit() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(tx('İflas edilsin mi?', 'Go bankrupt?')),
        content: Text(tx('Oyundan çıkarsın, neyin varsa alacaklına kalır.',
            'You are out, and everything you own goes to whom you owe.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx('Vazgeç', 'Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(tx('İflas et', 'Go bankrupt'))),
        ],
      ),
    );
    if (yes == true) _send('quit');
  }

  Widget _offerBox(LandOffer o) {
    Widget side(String who, List<int> list, int cash) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tx('$who veriyor', '$who gives'),
              style: const TextStyle(color: kSoft, fontWeight: FontWeight.w600),
            ),
            for (final sq in list)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    _Strip(sq),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(squareTitle(sq), style: const TextStyle(fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            if (cash > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(money(cash), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              ),
            if (list.isEmpty && cash <= 0)
              Padding(padding: const EdgeInsets.only(top: 4), child: Text(tx('hiçbir şey', 'nothing'))),
          ],
        );
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kTableDeep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kSun, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              Expanded(child: side(s.names[o.from], o.give, o.cash)),
              Expanded(child: side(s.names[o.to], o.get, -o.cash)),
            ],
          ),
          const SizedBox(height: 12),
          if (mine)
            _buttons([
              (tx('Reddet', 'Decline'), () => _send('answer', {'ok': false}), false),
              (tx('Kabul et', 'Accept'), () => _send('answer', {'ok': true}), true),
            ])
          else
            Text(
              tx('${s.names[o.to]} düşünüyor…', '${s.names[o.to]} is thinking…'),
              style: const TextStyle(color: kSoft),
            ),
        ],
      ),
    );
  }

  void _showDeeds(int p) => showPanel<void>(context, (_) => _Deeds(s, p));

  void _showTrade() => showPanel<void>(
        context,
        (c) => _TradeForm(s, g, me, (m) {
          Navigator.pop(c);
          s.send({'a': 'offer', ...m});
        }),
      );
}

class PieceIcon extends StatelessWidget {
  const PieceIcon(this.piece, {super.key, required this.size});
  final int piece;
  final double size;
  @override
  Widget build(BuildContext context) =>
      Drawing(('piece', piece, size), (c, s) => drawPiece(c, piece, s.center(Offset.zero), size),
          width: size);
}

class _InkDie extends StatelessWidget {
  const _InkDie(this.value);
  final int value;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11), border: Border.all(color: kInk, width: 1.5)),
        child: Die(value, size: 48),
      );
}

/// The colour (or symbol) of a property.
class _Strip extends StatelessWidget {
  const _Strip(this.sq);
  final int sq;
  @override
  Widget build(BuildContext context) {
    final q = kSquares[sq];
    return q.kind == SquareKind.street
        ? Container(
            width: 18,
            height: 18,
            decoration: BoxDecoration(color: kGroupColors[q.group], borderRadius: BorderRadius.circular(4)),
          )
        : Icon(q.kind == SquareKind.station ? Icons.train : (isPower(sq) ? Icons.bolt : Icons.water_drop),
            size: 18);
  }
}

class _Deed extends StatelessWidget {
  const _Deed(this.g, this.s, this.sq);
  final LandGame g;
  final GameSession s;
  final int sq;

  @override
  Widget build(BuildContext context) {
    final q = kSquares[sq];
    final o = g.owner[sq];
    const ink = TextStyle(color: kInk, fontSize: 15);
    const bold = TextStyle(color: kInk, fontSize: 15, fontWeight: FontWeight.w800);
    Widget row(String a, String b) => Row(
          children: [
            Expanded(child: Text(a, style: ink)),
            Text(b, style: bold),
          ],
        );
    final l = g.level[sq] ?? 0;
    return Container(
      width: 250,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: kInk, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: q.kind == SquareKind.street ? kGroupColors[q.group] : kInk,
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
            child: Text(
              squareTitle(sq),
              textAlign: TextAlign.center,
              style: kDisplay.copyWith(fontSize: 21),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (q.ownable) row(tx('Fiyat', 'Price'), money(q.price)),
                if (q.kind == SquareKind.street) ...[
                  row(tx('Kira', 'Rent'), money(g.rentAt(sq, 0))),
                  for (var i = 1; i <= 5; i++)
                    row(
                        i == 5
                            ? tx('Otelle', 'With a hotel')
                            : tx('$i evle', 'With $i house${i > 1 ? 's' : ''}'),
                        money(g.rentAt(sq, i))),
                  row(tx('Ev fiyatı', 'House price'), money(kHouseCost[q.group])),
                ] else if (q.kind == SquareKind.station)
                  for (var i = 1; i <= 4; i++)
                    row(tx('$i gar', '$i station${i > 1 ? 's' : ''}'), money(25 << (i - 1)))
                else if (q.kind == SquareKind.utility) ...[
                  row(tx('1 idare', '1 company'), tx('zar × 4', 'dice × 4')),
                  row(tx('2 idare', 'Both'), tx('zar × 10', 'dice × 10')),
                ] else
                  Text(_what(q), textAlign: TextAlign.center, style: ink),
                if (o != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    g.pledged.contains(sq)
                        ? tx('${s.names[o]}, ipotekli', '${s.names[o]}, mortgaged')
                        : '${s.names[o]}${l == 0 ? '' : l == 5 ? tx(', otel', ', hotel') : tx(', $l ev', ', $l house${l > 1 ? 's' : ''}')}: ${tx('şimdi kira', 'rent now')} ${q.kind == SquareKind.utility ? tx('zara göre', 'by dice') : money(g.rent(sq))}',
                    textAlign: TextAlign.center,
                    style: bold,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _what(Square q) => switch (q.kind) {
        SquareKind.start => tx('Buradan her geçişte ${money(kSalary)} alırsın.',
            'You get ${money(kSalary)} every time you pass.'),
        SquareKind.chance => tx('Bir şans kartı çek.', 'Draw a chance card.'),
        SquareKind.tax => tx('${money(q.price)} öde.', 'Pay ${money(q.price)}.'),
        SquareKind.jail => tx('Ziyaretçiysen bir şey olmaz.', 'Nothing happens if you are just visiting.'),
        SquareKind.toJail => tx('Doğruca hapse gidersin.', 'You go straight to jail.'),
        _ => tx('Dinlen, bir şey olmaz.', 'Take a break. Nothing happens.'),
      };
}

/// Everything one player owns; the owner can build, sell and mortgage here.
class _Deeds extends StatelessWidget {
  const _Deeds(this.s, this.p);
  final GameSession s;
  final int p;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: s,
        builder: (context, _) {
          if (!s.view.containsKey('cash')) return const SizedBox();
          final g = LandGame.fromJson(s.view);
          final own = g.owned(p)
            ..sort((a, b) => (kSquares[a].group * 100 + a).compareTo(kSquares[b].group * 100 + b));
          final can = p == s.seat && g.canManage(p);
          final debt = g.debts.isNotEmpty;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(s.names[p], style: kDisplay.copyWith(fontSize: 26)),
              const SizedBox(height: 4),
              Text(
                '${money(g.cash[p])}${g.keys[p] > 0 ? tx(', hapisten çıkış kartı: ${g.keys[p]}', ', get-out-of-jail cards: ${g.keys[p]}') : ''}',
                style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: kSun),
              ),
              const SizedBox(height: 12),
              if (own.isEmpty)
                Text(tx('Henüz mülkü yok.', 'No properties yet.'), style: const TextStyle(color: kSoft)),
              for (final sq in own)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
                  decoration: BoxDecoration(color: kTile, borderRadius: BorderRadius.circular(11)),
                  child: Row(
                    children: [
                      _Strip(sq),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(squareTitle(sq), style: const TextStyle(fontWeight: FontWeight.w800)),
                            Text(_state(g, sq), style: const TextStyle(color: kSoft, fontSize: 13)),
                          ],
                        ),
                      ),
                      if (can) ...[
                        if (g.canSellHouse(p, sq))
                          _act(Icons.remove, tx('Ev sat', 'Sell a house'),
                              () => s.send({'a': 'sell', 's': sq})),
                        if (kSquares[sq].kind == SquareKind.street &&
                            g.hasGroup(p, sq) &&
                            (g.level[sq] ?? 0) < 5)
                          _act(
                            Icons.add_home,
                            tx('Ev kur (${money(kHouseCost[kSquares[sq].group])})',
                                'Build (${money(kHouseCost[kSquares[sq].group])})'),
                            !debt && g.canBuild(p, sq) ? () => s.send({'a': 'build', 's': sq}) : null,
                          ),
                        if (g.pledged.contains(sq))
                          TextButton(
                            onPressed: !debt && g.cash[p] >= LandGame.redeemCost(sq)
                                ? () => s.send({'a': 'redeem', 's': sq})
                                : null,
                            child: Text(tx('Kaldır ${money(LandGame.redeemCost(sq))}',
                                'Lift ${money(LandGame.redeemCost(sq))}')),
                          )
                        else if (g.canPledge(p, sq))
                          TextButton(
                            onPressed: () => s.send({'a': 'pledge', 's': sq}),
                            child: Text(tx('İpotek +${money(kSquares[sq].price ~/ 2)}',
                                'Mortgage +${money(kSquares[sq].price ~/ 2)}')),
                          ),
                      ] else
                        const SizedBox(height: 40),
                    ],
                  ),
                ),
              if (p == s.seat && own.isNotEmpty)
                Text(
                  tx(
                    'Ev kurmak için bir rengin bütün şehirleri senin olmalı. Evler sırayla, eşit kurulur.',
                    'You need every city of a colour to build, and houses go up evenly.',
                  ),
                  style: const TextStyle(color: kMuted, fontSize: 13),
                ),
            ],
          );
        },
      );

  static Widget _act(IconData i, String tip, VoidCallback? go) =>
      IconButton(tooltip: tip, onPressed: go, icon: Icon(i, size: 24));

  static String _state(LandGame g, int sq) {
    if (g.pledged.contains(sq)) return tx('İpotekli, kira getirmez', 'Mortgaged, earns no rent');
    final l = g.level[sq] ?? 0;
    final built = l == 0
        ? ''
        : l == 5
            ? tx('Otel, ', 'Hotel, ')
            : tx('$l ev, ', '$l house${l > 1 ? 's' : ''}, ');
    return '$built${tx('kira', 'rent')} ${kSquares[sq].kind == SquareKind.utility ? tx('zara göre', 'by dice') : money(g.rent(sq))}';
  }
}

class _TradeForm extends StatefulWidget {
  const _TradeForm(this.s, this.g, this.me, this.onOffer);
  final GameSession s;
  final LandGame g;
  final int me;
  final void Function(Map<String, dynamic>) onOffer;
  @override
  State<_TradeForm> createState() => _TradeFormState();
}

class _TradeFormState extends State<_TradeForm> {
  LandGame get g => widget.g;
  late final List<int> _others = [
    for (var p = 0; p < g.playerCount; p++)
      if (p != widget.me && !g.out[p]) p,
  ];
  late int _to = _others.first;
  final Set<int> _give = {}, _get = {};

  /// Positive: I pay. Negative: they pay.
  int _cash = 0;

  void _add(int n) => setState(() => _cash = (_cash + n).clamp(-g.cash[_to], g.cash[widget.me]));

  Widget _list(int p, Set<int> chosen) {
    final own = [
      for (final s in g.owned(p))
        if (g.canTrade(p, s)) s,
    ];
    if (own.isEmpty) {
      return Text(tx('Takas edilecek mülk yok.', 'Nothing to trade.'), style: const TextStyle(color: kSoft));
    }
    return Wrap(
      spacing: 7,
      runSpacing: 7,
      children: [
        for (final sq in own)
          Material(
            color: chosen.contains(sq) ? kSun : kTile,
            borderRadius: BorderRadius.circular(9),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => chosen.contains(sq) ? chosen.remove(sq) : chosen.add(sq)),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconTheme(
                        data: IconThemeData(color: chosen.contains(sq) ? kInk : kPaper), child: _Strip(sq)),
                    const SizedBox(width: 7),
                    Text(
                      '${squareTitle(sq)}${g.pledged.contains(sq) ? tx(' (ipotekli)', ' (mortgaged)') : ''}',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, color: chosen.contains(sq) ? kInk : kPaper),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tx('Takas teklifi', 'Offer a trade'), style: kDisplay.copyWith(fontSize: 26)),
          const SizedBox(height: 12),
          if (_others.length > 1) ...[
            ChoiceBar<int>(
              options: {for (final p in _others) p: widget.s.names[p]},
              value: _to,
              onChanged: (p) => setState(() {
                _to = p;
                _get.clear();
                _cash = 0;
              }),
            ),
            const SizedBox(height: 12),
          ],
          FieldLabel(tx('Vereceklerin', 'You give')),
          _list(widget.me, _give),
          const SizedBox(height: 12),
          FieldLabel(tx('${widget.s.names[_to]} verecek', '${widget.s.names[_to]} gives')),
          _list(_to, _get),
          const SizedBox(height: 12),
          FieldLabel(
            _cash == 0
                ? tx('Para', 'Money')
                : _cash > 0
                    ? tx('Üste sen para verirsin', 'You add money')
                    : tx('Üste para alırsın', 'You receive money'),
          ),
          Row(
            children: [
              for (final n in const [-100, -10])
                IconButton(
                  tooltip: '$n',
                  onPressed: () => _add(n),
                  icon: Icon(n < -50 ? Icons.keyboard_double_arrow_left : Icons.chevron_left),
                ),
              Expanded(
                child: Text(
                  money(_cash.abs()),
                  textAlign: TextAlign.center,
                  style: kDisplay.copyWith(fontSize: 26, color: _cash == 0 ? kPaper : kSun),
                ),
              ),
              for (final n in const [10, 100])
                IconButton(
                  tooltip: '+$n',
                  onPressed: () => _add(n),
                  icon: Icon(n > 50 ? Icons.keyboard_double_arrow_right : Icons.chevron_right),
                ),
            ],
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _give.isEmpty && _get.isEmpty
                ? null
                : () =>
                    widget.onOffer({'to': _to, 'give': _give.toList(), 'get': _get.toList(), 'cash': _cash}),
            child: Text(tx('Teklif et', 'Make the offer')),
          ),
        ],
      );
}

class _Log extends StatelessWidget {
  const _Log(this.s, this.g);
  final GameSession s;
  final LandGame g;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: kTableDeep, borderRadius: BorderRadius.circular(12)),
        child: ListView(
          reverse: true,
          padding: const EdgeInsets.all(12),
          children: [
            for (final e in g.log.reversed)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      margin: const EdgeInsets.only(top: 4, right: 8),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(color: kSeatColors[e['p'] as int], shape: BoxShape.circle),
                    ),
                    Expanded(child: Text(landLog(s, e), style: const TextStyle(fontSize: 14, height: 1.3))),
                  ],
                ),
              ),
          ],
        ),
      );
}

/// The 40 squares around the edge, clockwise from the bottom right corner.
class LandPainter extends CustomPainter {
  LandPainter(this.g, this.shown, this.open, this.turkish);
  final LandGame g;
  final List<int> shown;
  final int? open;
  final bool turkish;

  static const _corner = 1.55;

  /// Width of a square on the top and bottom, and height of one at the sides.
  static Size unit(Size s) => Size(s.width / (9 + 2 * _corner), s.height / (9 + 2 * _corner));

  static Rect inner(Size s) {
    final u = unit(s) * _corner;
    return Rect.fromLTRB(u.width, u.height, s.width - u.width, s.height - u.height);
  }

  static Rect cell(int i, Size s) {
    final u = unit(s), c = u * _corner;
    final side = i ~/ 10, k = i % 10;
    // Distance along the side, measured from the corner where it begins.
    double from(double corner, double one) => k == 0 ? 0 : corner + (k - 1) * one;
    final w = k == 0 ? c.width : u.width, h = k == 0 ? c.height : u.height;
    final x = from(c.width, u.width), y = from(c.height, u.height);
    return switch (side) {
      0 => Rect.fromLTWH(s.width - x - w, s.height - c.height, w, c.height),
      1 => Rect.fromLTWH(0, s.height - y - h, c.width, h),
      2 => Rect.fromLTWH(x, 0, w, c.height),
      _ => Rect.fromLTWH(s.width - c.width, y, c.width, h),
    };
  }

  @override
  void paint(Canvas c, Size s) => drawLandBoard(c, s, g, shown, open);

  @override
  bool shouldRepaint(LandPainter old) => true;
}
