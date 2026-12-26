import 'dart:math';

import 'game.dart';

/// The fixed shape of an island. Coordinates use a hex side length of 1.
class Topology {
  Topology._(List<int> rows) {
    final ids = <String, int>{};
    final edgeIds = <String, int>{};
    for (var r = 0; r < rows.length; r++) {
      for (var q = 0; q < rows[r]; q++) {
        final cx = sqrt(3) * (q - (rows[r] - 1) / 2), cy = 1.5 * (r - (rows.length - 1) / 2);
        final h = hexX.length;
        hexX.add(cx);
        hexY.add(cy);
        final vs = <int>[];
        for (var i = 0; i < 6; i++) {
          final x = cx + sin(pi / 3 * i), y = cy - cos(pi / 3 * i);
          final key = '${(x * 100).round()},${(y * 100).round()}';
          final v = ids.putIfAbsent(key, () {
            vx.add(x);
            vy.add(y);
            cornerHexes.add([]);
            cornerEdges.add([]);
            return vx.length - 1;
          });
          cornerHexes[v].add(h);
          vs.add(v);
        }
        hexCorners.add(vs);
        for (var i = 0; i < 6; i++) {
          final a = min(vs[i], vs[(i + 1) % 6]), b = max(vs[i], vs[(i + 1) % 6]);
          final e = edgeIds.putIfAbsent('$a-$b', () {
            edges.add([a, b]);
            edgeHexes.add([]);
            cornerEdges[a].add(edges.length - 1);
            cornerEdges[b].add(edges.length - 1);
            return edges.length - 1;
          });
          edgeHexes[e].add(h);
        }
      }
    }
    // Walk around the coast so that neighbours in the list touch each other.
    bool shore(int e) => edgeHexes[e].length == 1;
    var e = [
      for (var i = 0; i < edges.length; i++)
        if (shore(i)) i,
    ].first;
    var v = edges[e][1];
    do {
      coast.add(e);
      e = cornerEdges[v].firstWhere((x) => x != e && shore(x));
      v = other(e, v);
    } while (e != coast.first);
  }

  /// 19 hexes, for up to four players.
  static final Topology small = Topology._(const [3, 4, 5, 4, 3]);

  /// 30 hexes, for five or six players.
  static final Topology large = Topology._(const [3, 4, 5, 6, 5, 4, 3]);

  final List<double> hexX = [], hexY = [], vx = [], vy = [];
  final List<List<int>> hexCorners = [], cornerHexes = [], cornerEdges = [], edges = [], edgeHexes = [];
  final List<int> coast = [];

  int other(int e, int v) => edges[e][0] == v ? edges[e][1] : edges[e][0];

  Iterable<int> neighbours(int v) => cornerEdges[v].map((e) => other(e, v));

  bool hexesTouch(int a, int b) => a != b && hexCorners[a].where(hexCorners[b].contains).length == 2;
}

/// Resources: 0 wood, 1 brick, 2 sheep, 3 wheat, 4 ore. Terrain 5 is desert.
const int kResources = 5;
const List<int> kRoadCost = [1, 1, 0, 0, 0];
const List<int> kSettlementCost = [1, 1, 1, 1, 0];
const List<int> kCityCost = [0, 0, 0, 2, 3];
const List<int> kCardCost = [0, 0, 1, 1, 1];

/// Development cards.
const int kKnight = 0, kPoint = 1, kRoads = 2, kPlenty = 3, kMonopoly = 4;

int _sum(List<int> l) => l.fold(0, (a, b) => a + b);

class CatanGame extends Game {
  CatanGame(this.playerCount, {Random? random}) : _rng = random ?? Random.secure() {
    final n = playerCount;
    final big = n > 4;
    final tiles = big ? const [6, 5, 6, 6, 5, 2] : const [4, 3, 4, 4, 3, 1];
    terrain = [for (var t = 0; t < 6; t++) ...List.filled(tiles[t], t)]..shuffle(_rng);
    bank = List.filled(5, big ? 24 : 19);
    numbers = _dealNumbers();
    robber = terrain.indexOf(5);
    final kinds = [0, 1, 2, 3, 4, if (big) 2, for (var i = 0; i < (big ? 5 : 4); i++) 5]..shuffle(_rng);
    final coast = _t.coast;
    harbors = {for (var i = 0; i < kinds.length; i++) coast[i * coast.length ~/ kinds.length]: kinds[i]};
    hands = List.generate(n, (_) => List.filled(5, 0));
    cards = List.generate(n, (_) => List.filled(5, 0));
    handSizes = List.filled(n, 0);
    cardSizes = List.filled(n, 0);
    knights = List.filled(n, 0);
    fresh = List.filled(5, 0);
    _deck = [
      ...List.filled(big ? 20 : 14, kKnight),
      ...List.filled(5, kPoint),
      ...List.filled(big ? 3 : 2, kRoads),
      ...List.filled(big ? 3 : 2, kPlenty),
      ...List.filled(big ? 3 : 2, kMonopoly),
    ]..shuffle(_rng);
    deckSize = _deck.length;
  }

  CatanGame.fromJson(Json j) : playerCount = j['n'] as int, _rng = Random() {
    List<int> ints(String k) => List<int>.from(j[k] as List);
    Map<int, int> map(String k) => (j[k] as Map).map((a, b) => MapEntry(int.parse(a as String), b as int));
    List<List<int>?> grid(String k) => [
      for (final x in j[k] as List) x == null ? null : List<int>.from(x as List),
    ];
    terrain = ints('terrain');
    numbers = ints('numbers');
    harbors = map('harbors');
    robber = j['robber'] as int;
    settlements = map('settlements');
    cities = map('cities');
    roads = map('roads');
    bank = ints('bank');
    hands = grid('hands');
    cards = grid('cards');
    handSizes = ints('handSizes');
    cardSizes = ints('cardSizes');
    knights = ints('knights');
    fresh = ints('fresh');
    _deck = [];
    deckSize = j['deck'] as int;
    turn = j['turn'] as int;
    phase = j['phase'] as String;
    setupStep = j['setup'] as int;
    lastSettlement = j['lastS'] as int;
    dice = j['dice'] == null ? null : ints('dice');
    rolled = j['rolled'] as bool;
    cardPlayed = j['played'] as bool;
    freeRoads = j['free'] as int;
    discards = map('discards');
    offer = j['offer'] == null ? null : TradeOffer.fromJson((j['offer'] as Map).cast<String, dynamic>());
    longestRoad = j['road'] as int?;
    largestArmy = j['army'] as int?;
    _winner = j['winner'] as int?;
    log = [for (final e in j['log'] as List) (e as Map).cast<String, dynamic>()];
  }

  @override
  final int playerCount;
  final Random _rng;

  late List<int> terrain;
  late List<int> numbers;

  /// Coast edge -> resource it trades 2:1, or 5 for a 3:1 harbour.
  late Map<int, int> harbors;
  late int robber;
  Map<int, int> settlements = {};
  Map<int, int> cities = {};
  Map<int, int> roads = {};
  late List<int> bank;

  /// Null for a player whose hand the viewer may not see.
  late List<List<int>?> hands;
  late List<List<int>?> cards;
  late List<int> handSizes;
  late List<int> cardSizes;
  late List<int> knights;

  /// Development cards the current player bought this turn.
  late List<int> fresh;
  late List<int> _deck;
  late int deckSize;

  int turn = 0;

  /// settle, road (both setup) / roll, discard, robber, main, over.
  String phase = 'settle';
  int setupStep = 0;
  int lastSettlement = -1;
  List<int>? dice;
  bool rolled = false;
  bool cardPlayed = false;
  int freeRoads = 0;
  Map<int, int> discards = {};
  TradeOffer? offer;
  int? longestRoad;
  int? largestArmy;
  int? _winner;
  List<Json> log = [];

  late final Topology _t = playerCount > 4 ? Topology.large : Topology.small;

  /// The island this game is played on.
  Topology get island => _t;

  List<int> _dealNumbers() {
    final pool = playerCount > 4
        ? [
            2,
            2,
            12,
            12,
            for (final n in const [3, 4, 5, 6, 8, 9, 10, 11]) ...[n, n, n],
          ]
        : [
            2,
            12,
            for (final n in const [3, 4, 5, 6, 8, 9, 10, 11]) ...[n, n],
          ];
    while (true) {
      pool.shuffle(_rng);
      var k = 0;
      final out = [for (final t in terrain) t == 5 ? 0 : pool[k++]];
      bool hot(int h) => out[h] == 6 || out[h] == 8;
      var ok = true;
      for (var a = 0; a < out.length && ok; a++) {
        for (var b = a + 1; b < out.length && ok; b++) {
          if (hot(a) && hot(b) && _t.hexesTouch(a, b)) ok = false;
        }
      }
      if (ok) return out;
    }
  }

  @override
  bool get over => phase == 'over';
  @override
  int? get winner => _winner;
  @override
  List<int> get waitingFor {
    if (over) return const [];
    if (phase == 'discard') return discards.keys.toList()..sort();
    return [turn];
  }

  bool get inSetup => phase == 'settle' || phase == 'road';

  // ---- Reading the board (used by both the rules and the UI) ----

  int? ownerAt(int v) => settlements[v] ?? cities[v];

  int publicPoints(int p) =>
      settlements.values.where((x) => x == p).length +
      2 * cities.values.where((x) => x == p).length +
      (longestRoad == p ? 2 : 0) +
      (largestArmy == p ? 2 : 0);

  int points(int p) => publicPoints(p) + (cards[p]?[kPoint] ?? 0);

  bool _farEnough(int v) => ownerAt(v) == null && _t.neighbours(v).every((n) => ownerAt(n) == null);

  bool _roadFits(int p, int e) =>
      roads[e] == null &&
      _t.edges[e].any((v) {
        final o = ownerAt(v);
        if (o != null) return o == p;
        return _t.cornerEdges[v].any((x) => roads[x] == p);
      });

  List<int> settlementSpots(int p) => [
    for (var v = 0; v < _t.vx.length; v++)
      if (_farEnough(v) && (phase == 'settle' || _t.cornerEdges[v].any((e) => roads[e] == p))) v,
  ];

  List<int> roadSpots(int p) => [
    for (var e = 0; e < _t.edges.length; e++)
      if (phase == 'road' ? roads[e] == null && _t.edges[e].contains(lastSettlement) : _roadFits(p, e)) e,
  ];

  List<int> citySpots(int p) => [
    for (final s in settlements.entries)
      if (s.value == p) s.key,
  ];

  int piecesLeft(int p, String kind) => switch (kind) {
    'road' => 15 - roads.values.where((x) => x == p).length,
    'settle' => 5 - settlements.values.where((x) => x == p).length,
    _ => 4 - cities.values.where((x) => x == p).length,
  };

  bool canPay(int p, List<int> cost) {
    final h = hands[p];
    if (h == null) return false;
    for (var i = 0; i < 5; i++) {
      if (h[i] < cost[i]) return false;
    }
    return true;
  }

  /// How many [resource] the bank wants for one card, given p's harbours.
  int bankRate(int p, int resource) {
    var rate = 4;
    for (final h in harbors.entries) {
      if (_t.edges[h.key].any((v) => ownerAt(v) == p)) {
        if (h.value == resource) return 2;
        if (h.value == 5) rate = 3;
      }
    }
    return rate;
  }

  /// Players that can be robbed from [hex].
  List<int> robbable(int p, int hex) => {
    for (final v in _t.hexCorners[hex])
      if (ownerAt(v) != null && ownerAt(v) != p && handSizes[ownerAt(v)!] > 0) ownerAt(v)!,
  }.toList()..sort();

  bool canPlayCard(int kind) =>
      !cardPlayed &&
      kind != kPoint &&
      (phase == 'main' || phase == 'roll') &&
      freeRoads == 0 &&
      (cards[turn]?[kind] ?? 0) > fresh[kind];

  int roadLength(int p) {
    var best = 0;
    final used = <int>{};
    void walk(int v, int len) {
      if (len > best) best = len;
      final o = ownerAt(v);
      if (len > 0 && o != null && o != p) return;
      for (final e in _t.cornerEdges[v]) {
        if (roads[e] != p || !used.add(e)) continue;
        walk(_t.other(e, v), len + 1);
        used.remove(e);
      }
    }

    for (var v = 0; v < _t.vx.length; v++) {
      if (_t.cornerEdges[v].any((e) => roads[e] == p)) walk(v, 0);
    }
    return best;
  }

  // ---- Changing the state ----

  void _log(String kind, int p, [Json extra = const {}]) {
    log.add({'k': kind, 'p': p, ...extra});
    if (log.length > 80) log.removeAt(0);
  }

  void _gain(int p, List<int> r) {
    for (var i = 0; i < 5; i++) {
      hands[p]![i] += r[i];
      bank[i] -= r[i];
    }
    handSizes[p] = _sum(hands[p]!);
  }

  void _pay(int p, List<int> cost) {
    if (!canPay(p, cost)) {
      throw const GameError('Yeterli kaynağın yok.', 'You do not have enough resources.');
    }
    _gain(p, [for (final c in cost) -c]);
  }

  void _handOver(int from, int to, List<int> r) {
    for (var i = 0; i < 5; i++) {
      hands[from]![i] -= r[i];
      hands[to]![i] += r[i];
    }
    handSizes[from] = _sum(hands[from]!);
    handSizes[to] = _sum(hands[to]!);
  }

  void _updateLongestRoad() {
    final len = [for (var p = 0; p < playerCount; p++) roadLength(p)];
    final best = len.reduce(max);
    final h = longestRoad;
    if (h != null && len[h] >= 5 && len[h] == best) return;
    final top = [
      for (var p = 0; p < playerCount; p++)
        if (len[p] == best) p,
    ];
    longestRoad = best >= 5 && top.length == 1 ? top[0] : null;
    if (longestRoad != null && longestRoad != h) _log('longest', longestRoad!, {'n': best});
  }

  void _checkWin() {
    if (!inSetup && points(turn) >= 10) {
      phase = 'over';
      _winner = turn;
      offer = null;
      _log('win', turn);
    }
  }

  Never _illegal() => throw const GameError('Bu hamle geçerli değil.', 'That move is not legal.');

  void _need(bool ok) {
    if (!ok) _illegal();
  }

  static List<int> _resources(Object? raw) {
    if (raw is! List || raw.length != 5 || raw.any((x) => x is! int || x < 0 || x > 24)) {
      throw const GameError('Geçersiz istek.', 'Invalid request.');
    }
    return List<int>.from(raw);
  }

  static int _index(Object? raw, int length) {
    if (raw is! int || raw < 0 || raw >= length) {
      throw const GameError('Geçersiz istek.', 'Invalid request.');
    }
    return raw;
  }

  @override
  void apply(int player, Json move) {
    if (over) throw const GameError('Oyun bitti.', 'The game is over.');
    if (player < 0 || player >= playerCount) {
      throw const GameError('Bu oyunda izleyicisin.', 'You are watching this game.');
    }
    final a = move['a'];
    if (a == 'discard') return _discard(player, _resources(move['r']));
    if (a == 'answer') return _answer(player, move['ok'] == true);
    if (phase == 'discard') {
      throw const GameError('Önce kart atılması bekleniyor.', 'Waiting for players to discard.');
    }
    if (player != turn) throw const GameError('Sıra sende değil.', 'It is not your turn.');
    switch (a) {
      case 'settle':
        _settle(player, _index(move['v'], _t.vx.length));
      case 'road':
        _road(player, _index(move['e'], _t.edges.length));
      case 'city':
        final v = _index(move['v'], _t.vx.length);
        _need(phase == 'main' && settlements[v] == player && piecesLeft(player, 'city') > 0);
        _pay(player, kCityCost);
        settlements.remove(v);
        cities[v] = player;
        _log('city', player);
      case 'roll':
        _need(phase == 'roll');
        _roll([_rng.nextInt(6) + 1, _rng.nextInt(6) + 1]);
      case 'robber':
        _moveRobber(player, _index(move['h'], terrain.length), move['from'] as int?);
      case 'buy':
        _need(phase == 'main');
        if (_deck.isEmpty) throw const GameError('Kart kalmadı.', 'No cards left.');
        _pay(player, kCardCost);
        final c = _deck.removeLast();
        deckSize = _deck.length;
        cards[player]![c]++;
        cardSizes[player]++;
        fresh[c]++;
        _log('buy', player);
      case 'knight' || 'roads' || 'plenty' || 'mono':
        _playCard(player, a as String, move);
      case 'bank':
        _bankTrade(player, _index(move['give'], 5), _index(move['get'], 5));
      case 'offer':
        _makeOffer(player, _resources(move['give']), _resources(move['get']));
      case 'accept':
        _acceptOffer(player, _index(move['p'], playerCount));
      case 'cancel':
        offer = null;
      case 'end':
        _need(phase == 'main');
        _endTurn();
      default:
        _illegal();
    }
    _checkWin();
  }

  void _settle(int p, int v) {
    if (!settlementSpots(p).contains(v)) {
      throw const GameError('Buraya köy kurulamaz.', 'You cannot build a settlement there.');
    }
    if (phase == 'settle') {
      settlements[v] = p;
      lastSettlement = v;
      phase = 'road';
      if (setupStep >= playerCount) {
        final r = List.filled(5, 0);
        for (final h in _t.cornerHexes[v]) {
          if (terrain[h] < 5) r[terrain[h]]++;
        }
        _gain(p, r);
      }
      return;
    }
    _need(phase == 'main' && piecesLeft(p, 'settle') > 0);
    _pay(p, kSettlementCost);
    settlements[v] = p;
    _log('settle', p);
    _updateLongestRoad();
  }

  void _road(int p, int e) {
    if (!roadSpots(p).contains(e)) {
      throw const GameError('Buraya yol yapılamaz.', 'You cannot build a road there.');
    }
    if (phase == 'road') {
      roads[e] = p;
      setupStep++;
      if (setupStep == 2 * playerCount) {
        turn = 0;
        phase = 'roll';
        _log('begin', 0);
      } else {
        phase = 'settle';
        turn = setupStep < playerCount ? setupStep : 2 * playerCount - 1 - setupStep;
      }
      return;
    }
    _need(piecesLeft(p, 'road') > 0 && (phase == 'main' || (phase == 'roll' && freeRoads > 0)));
    if (freeRoads > 0) {
      freeRoads--;
    } else {
      _pay(p, kRoadCost);
    }
    roads[e] = p;
    if (freeRoads > 0 && (piecesLeft(p, 'road') == 0 || roadSpots(p).isEmpty)) freeRoads = 0;
    _log('road', p);
    _updateLongestRoad();
  }

  void _roll(List<int> d) {
    if (freeRoads > 0) {
      throw const GameError('Önce bedava yollarını yerleştir.', 'Place your free roads first.');
    }
    dice = d;
    rolled = true;
    _log('roll', turn, {'d': d});
    if (d[0] + d[1] == 7) {
      discards = {
        for (var p = 0; p < playerCount; p++)
          if (handSizes[p] > 7) p: handSizes[p] ~/ 2,
      };
      phase = discards.isEmpty ? 'robber' : 'discard';
      return;
    }
    produce(d[0] + d[1]);
    phase = 'main';
  }

  /// Pays out every hex showing [number]; public so tests can call it.
  void produce(int number) {
    final due = List.generate(playerCount, (_) => List.filled(5, 0));
    for (var h = 0; h < terrain.length; h++) {
      if (numbers[h] != number || h == robber) continue;
      for (final v in _t.hexCorners[h]) {
        final o = ownerAt(v);
        if (o != null) due[o][terrain[h]] += cities.containsKey(v) ? 2 : 1;
      }
    }
    for (var r = 0; r < 5; r++) {
      final wants = [
        for (var p = 0; p < playerCount; p++)
          if (due[p][r] > 0) p,
      ];
      if (_sum([for (final d in due) d[r]]) <= bank[r]) continue;
      // Too few cards: nobody is paid, unless only one player is owed.
      for (final p in wants) {
        due[p][r] = wants.length == 1 ? bank[r] : 0;
      }
    }
    for (var p = 0; p < playerCount; p++) {
      if (_sum(due[p]) == 0) continue;
      _gain(p, due[p]);
      _log('gain', p, {'r': due[p]});
    }
  }

  void _discard(int p, List<int> r) {
    _need(phase == 'discard' && discards.containsKey(p));
    if (_sum(r) != discards[p]) {
      throw GameError('${discards[p]} kart seçmelisin.', 'Choose exactly ${discards[p]} cards.');
    }
    _pay(p, r);
    discards.remove(p);
    _log('discard', p, {'n': _sum(r)});
    if (discards.isEmpty) phase = 'robber';
  }

  void _moveRobber(int p, int hex, int? from) {
    _need(phase == 'robber');
    if (hex == robber) {
      throw const GameError('Haydut başka bir yere gitmeli.', 'The robber must move to another hex.');
    }
    final victims = robbable(p, hex);
    _need(victims.isEmpty ? from == null : victims.contains(from));
    robber = hex;
    if (from != null) {
      var k = _rng.nextInt(handSizes[from]);
      var r = 0;
      while (k >= hands[from]![r]) {
        k -= hands[from]![r];
        r++;
      }
      _handOver(from, p, [for (var i = 0; i < 5; i++) i == r ? 1 : 0]);
      _log('steal', p, {'from': from, 'secret': r});
    } else {
      _log('robber', p);
    }
    phase = rolled ? 'main' : 'roll';
  }

  void _playCard(int p, String a, Json move) {
    final kind = const {'knight': kKnight, 'roads': kRoads, 'plenty': kPlenty, 'mono': kMonopoly}[a]!;
    if (!canPlayCard(kind)) {
      throw const GameError('Bu kartı şu an oynayamazsın.', 'You cannot play that card now.');
    }
    switch (kind) {
      case kKnight:
        knights[p]++;
        phase = 'robber';
        final h = largestArmy;
        if (knights[p] >= 3 && h != p && (h == null || knights[p] > knights[h])) {
          largestArmy = p;
          _log('army', p);
        }
      case kRoads:
        if (roadSpots(p).isEmpty || piecesLeft(p, 'road') == 0) {
          throw const GameError('Yol yapacak yerin yok.', 'You have nowhere to build a road.');
        }
        freeRoads = min(2, piecesLeft(p, 'road'));
      case kPlenty:
        final r = _resources(move['r']);
        _need(_sum(r) == min(2, _sum(bank)));
        for (var i = 0; i < 5; i++) {
          if (r[i] > bank[i]) {
            throw const GameError('Bankada o kadar kaynak yok.', 'The bank is short of that resource.');
          }
        }
        _gain(p, r);
      case kMonopoly:
        final t = _index(move['t'], 5);
        var total = 0;
        for (var o = 0; o < playerCount; o++) {
          if (o == p) continue;
          final n = hands[o]![t];
          total += n;
          _handOver(o, p, [for (var i = 0; i < 5; i++) i == t ? n : 0]);
        }
        _log('mono', p, {'t': t, 'n': total});
    }
    offer = null;
    cards[p]![kind]--;
    cardSizes[p]--;
    cardPlayed = true;
    if (kind != kMonopoly) _log('card', p, {'c': kind});
  }

  void _bankTrade(int p, int give, int get) {
    _need(phase == 'main' && give != get);
    final rate = bankRate(p, give);
    if (hands[p]![give] < rate) {
      throw const GameError('Yeterli kaynağın yok.', 'You do not have enough resources.');
    }
    if (bank[get] == 0) {
      throw const GameError('Bankada o kaynaktan kalmadı.', 'The bank has none of that resource.');
    }
    final r = List.filled(5, 0);
    r[give] = -rate;
    r[get] = 1;
    _gain(p, r);
    _log('bank', p, {'give': give, 'n': rate, 'get': get});
  }

  void _makeOffer(int p, List<int> give, List<int> get) {
    _need(phase == 'main' && _sum(give) > 0 && _sum(get) > 0);
    for (var i = 0; i < 5; i++) {
      if (give[i] > 0 && get[i] > 0) {
        throw const GameError(
          'Aynı kaynağı hem verip hem alamazsın.',
          'You cannot give and get the same resource.',
        );
      }
    }
    if (!canPay(p, give)) {
      throw const GameError('Yeterli kaynağın yok.', 'You do not have enough resources.');
    }
    offer = TradeOffer(give, get, {});
  }

  void _answer(int p, bool ok) {
    final o = offer;
    if (o == null || p == turn) {
      throw const GameError('Bu teklif artık geçerli değil.', 'That offer is no longer open.');
    }
    if (ok && !canPay(p, o.get)) {
      throw const GameError('Yeterli kaynağın yok.', 'You do not have enough resources.');
    }
    o.answers[p] = ok;
  }

  void _acceptOffer(int p, int with_) {
    final o = offer;
    _need(o != null && o.answers[with_] == true);
    if (!canPay(p, o!.give) || !canPay(with_, o.get)) {
      offer = null;
      throw const GameError('Kaynaklar artık yetmiyor.', 'The cards are no longer there.');
    }
    _handOver(p, with_, o.give);
    _handOver(with_, p, o.get);
    offer = null;
    _log('trade', p, {'with': with_, 'give': o.give, 'get': o.get});
  }

  void _endTurn() {
    offer = null;
    freeRoads = 0;
    cardPlayed = false;
    rolled = false;
    dice = null;
    fresh = List.filled(5, 0);
    turn = (turn + 1) % playerCount;
    phase = 'roll';
  }

  @override
  Json view(int viewer) {
    bool shown(int p) => p == viewer || over;
    Json strings(Map<int, int> m) => m.map((k, v) => MapEntry('$k', v));
    return {
      'n': playerCount,
      'terrain': terrain,
      'numbers': numbers,
      'harbors': strings(harbors),
      'robber': robber,
      'settlements': strings(settlements),
      'cities': strings(cities),
      'roads': strings(roads),
      'bank': bank,
      'hands': [for (var p = 0; p < playerCount; p++) shown(p) ? hands[p] : null],
      'cards': [for (var p = 0; p < playerCount; p++) shown(p) ? cards[p] : null],
      'handSizes': handSizes,
      'cardSizes': cardSizes,
      'knights': knights,
      'fresh': viewer == turn ? fresh : List.filled(5, 0),
      'deck': deckSize,
      'turn': turn,
      'phase': phase,
      'setup': setupStep,
      'lastS': lastSettlement,
      'dice': dice,
      'rolled': rolled,
      'played': cardPlayed,
      'free': freeRoads,
      'discards': strings(discards),
      'offer': offer?.toJson(),
      'road': longestRoad,
      'army': largestArmy,
      'winner': _winner,
      'over': over,
      'log': [
        for (final e in log)
          e.containsKey('secret') && viewer != e['p'] && viewer != e['from'] ? ({...e}..remove('secret')) : e,
      ],
    };
  }
}

class TradeOffer {
  TradeOffer(this.give, this.get, this.answers);
  factory TradeOffer.fromJson(Json j) => TradeOffer(
    List<int>.from(j['give'] as List),
    List<int>.from(j['get'] as List),
    (j['answers'] as Map).map((k, v) => MapEntry(int.parse(k as String), v as bool)),
  );

  final List<int> give;
  final List<int> get;
  final Map<int, bool> answers;

  Json toJson() => {'give': give, 'get': get, 'answers': answers.map((k, v) => MapEntry('$k', v))};
}
