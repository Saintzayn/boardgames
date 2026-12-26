import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/catan.dart';
import '../net/session.dart';
import 'app_state.dart';
import 'art.dart';
import 'match.dart';
import 'theme.dart';
import 'widgets.dart';

String resourceName(int r) => switch (r) {
      0 => tx('odun', 'wood'),
      1 => tx('tuğla', 'brick'),
      2 => tx('koyun', 'sheep'),
      3 => tx('buğday', 'wheat'),
      _ => tx('maden', 'ore'),
    };

String cardName(int c) => switch (c) {
      kKnight => tx('Şövalye', 'Knight'),
      kPoint => tx('Zafer puanı', 'Victory point'),
      kRoads => tx('Yol yapımı', 'Road building'),
      kPlenty => tx('Bolluk', 'Year of plenty'),
      _ => tx('Tekel', 'Monopoly'),
    };

String cardText(int c) => switch (c) {
      kKnight => tx('Haydudu taşı ve bir kart çal.', 'Move the robber and steal a card.'),
      kPoint => tx('1 puan. Kendiliğinden sayılır.', '1 point. Counts by itself.'),
      kRoads => tx('Bedava 2 yol yap.', 'Build 2 roads for free.'),
      kPlenty => tx('Bankadan istediğin 2 kaynağı al.', 'Take any 2 resources from the bank.'),
      _ => tx(
          'Bir kaynağı seç; herkes elindekini sana verir.',
          'Name a resource; everyone gives you all of theirs.',
        ),
    };

class ColonyView extends StatefulWidget {
  const ColonyView(this.session, {super.key});
  final GameSession session;
  @override
  State<ColonyView> createState() => _ColonyViewState();
}

class _ColonyViewState extends State<ColonyView> {
  GameSession get s => widget.session;
  late CatanGame g;

  /// What the player is placing: road, settle, city, or null.
  String? _build;
  int? _picked;
  String _stage = '';

  /// On a shared device, the seat that said it is holding the device.
  int _ready = -1;
  List<int> _drop = List.filled(5, 0);

  int get me => s.seat;
  bool get mine => me >= 0 && g.waitingFor.contains(me);
  bool get _covered => s.shared && !g.over && !g.inSetup && _ready != me;

  String? get _mode {
    if (!mine || _covered) return null;
    if (g.phase == 'settle' || g.phase == 'road' || g.phase == 'robber') return g.phase;
    if (g.freeRoads > 0) return 'road';
    return g.phase == 'main' ? _build : null;
  }

  String get _spotKind => switch (_mode) {
        'settle' || 'city' => 'corner',
        'road' => 'edge',
        'robber' => 'hex',
        _ => '',
      };

  List<int> get _spots => switch (_mode) {
        'settle' => g.settlementSpots(me),
        'city' => g.citySpots(me),
        'road' => g.roadSpots(me),
        'robber' => [
            for (var h = 0; h < g.terrain.length; h++)
              if (h != g.robber) h,
          ],
        _ => const [],
      };

  void _send(Map<String, dynamic> m, {int? as}) => s.send(m, as: as);

  Future<void> _place() async {
    final p = _picked, mode = _mode;
    if (p == null || mode == null) return;
    int? from;
    if (mode == 'robber') {
      final victims = g.robbable(me, p);
      if (victims.length == 1) from = victims[0];
      if (victims.length > 1) {
        from = await showDialog<int>(
          context: context,
          builder: (c) => SimpleDialog(
            backgroundColor: kPanel,
            title: Text(tx('Kimden çalınsın?', 'Steal from whom?')),
            children: [
              for (final v in victims)
                SimpleDialogOption(
                  onPressed: () => Navigator.pop(c, v),
                  child: Row(
                    children: [
                      _Dot(v),
                      const SizedBox(width: 10),
                      Text(
                        tx(
                          '${s.names[v]} (${g.handSizes[v]} kart)',
                          '${s.names[v]} (${g.handSizes[v]} cards)',
                        ),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
        if (from == null) return;
      }
    }
    setState(() {
      _picked = null;
      _build = null;
    });
    _send(switch (mode) {
      'road' => {'a': 'road', 'e': p},
      'robber' => {'a': 'robber', 'h': p, 'from': from},
      _ => {'a': mode, 'v': p},
    });
  }

  void _tapBoard(Offset o, Size size) {
    final kind = _spotKind;
    if (kind.isEmpty) return;
    int? best;
    var dist = ColonyPainter.scaleFor(size, g.island) * (kind == 'hex' ? .87 : .5);
    for (final i in _spots) {
      final d = (ColonyPainter.spot(size, g.island, kind, i) - o).distance;
      if (d < dist) {
        dist = d;
        best = i;
      }
    }
    if (best != null && best == _picked) {
      _place();
    } else {
      setState(() => _picked = best);
    }
  }

  @override
  Widget build(BuildContext context) {
    g = CatanGame.fromJson(s.view);
    final stage = '$me${g.turn}${g.phase}${g.setupStep}${g.freeRoads}${g.rolled}';
    if (stage != _stage) {
      _stage = stage;
      _picked = null;
      if (g.phase != 'main') _build = null;
      _drop = List.filled(5, 0);
    }
    return LayoutBuilder(
      builder: (context, b) {
        final wide = b.maxWidth > b.maxHeight && b.maxWidth > 720;
        final board = _board();
        final panel = Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _panel(),
        );
        if (wide && b.maxHeight < 560) {
          // A phone on its side: everything next to the board scrolls.
          return Row(
            children: [
              Expanded(
                child: Padding(padding: const EdgeInsets.fromLTRB(8, 0, 8, 8), child: board),
              ),
              SizedBox(
                width: b.maxWidth * .46,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(0, 4, 12, 12),
                  children: [
                    _strip(true),
                    const SizedBox(height: 8),
                    panel,
                    const SizedBox(height: 8),
                    SizedBox(height: 200, child: _LogList(s, g)),
                  ],
                ),
              ),
            ],
          );
        }
        if (wide) {
          return Row(
            children: [
              Expanded(
                child: Padding(padding: const EdgeInsets.fromLTRB(12, 0, 12, 12), child: board),
              ),
              SizedBox(
                width: min(390, b.maxWidth * .42),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 6, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (var p = 0; p < g.playerCount; p++)
                            SizedBox(width: (min(390, b.maxWidth * .42) - 24) / 2, child: _player(p)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(child: _LogList(s, g)),
                      const SizedBox(height: 10),
                      ConstrainedBox(
                        constraints: BoxConstraints(maxHeight: b.maxHeight * .62),
                        child: SingleChildScrollView(child: panel),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        }
        return Padding(
          padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
          child: Column(
            children: [
              _strip(g.playerCount > 2),
              Expanded(child: board),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showPanel<void>(context, (_) => SizedBox(height: 420, child: _LogList(s, g))),
                child: SizedBox(
                  height: 26,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          g.log.isEmpty ? '' : logText(s, g.log.last),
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
                constraints: BoxConstraints(maxHeight: b.maxHeight * .5),
                child: SingleChildScrollView(
                  child: SizedBox(width: double.infinity, child: panel),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _board() => LayoutBuilder(
        builder: (context, b) {
          final size = b.biggest;
          return InteractiveViewer(
            maxScale: 3,
            child: GestureDetector(
              key: const ValueKey('colony-board'),
              onTapUp: (d) => _tapBoard(d.localPosition, size),
              child: CustomPaint(
                size: size,
                painter: ColonyPainter(g, _spotKind, _spots, _picked, me >= 0 ? kSeatColors[me] : kPaper),
              ),
            ),
          );
        },
      );

  /// Everyone side by side, on two lines when there are many.
  Widget _strip(bool small) {
    final n = g.playerCount, perRow = n > 4 ? (n + 1) ~/ 2 : n;
    return Column(
      spacing: 6,
      children: [
        for (var from = 0; from < n; from += perRow)
          Row(
            spacing: 6,
            children: [
              for (var p = from; p < from + perRow; p++)
                Expanded(child: p < n ? _player(p, small: small) : const SizedBox()),
            ],
          ),
      ],
    );
  }

  Widget _player(int p, {bool small = false}) {
    final active = g.waitingFor.contains(p);
    final ink = active ? kInk : kPaper;
    final points = g.points(p);
    Widget stat(IconData i, String v, String tip, {bool lit = false}) => Tooltip(
          message: tip,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(i, size: 14, color: lit ? (active ? const Color(0xFFA85F00) : kSun) : ink),
              const SizedBox(width: 2),
              Text(
                v,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: lit ? (active ? const Color(0xFFA85F00) : kSun) : ink,
                ),
              ),
            ],
          ),
        );
    final stats = [
      stat(Icons.style, '${g.handSizes[p]}', tx('Kaynak kartı', 'Resource cards')),
      stat(Icons.auto_awesome, '${g.cardSizes[p]}', tx('Gelişim kartı', 'Development cards')),
      stat(Icons.shield, '${g.knights[p]}', tx('Oynanan şövalye', 'Knights played'), lit: g.largestArmy == p),
      stat(Icons.route, '${g.roadLength(p)}', tx('En uzun yolu', 'Longest road'), lit: g.longestRoad == p),
    ];
    return ClipRRect(
      borderRadius: cut(10),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: small ? 7 : 10, vertical: 7),
        decoration: BoxDecoration(
          color: active ? kPaper : kPanel,
          border: Border(left: BorderSide(color: kSeatColors[p], width: 6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    s.names[p],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: small ? 13 : 15, color: ink),
                  ),
                ),
                if (s.isBot(p)) ...[Icon(Icons.smart_toy, size: 14, color: ink), const SizedBox(width: 3)],
                if (!s.online(p)) Icon(Icons.wifi_off, size: 14, color: ink),
                Text(
                  '$points',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: small ? 17 : 20, color: ink),
                ),
              ],
            ),
            const SizedBox(height: 3),
            for (final row in small ? [stats.sublist(0, 2), stats.sublist(2)] : [stats])
              Row(
                children: [
                  for (final x in row)
                    Expanded(
                      child: Align(alignment: Alignment.centerLeft, child: x),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  List<Widget> _panel() {
    if (g.over) {
      return [
        ResultBar(
          s,
          tx('${s.names[g.winner!]} kazandı!', '${s.names[g.winner!]} wins!'),
          [for (var p = 0; p < g.playerCount; p++) '${s.names[p]} ${g.points(p)}'].join('  ·  '),
        ),
      ];
    }
    if (_covered) {
      return [
        _Hint(tx('Sıra ${s.names[me]} oyuncusunda. Cihazı ona ver.', 'Hand the device to ${s.names[me]}.')),
        const SizedBox(height: 10),
        FilledButton(onPressed: () => setState(() => _ready = me), child: Text(tx('Hazırım', "I'm ready"))),
      ];
    }
    return [
      _status(),
      if (g.offer != null) ...[const SizedBox(height: 8), _offerBox()],
      if (me >= 0 && !(g.inSetup && g.handSizes[me] == 0)) ...[const SizedBox(height: 8), _hand()],
      if (mine) ...[const SizedBox(height: 8), ..._actions()],
    ];
  }

  Widget _status() {
    final who = g.waitingFor.where((p) => p != me).map((p) => s.names[p]).join(', ');
    final text = !mine
        ? switch (g.phase) {
            'discard' => tx('Kart atması beklenen: $who', 'Waiting for $who to discard'),
            'robber' => tx('$who haydudu taşıyor', '$who is moving the robber'),
            'settle' || 'road' => tx('$who yerleşiyor', '$who is settling'),
            _ => tx('Sıra: $who', "$who's turn"),
          }
        : switch (_mode) {
            'settle' => tx('Köy için bir köşe seç', 'Pick a corner for your settlement'),
            'city' => tx('Şehre dönüşecek köyü seç', 'Pick a settlement to upgrade'),
            'road' => g.freeRoads > 0
                ? tx('Bedava yol: ${g.freeRoads} kaldı', 'Free roads left: ${g.freeRoads}')
                : tx('Yol için bir kenar seç', 'Pick an edge for your road'),
            'robber' => tx('Haydudu taşı', 'Move the robber'),
            _ => switch (g.phase) {
                'discard' => tx('${g.discards[me]} kart at', 'Discard ${g.discards[me]} cards'),
                'roll' => tx('Sıra sende', 'Your turn'),
                _ => tx('İnşa et, takas yap ya da turu bitir', 'Build, trade, or end your turn'),
              },
          };
    return Row(
      children: [
        Expanded(child: _Hint(text, strong: mine)),
        if (g.dice != null) ...[
          const SizedBox(width: 10),
          Die(g.dice![0], size: 32),
          const SizedBox(width: 6),
          Die(g.dice![1], size: 32, red: true),
        ],
      ],
    );
  }

  Widget _hand() {
    final h = g.hands[me]!;
    final discarding = g.phase == 'discard' && g.discards.containsKey(me);
    return Row(
      spacing: 6,
      children: [
        for (var r = 0; r < 5; r++)
          Expanded(
            child: Tooltip(
              message: resourceName(r),
              child: Material(
                color: kTerrain[r],
                borderRadius: cut(9),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: ValueKey('hand-$r'),
                  onTap: !discarding || h[r] == 0
                      ? null
                      : () => setState(() => _drop[r] = _drop[r] < h[r] ? _drop[r] + 1 : 0),
                  child: Opacity(
                    opacity: h[r] == 0 ? .45 : 1,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Column(
                        children: [
                          ResourceIcon(r, size: 28),
                          Text(
                            _drop[r] > 0 ? '${h[r]} -${_drop[r]}' : '${h[r]}',
                            style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 17),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  List<Widget> _actions() {
    if (g.phase == 'discard') {
      final left = g.discards[me]! - _drop.fold(0, (a, b) => a + b);
      return [
        Text(
          tx('Atacağın kartlara dokun.', 'Tap the cards you want to discard.'),
          style: const TextStyle(color: kMuted),
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: left == 0 ? () => _send({'a': 'discard', 'r': _drop}) : null,
          child: Text(
            left == 0
                ? tx('Kartları at', 'Discard')
                : left > 0
                    ? tx('$left kart daha seç', 'Pick $left more')
                    : tx('${-left} kart fazla', '${-left} too many'),
          ),
        ),
      ];
    }
    final mode = _mode;
    if (mode != null) {
      return [
        Row(
          spacing: 8,
          children: [
            if (_build != null && g.freeRoads == 0 && g.phase == 'main')
              Expanded(
                child: OutlinedButton(
                  onPressed: () => setState(() {
                    _build = null;
                    _picked = null;
                  }),
                  child: Text(tx('Vazgeç', 'Cancel')),
                ),
              ),
            Expanded(
              child: FilledButton(
                onPressed: _picked == null ? null : _place,
                child: Text(tx('Yerleştir', 'Place')),
              ),
            ),
          ],
        ),
      ];
    }
    final cards = g.cards[me]!;
    final cardButton = OutlinedButton(
      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
      onPressed: g.cardSizes[me] == 0 ? null : _showCards,
      child: FittedBox(child: Text(tx('Kartlarım (${g.cardSizes[me]})', 'My cards (${g.cardSizes[me]})'))),
    );
    if (g.phase == 'roll') {
      return [
        Row(
          spacing: 8,
          children: [
            if (cards.any((x) => x > 0)) Expanded(child: cardButton),
            Expanded(
              flex: 2,
              child: FilledButton.icon(
                onPressed: () => _send({'a': 'roll'}),
                icon: const Icon(Icons.casino),
                label: Text(tx('Zar at', 'Roll')),
              ),
            ),
          ],
        ),
      ];
    }
    final h = g.handSizes[me];
    return [
      Row(
        spacing: 6,
        children: [
          _buildTile(
            'road',
            tx('Yol', 'Road'),
            kRoadCost,
            g.piecesLeft(me, 'road'),
            () => g.roadSpots(me).isNotEmpty,
          ),
          _buildTile(
            'settle',
            tx('Köy', 'Settlement'),
            kSettlementCost,
            g.piecesLeft(me, 'settle'),
            () => g.settlementSpots(me).isNotEmpty,
          ),
          _buildTile(
            'city',
            tx('Şehir', 'City'),
            kCityCost,
            g.piecesLeft(me, 'city'),
            () => g.citySpots(me).isNotEmpty,
          ),
          _buildTile('buy', tx('Kart', 'Card'), kCardCost, g.deckSize, () => true),
        ],
      ),
      const SizedBox(height: 8),
      Row(
        spacing: 6,
        children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: h == 0 || g.offer != null ? null : _showTrade,
              child: Text(tx('Takas', 'Trade')),
            ),
          ),
          Expanded(child: cardButton),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
              onPressed: () => _send({'a': 'end'}),
              child: FittedBox(child: Text(tx('Turu bitir', 'End turn'))),
            ),
          ),
        ],
      ),
    ];
  }

  Widget _buildTile(String kind, String label, List<int> cost, int left, bool Function() fits) {
    final ok = left > 0 && g.canPay(me, cost) && fits();
    return Expanded(
      child: Opacity(
        opacity: ok ? 1 : .5,
        child: Material(
          color: kPaper,
          borderRadius: cut(9),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('build-$kind'),
            onTap: !ok
                ? null
                : kind == 'buy'
                    ? () => _send({'a': 'buy'})
                    : () => setState(() {
                          _build = kind;
                          _picked = null;
                        }),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 3),
              child: Column(
                children: [
                  FittedBox(
                    child: Text(
                      label,
                      style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 14),
                    ),
                  ),
                  const SizedBox(height: 4),
                  SizedBox(
                    height: 17,
                    child: FittedBox(
                      child: Row(
                        children: [
                          for (var r = 0; r < 5; r++)
                            for (var i = 0; i < cost[r]; i++) ResourceIcon(r, size: 17),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tx('$left kaldı', '$left left'),
                    style: const TextStyle(color: Color(0xFF5E5340), fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _offerBox() {
    final o = g.offer!;
    final owner = me == g.turn;
    final others = [
      for (var p = 0; p < g.playerCount; p++)
        if (p != g.turn) p,
    ];
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kTableDeep,
        borderRadius: cut(12),
        border: Border.all(color: kSun, width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                owner
                    ? tx('Veriyorsun', 'You give')
                    : tx('${s.names[g.turn]} veriyor', '${s.names[g.turn]} gives'),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              _Bundle(o.give),
              Text(tx('karşılığında', 'for'), style: const TextStyle(fontWeight: FontWeight.w600)),
              _Bundle(o.get),
            ],
          ),
          const SizedBox(height: 10),
          if (owner) ...[
            for (final p in others)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    _Dot(p),
                    const SizedBox(width: 8),
                    Expanded(child: Text(s.names[p], overflow: TextOverflow.ellipsis)),
                    if (s.shared)
                      FilledButton(
                        onPressed: () {
                          _send({'a': 'answer', 'ok': true}, as: p);
                          final now = CatanGame.fromJson(s.view);
                          if (now.offer?.answers[p] == true) _send({'a': 'accept', 'p': p});
                        },
                        child: Text(tx('Takas et', 'Trade')),
                      )
                    else if (o.answers[p] == true)
                      FilledButton(
                        onPressed: () => _send({'a': 'accept', 'p': p}),
                        child: Text(tx('Takas et', 'Trade')),
                      )
                    else
                      Text(
                        o.answers[p] == false ? tx('istemedi', 'declined') : tx('düşünüyor', 'thinking'),
                        style: const TextStyle(color: kMuted),
                      ),
                  ],
                ),
              ),
            OutlinedButton(
              onPressed: () => _send({'a': 'cancel'}),
              child: Text(tx('Teklifi geri çek', 'Withdraw')),
            ),
          ] else if (me >= 0)
            o.answers.containsKey(me)
                ? Text(
                    o.answers[me]!
                        ? tx(
                            'Kabul ettin, karar ${s.names[g.turn]} oyuncusunda.',
                            'You accepted; ${s.names[g.turn]} decides.',
                          )
                        : tx('Reddettin.', 'You declined.'),
                    style: const TextStyle(color: kMuted),
                  )
                : Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: g.canPay(me, o.get) ? () => _send({'a': 'answer', 'ok': true}) : null,
                          child: Text(
                            g.canPay(me, o.get) ? tx('Kabul et', 'Accept') : tx('Kartın yok', 'No cards'),
                          ),
                        ),
                      ),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => _send({'a': 'answer', 'ok': false}),
                          child: Text(tx('İstemem', 'Decline')),
                        ),
                      ),
                    ],
                  ),
        ],
      ),
    );
  }

  void _showCards() => showPanel<void>(context, (c) {
        final cards = g.cards[me]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(tx('Kartlarım', 'My cards'), style: kDisplay.copyWith(fontSize: 26)),
            const SizedBox(height: 10),
            for (var k = 0; k < 5; k++)
              if (cards[k] > 0)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${cardName(k)}${cards[k] > 1 ? ' ×${cards[k]}' : ''}',
                              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                            ),
                            Text(cardText(k), style: const TextStyle(color: kMuted)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (k != kPoint)
                        FilledButton(
                          onPressed: !mine || !g.canPlayCard(k)
                              ? null
                              : () {
                                  Navigator.pop(c);
                                  _playCard(k);
                                },
                          child: Text(tx('Oyna', 'Play')),
                        ),
                    ],
                  ),
                ),
            const SizedBox(height: 6),
            Text(
              tx(
                'Turda bir kart oynanır. Yeni alınan kart sonraki turda oynanır.',
                'One card per turn. A new card can be played from your next turn.',
              ),
              style: const TextStyle(color: kMuted, fontSize: 13),
            ),
          ],
        );
      });

  Future<void> _playCard(int k) async {
    switch (k) {
      case kKnight:
        _send({'a': 'knight'});
      case kRoads:
        _send({'a': 'roads'});
      case kMonopoly:
        final t = await showPanel<int>(
          context,
          (c) =>
              _PickResources(title: tx('Hangi kaynak?', 'Which resource?'), total: 1, max: List.filled(5, 1)),
        );
        if (t != null) _send({'a': 'mono', 't': t});
      case kPlenty:
        final total = min(2, g.bank.fold(0, (a, b) => a + b));
        final r = await showPanel<List<int>>(
          context,
          (c) => _PickResources(
            title: tx('$total kaynak seç', 'Pick $total resources'),
            total: total,
            max: g.bank,
            many: true,
          ),
        );
        if (r != null) _send({'a': 'plenty', 'r': r});
    }
  }

  void _showTrade() => showPanel<void>(
        context,
        (c) => _TradePanel(
          game: g,
          seat: me,
          onBank: (give, get) {
            Navigator.pop(c);
            _send({'a': 'bank', 'give': give, 'get': get});
          },
          onOffer: (give, get) {
            Navigator.pop(c);
            _send({'a': 'offer', 'give': give, 'get': get});
          },
        ),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text, {this.strong = true});
  final String text;
  final bool strong;
  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: strong ? kSun : kMuted),
      );
}

class _Dot extends StatelessWidget {
  const _Dot(this.seat);
  final int seat;
  @override
  Widget build(BuildContext context) => Container(
        width: 14,
        height: 14,
        decoration: BoxDecoration(color: kSeatColors[seat], shape: BoxShape.circle),
      );
}

class _Bundle extends StatelessWidget {
  const _Bundle(this.r);
  final List<int> r;
  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 5,
        children: [
          for (var i = 0; i < 5; i++)
            if (r[i] > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(color: kTerrain[i], borderRadius: cut(7)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${r[i]}',
                      style: const TextStyle(color: kInk, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 3),
                    ResourceIcon(i, size: 18),
                  ],
                ),
              ),
        ],
      );
}

/// One resource with minus and plus buttons.
class _Stepper extends StatelessWidget {
  const _Stepper(this.resource, this.value, this.max, this.onChanged);
  final int resource;
  final int value;
  final int max;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(
          children: [
            Material(
              color: kTerrain[resource],
              borderRadius: cut(9),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: value < max ? () => onChanged(value + 1) : null,
                child: Opacity(
                  opacity: max == 0 ? .4 : 1,
                  child: SizedBox(
                    width: double.infinity,
                    height: 62,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ResourceIcon(resource, size: 26),
                        Text(
                          '$value',
                          style: const TextStyle(color: kInk, fontWeight: FontWeight.w800, fontSize: 17),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: tx('Azalt', 'Less'),
              onPressed: value > 0 ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove),
            ),
          ],
        ),
      );
}

class _PickResources extends StatefulWidget {
  const _PickResources({required this.title, required this.total, required this.max, this.many = false});
  final String title;
  final int total;
  final List<int> max;
  final bool many;
  @override
  State<_PickResources> createState() => _PickResourcesState();
}

class _PickResourcesState extends State<_PickResources> {
  final List<int> _r = List.filled(5, 0);
  @override
  Widget build(BuildContext context) {
    final sum = _r.fold(0, (a, b) => a + b);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(widget.title, style: kDisplay.copyWith(fontSize: 26)),
        const SizedBox(height: 14),
        Row(
          spacing: 6,
          children: [
            for (var i = 0; i < 5; i++)
              _Stepper(
                i,
                _r[i],
                min(widget.max[i], _r[i] + widget.total - sum),
                (v) => setState(() => _r[i] = v),
              ),
          ],
        ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: sum == widget.total
              ? () => widget.many ? Navigator.pop(context, _r) : Navigator.pop(context, _r.indexOf(1))
              : null,
          child: Text(tx('Tamam', 'OK')),
        ),
      ],
    );
  }
}

class _TradePanel extends StatefulWidget {
  const _TradePanel({required this.game, required this.seat, required this.onBank, required this.onOffer});
  final CatanGame game;
  final int seat;
  final void Function(int give, int get) onBank;
  final void Function(List<int> give, List<int> get) onOffer;
  @override
  State<_TradePanel> createState() => _TradePanelState();
}

class _TradePanelState extends State<_TradePanel> {
  final List<int> _give = List.filled(5, 0), _get = List.filled(5, 0);

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final hand = g.hands[widget.seat]!;
    int sum(List<int> l) => l.fold(0, (a, b) => a + b);
    final from = _give.indexWhere((x) => x > 0), to = _get.indexWhere((x) => x > 0);
    final bank = from >= 0 &&
        to >= 0 &&
        sum(_give) == _give[from] &&
        sum(_get) == 1 &&
        _give[from] == g.bankRate(widget.seat, from) &&
        g.bank[to] > 0;
    final offer = from >= 0 && to >= 0;
    const head = TextStyle(fontWeight: FontWeight.w800, fontSize: 16);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tx('Takas', 'Trade'), style: kDisplay.copyWith(fontSize: 26)),
        const SizedBox(height: 12),
        Text(tx('Vereceğin', 'You give'), style: head),
        const SizedBox(height: 6),
        Row(
          spacing: 6,
          children: [
            for (var i = 0; i < 5; i++)
              _Stepper(i, _give[i], _get[i] > 0 ? 0 : hand[i], (v) => setState(() => _give[i] = v)),
          ],
        ),
        const SizedBox(height: 4),
        Text(tx('Alacağın', 'You get'), style: head),
        const SizedBox(height: 6),
        Row(
          spacing: 6,
          children: [
            for (var i = 0; i < 5; i++)
              _Stepper(i, _get[i], _give[i] > 0 ? 0 : 9, (v) => setState(() => _get[i] = v)),
          ],
        ),
        Text(
          tx('Banka oranların: ', 'Your bank rates: ') +
              [for (var i = 0; i < 5; i++) '${resourceName(i)} ${g.bankRate(widget.seat, i)}:1'].join(', '),
          style: const TextStyle(color: kMuted, fontSize: 13),
        ),
        const SizedBox(height: 12),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                onPressed: bank ? () => widget.onBank(from, to) : null,
                child: FittedBox(child: Text(tx('Bankayla değiş', 'Trade with bank'))),
              ),
            ),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 6)),
                onPressed: offer ? () => widget.onOffer(_give, _get) : null,
                child: FittedBox(child: Text(tx('Oyunculara öner', 'Offer to players'))),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

String _list(Object? raw) {
  final r = List<int>.from(raw! as List);
  return [
    for (var i = 0; i < 5; i++)
      if (r[i] > 0) '${r[i]} ${resourceName(i)}',
  ].join(', ');
}

String logText(GameSession s, Map<String, dynamic> e) {
  final p = e['p'] as int;
  final n = s.names[p];
  switch (e['k']) {
    case 'begin':
      return tx('Yerleşim bitti, oyun başladı.', 'Everyone has settled. The game begins.');
    case 'roll':
      final d = List<int>.from(e['d'] as List);
      return tx('$n ${d[0] + d[1]} attı (${d[0]}+${d[1]})', '$n rolled ${d[0] + d[1]} (${d[0]}+${d[1]})');
    case 'gain':
      return '$n: +${_list(e['r'])}';
    case 'road':
      return tx('$n yol yaptı', '$n built a road');
    case 'settle':
      return tx('$n köy kurdu', '$n built a settlement');
    case 'city':
      return tx('$n şehir kurdu', '$n built a city');
    case 'buy':
      return tx('$n gelişim kartı aldı', '$n bought a development card');
    case 'discard':
      return tx('$n ${e['n']} kart attı', '$n discarded ${e['n']} cards');
    case 'robber':
      return tx('$n haydudu taşıdı', '$n moved the robber');
    case 'steal':
      final from = s.names[e['from'] as int];
      final r = e['secret'] as int?;
      // On a shared screen everyone reads the log, so keep the card secret.
      return r == null || s.shared
          ? tx('$n, $from oyuncusundan bir kart çaldı', '$n stole a card from $from')
          : tx(
              '$n, $from oyuncusundan 1 ${resourceName(r)} çaldı',
              '$n stole 1 ${resourceName(r)} from $from',
            );
    case 'mono':
      return tx(
        '$n tekel: ${e['n']} ${resourceName(e['t'] as int)} topladı',
        '$n played Monopoly and took ${e['n']} ${resourceName(e['t'] as int)}',
      );
    case 'card':
      return tx('$n oynadı: ${cardName(e['c'] as int)}', '$n played ${cardName(e['c'] as int)}');
    case 'bank':
      return tx(
        '$n bankaya ${e['n']} ${resourceName(e['give'] as int)} verip 1 ${resourceName(e['get'] as int)} aldı',
        '$n gave the bank ${e['n']} ${resourceName(e['give'] as int)} for 1 ${resourceName(e['get'] as int)}',
      );
    case 'trade':
      final w = s.names[e['with'] as int];
      return tx(
        '$n, $w ile takas yaptı: ${_list(e['give'])} verip ${_list(e['get'])} aldı',
        '$n traded with $w: gave ${_list(e['give'])}, got ${_list(e['get'])}',
      );
    case 'longest':
      return tx('En uzun yol artık $n oyuncusunda (${e['n']})', '$n now has the longest road (${e['n']})');
    case 'army':
      return tx('En büyük ordu artık $n oyuncusunda', '$n now has the largest army');
    case 'win':
      return tx('$n kazandı!', '$n wins!');
  }
  return '';
}

class _LogList extends StatelessWidget {
  const _LogList(this.s, this.g);
  final GameSession s;
  final CatanGame g;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(color: kTableDeep, borderRadius: cut(12)),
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
                    Padding(
                      padding: const EdgeInsets.only(top: 3, right: 8),
                      child: Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: kSeatColors[e['p'] as int], shape: BoxShape.circle),
                      ),
                    ),
                    Expanded(child: Text(logText(s, e), style: const TextStyle(fontSize: 14, height: 1.3))),
                  ],
                ),
              ),
          ],
        ),
      );
}
