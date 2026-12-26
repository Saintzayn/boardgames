import 'dart:math';

import 'catan.dart';
import 'checkers.dart';
import 'chess.dart';
import 'game.dart';
import 'land.dart';
import 'land_bot.dart';
import 'vault.dart';
import 'vault_bot.dart';

/// Difficulty levels: 0 easy, 1 medium, 2 hard.
const int kBotLevels = 3;

/// What a bot is told: exactly what a player in that seat would see, plus how
/// often each position has occurred so that it does not repeat moves blindly.
Json botView(Game g, int seat) => {...g.view(seat), if (g is DuelRules) 'seen': g.seen};

/// Picks a move for [seat]. Hard bots search for at most [budget].
Json botMove(String game, Json view, int seat, int level, Duration budget, [Random? random]) {
  final rng = random ?? Random();
  return switch (game) {
    'chess' => _ChessBot(view, level, budget, rng).move(seat),
    'checkers' => _CheckersBot(view, level, budget, rng).move(seat),
    'land' => LandBot(LandGame.fromJson(view), seat, level, rng).move(),
    'vault' => VaultBot(VaultGame.fromJson(view), seat, level, rng).move(),
    _ => _ColonyBot(CatanGame.fromJson(view), seat, level, rng).move(),
  };
}

class _OutOfTime implements Exception {}

const int _mate = 100000;

/// Alpha-beta search shared by chess and checkers.
abstract class _DuelBot<M> {
  _DuelBot(Json view, this.level, this.budget, this.rng)
      : seen = (view['seen'] as Map? ?? const {}).cast<String, int>();

  final int level;
  final Duration budget;
  final Random rng;
  final Map<String, int> seen;
  final Stopwatch _clock = Stopwatch()..start();
  int _nodes = 0;
  bool _timed = false;

  DuelRules get game;
  List<M> moves();

  /// Plays [m], calls [then], and restores the position. Null when illegal.
  T? within<T>(M m, T Function() then);
  int search(int depth, int alpha, int beta, int ply);
  String key();
  Json encode(M m);

  void tick() {
    if (_timed && (++_nodes & 255) == 0 && _clock.elapsed > budget) throw _OutOfTime();
  }

  Json move(int seat) {
    final legal = moves().where((m) => within(m, () => true) ?? false).toList()..shuffle(rng);
    if (game.drawOfferBy == 1 - seat) {
      // Judge the position from the bot's side.
      var score = search(1, -_mate * 2, _mate * 2, 0);
      if (game.turn != seat) score = -score;
      return {'a': score < -60 ? 'draw' : 'nodraw'};
    }
    if (level == 0 && rng.nextInt(100) < 30) return encode(legal.first);
    final noise = const [90, 25, 0][level];
    var best = legal.first;
    var order = legal;
    final deepest = const [1, 2, 30][level];
    _timed = level == 2;
    try {
      for (var depth = 1; depth <= deepest; depth++) {
        final scored = <(int, M)>[];
        var alpha = -_mate * 2;
        for (final m in order) {
          final v = within(m, () {
            final times = seen[key()] ?? 0;
            if (times >= 2) return 0;
            final x = -search(depth - 1, -_mate * 2, noise > 0 ? _mate * 2 : -alpha, 1);
            // Prefer something new over going back and forth when ahead.
            return times == 1 && x > 0 ? x ~/ 2 : x;
          })!;
          scored.add((v + (noise > 0 ? rng.nextInt(noise * 2) - noise : 0), m));
          // A move that only ties was cut off early: its real value is lower.
          if (noise == 0 && v <= alpha) scored.last = (-_mate * 3 + v, m);
          alpha = max(alpha, v);
        }
        scored.sort((a, b) => b.$1.compareTo(a.$1));
        order = [for (final s in scored) s.$2];
        best = order.first;
        if (scored.first.$1 > _mate - 200 || order.length == 1) break;
      }
    } on _OutOfTime {
      // Keep the best move of the last finished depth.
    }
    return encode(best);
  }
}

class _ChessBot extends _DuelBot<ChessMove> {
  _ChessBot(super.view, super.level, super.budget, super.rng) : g = ChessGame.fromJson(view);
  final ChessGame g;

  static const _worth = [0, 100, 320, 330, 500, 900, 0];

  @override
  DuelRules get game => g;
  @override
  String key() => g.positionKey();
  @override
  Json encode(ChessMove m) => {'f': m.from, 't': m.to, 'p': m.promo};

  int _gain(ChessMove m) {
    final victim = g.board[m.to].abs();
    return (victim == 0 ? 0 : 10 * _worth[victim] - _worth[g.board[m.from].abs()] + 1000) +
        _worth[m.promo] * 10;
  }

  @override
  List<ChessMove> moves() {
    final l = g.pseudoMoves();
    final gain = {for (final m in l) m: _gain(m)};
    return l..sort((a, b) => gain[b]!.compareTo(gain[a]!));
  }

  @override
  T? within<T>(ChessMove m, T Function() then) {
    final (b, c, e, h) = (g.board, g.castling, g.ep, g.halfmoves);
    g.board = List.of(b);
    g.play(m);
    try {
      return g.inCheck(1 - g.turn) ? null : then();
    } finally {
      g
        ..board = b
        ..castling = c
        ..ep = e
        ..halfmoves = h
        ..turn = 1 - g.turn;
    }
  }

  @override
  int search(int depth, int alpha, int beta, int ply) {
    tick();
    final check = g.inCheck(g.turn);
    if (depth <= 0 && !check) return _quiet(alpha, beta, 0);
    if (ply > 0 && g.halfmoves >= 100) return 0;
    var any = false;
    for (final m in moves()) {
      final v = within(m, () => -search(depth - 1, -beta, -alpha, ply + 1));
      if (v == null) continue;
      any = true;
      if (v >= beta) return v;
      alpha = max(alpha, v);
      if (depth <= 0 && ply > 12) break;
    }
    if (!any) return check ? ply - _mate : 0;
    return alpha;
  }

  /// Plays out captures so that the bot does not stop in mid-exchange.
  int _quiet(int alpha, int beta, int deep) {
    tick();
    final stand = _evaluate();
    if (stand >= beta || deep > 6) return stand;
    alpha = max(alpha, stand);
    for (final m in moves()) {
      if (g.board[m.to] == 0 && m.promo != 5) break; // sorted: captures come first
      final v = within(m, () => -_quiet(-beta, -alpha, deep + 1));
      if (v == null) continue;
      if (v >= beta) return v;
      alpha = max(alpha, v);
    }
    return alpha;
  }

  int _evaluate() {
    var score = 0, pieces = 0;
    final force = [0, 0];
    final kings = [0, 0];
    for (var i = 0; i < 64; i++) {
      final x = g.board[i];
      if (x == 0) continue;
      final p = x.abs(), side = x > 0 ? 0 : 1;
      final row = side == 0 ? 7 - i ~/ 8 : i ~/ 8, col = i % 8; // 0 is the own back row
      final cc = min(col, 7 - col), cr = min(row, 7 - row);
      if (p == 6) {
        kings[side] = i;
        continue;
      }
      if (p != 1) pieces += _worth[p];
      force[side] += _worth[p];
      final place = switch (p) {
        1 => row * 5 + (row > 4 ? (row - 4) * 20 : 0) + (row >= 2 ? cc * 4 : 0),
        2 => (cc + cr) * 9 - 22,
        3 => (cc + cr) * 5 - 6,
        4 => row == 6 ? 20 : cc * 2,
        _ => cc + cr,
      };
      score += (side == 0 ? 1 : -1) * (_worth[p] + place);
    }
    for (var side = 0; side < 2; side++) {
      final k = kings[side];
      final row = side == 0 ? 7 - k ~/ 8 : k ~/ 8, col = k % 8;
      final cc = min(col, 7 - col), cr = min(row, 7 - row);
      final v = pieces > 2600 ? -row * 14 - (col > 2 && col < 6 ? 22 : 0) : (cc + cr) * 8;
      score += side == 0 ? v : -v;
    }
    // With a won ending, drive the enemy king to the edge and come closer.
    final lead = force[0] - force[1];
    if (pieces <= 1400 && lead.abs() >= 400) {
      final loser = kings[lead > 0 ? 1 : 0], hunter = kings[lead > 0 ? 0 : 1];
      final edge = 6 - min<int>(loser % 8, 7 - loser % 8) - min<int>(loser ~/ 8, 7 - loser ~/ 8);
      final gap = (loser % 8 - hunter % 8).abs() + (loser ~/ 8 - hunter ~/ 8).abs();
      score += (lead > 0 ? 1 : -1) * (edge * 14 + (14 - gap) * 6);
    }
    return g.turn == 0 ? score : -score;
  }
}

class _CheckersBot extends _DuelBot<List<int>> {
  _CheckersBot(super.view, super.level, super.budget, super.rng) : g = CheckersGame.fromJson(view);
  final CheckersGame g;

  @override
  DuelRules get game => g;
  @override
  String key() => g.positionKey();
  @override
  Json encode(List<int> m) => {'path': m};
  @override
  List<List<int>> moves() => g.legalMoves();

  @override
  T? within<T>(List<int> m, T Function() then) {
    final b = g.board;
    g
      ..board = CheckersGame.after(b, m)
      ..turn = 1 - g.turn;
    try {
      return then();
    } finally {
      g
        ..board = b
        ..turn = 1 - g.turn;
    }
  }

  @override
  int search(int depth, int alpha, int beta, int ply) {
    tick();
    final l = moves();
    if (l.isEmpty) return ply - _mate;
    // Never stop while pieces are hanging.
    final taking = CheckersGame.victimBetween(l[0][0], l[0][1]) != null;
    if (depth <= 0 && !taking) return _evaluate();
    for (final m in l) {
      final v = within(m, () => -search(depth - 1, -beta, -alpha, ply + 1))!;
      if (v >= beta) return v;
      alpha = max(alpha, v);
    }
    return alpha;
  }

  int _evaluate() {
    var score = 0, total = 0;
    final kings = [<int>[], <int>[]];
    final men = [0, 0];
    for (var i = 0; i < 64; i++) {
      final x = g.board[i];
      if (x == 0) continue;
      final side = x > 0 ? 0 : 1;
      final row = side == 0 ? 7 - i ~/ 8 : i ~/ 8, col = i % 8;
      total++;
      men[side]++;
      int v;
      if (x.abs() == 2) {
        kings[side].add(i);
        v = 165 + min(col, 7 - col) * 3 + min(row, 7 - row) * 3;
      } else {
        v = 100 + row * 4 + (row == 0 ? 12 : 0) + (col > 1 && col < 6 ? 3 : 0);
      }
      score += side == 0 ? v : -v;
    }
    // Trading pieces helps the side that is ahead; kings must go and hunt.
    score += (men[0] - men[1]) * (24 - total);
    final ahead = score > 0 ? 0 : 1;
    if (total <= 8 && score.abs() > 80 && kings[ahead].isNotEmpty) {
      var gap = 0;
      for (final k in kings[ahead]) {
        for (var i = 0; i < 64; i++) {
          if (g.board[i] * (ahead == 0 ? 1 : -1) < 0) {
            gap += max((k ~/ 8 - i ~/ 8).abs(), (k % 8 - i % 8).abs());
          }
        }
      }
      score += (ahead == 0 ? -1 : 1) * min(gap, 60);
    }
    return g.turn == 0 ? score : -score;
  }
}

/// Plays colony with rules of thumb, seeing only its own cards.
class _ColonyBot {
  _ColonyBot(this.g, this.me, this.level, this.rng);
  final CatanGame g;
  final int me;
  final int level;
  final Random rng;

  static const _weight = [1.0, 1.0, .8, 1.15, 1.1];

  Topology get _t => g.island;
  List<int> get _hand => g.hands[me]!;
  static int _sum(List<int> l) => l.fold(0, (a, b) => a + b);

  int _pips(int hex) => g.numbers[hex] == 0 ? 0 : 6 - (7 - g.numbers[hex]).abs();

  List<double> _income() {
    final out = List.filled(5, 0.0);
    for (var h = 0; h < g.terrain.length; h++) {
      if (g.terrain[h] == 5) continue;
      for (final v in _t.hexCorners[h]) {
        if (g.settlements[v] == me) out[g.terrain[h]] += _pips(h);
        if (g.cities[v] == me) out[g.terrain[h]] += 2 * _pips(h);
      }
    }
    return out;
  }

  double _spot(int v, List<double> income) {
    var x = 0.0;
    final fresh = <int>{};
    for (final h in _t.cornerHexes[v]) {
      final r = g.terrain[h];
      if (r == 5) continue;
      x += _pips(h) * _weight[r];
      if (income[r] == 0 && fresh.add(r)) x += 2.2;
    }
    for (final e in _t.cornerEdges[v]) {
      final k = g.harbors[e];
      if (k != null) x += k == 5 ? 1.5 : .5 + income[k] * .35;
    }
    return x;
  }

  bool _free(int v) => g.ownerAt(v) == null && _t.neighbours(v).every((n) => g.ownerAt(n) == null);

  /// Best first; weaker bots pick further down the list.
  T _choose<T>(List<T> options, double Function(T) value) {
    final l = [for (final o in options) (value(o), o)]..sort((a, b) => b.$1.compareTo(a.$1));
    return l[rng.nextInt(min(l.length, const [10, 3, 1][level]))].$2;
  }

  /// How promising it is to build a road on [e]; 0 when it leads nowhere.
  double _roadValue(int e, List<double> income) {
    var best = 0.0;
    for (final v in _t.edges[e]) {
      if (g.ownerAt(v) != null && g.ownerAt(v) != me) continue;
      if (_t.cornerEdges[v].any((x) => g.roads[x] == me)) continue;
      if (_free(v)) best = max(best, _spot(v, income));
      for (final next in _t.cornerEdges[v]) {
        final w = _t.other(next, v);
        if (g.roads[next] == null && _free(w)) best = max(best, _spot(w, income) * .6);
      }
    }
    return best;
  }

  Json move() {
    final offer = g.offer;
    if (offer != null && g.turn != me) return {'a': 'answer', 'ok': _likes(offer)};
    final income = _income();
    switch (g.phase) {
      case 'settle':
        return {'a': 'settle', 'v': _choose(g.settlementSpots(me), (v) => _spot(v, income))};
      case 'road':
        return {'a': 'road', 'e': _choose(g.roadSpots(me), (e) => _roadValue(e, income))};
      case 'discard':
        return {'a': 'discard', 'r': _discard()};
      case 'robber':
        return _robber();
    }
    if (g.freeRoads > 0) {
      return {'a': 'road', 'e': _choose(g.roadSpots(me), (e) => _roadValue(e, income))};
    }
    if (g.phase == 'roll') {
      final blocked = _t.hexCorners[g.robber].any((v) => g.ownerAt(v) == me);
      if (level > 0 && blocked && g.canPlayCard(kKnight)) return {'a': 'knight'};
      return {'a': 'roll'};
    }
    return _main(income);
  }

  // ---- The main phase ----

  /// What to save up for: (cost, missing cards), cheapest goal first.
  (List<int>, List<int>)? _goal(List<double> income) {
    final options = <(double, List<int>)>[];
    void add(double bias, List<int> cost) => options.add((bias, cost));
    if (g.piecesLeft(me, 'city') > 0 && g.citySpots(me).isNotEmpty) add(0, kCityCost);
    final spots = g.piecesLeft(me, 'settle') > 0 && g.settlementSpots(me).isNotEmpty;
    if (spots) add(-1, kSettlementCost);
    if (!spots && _road(income) != null) add(-.2, kRoadCost);
    if (g.deckSize > 0) add(1.2, kCardCost);
    if (options.isEmpty) return null;
    double score((double, List<int>) o) => o.$1 + _sum(_missing(o.$2, _hand));
    options.sort((a, b) => score(a).compareTo(score(b)));
    return (options.first.$2, _missing(options.first.$2, _hand));
  }

  static List<int> _missing(List<int> cost, List<int> hand) => [
        for (var i = 0; i < 5; i++) max(0, cost[i] - hand[i]),
      ];

  int? _road(List<double> income) {
    if (g.piecesLeft(me, 'road') == 0) return null;
    final l = [
      for (final e in g.roadSpots(me))
        if (_roadValue(e, income) > 0) e,
    ];
    return l.isEmpty ? null : _choose<int>(l, (e) => _roadValue(e, income));
  }

  Json _main(List<double> income) {
    if (level == 0 && rng.nextInt(100) < 25) return {'a': 'end'};
    if (g.canPlayCard(kKnight) && (level > 0 || rng.nextBool())) return {'a': 'knight'};
    if (g.canPay(me, kCityCost) && g.piecesLeft(me, 'city') > 0 && g.citySpots(me).isNotEmpty) {
      double worth(int v) => _t.cornerHexes[v].fold(0.0, (a, h) => a + _pips(h));
      return {'a': 'city', 'v': _choose(g.citySpots(me), worth)};
    }
    final spots = g.piecesLeft(me, 'settle') > 0 ? g.settlementSpots(me) : const <int>[];
    if (g.canPay(me, kSettlementCost) && spots.isNotEmpty) {
      return {'a': 'settle', 'v': _choose(spots, (v) => _spot(v, income))};
    }
    final road = spots.isEmpty ? _road(income) : null;
    if (road != null) {
      if (g.canPlayCard(kRoads)) return {'a': 'roads'};
      if (g.canPay(me, kRoadCost)) return {'a': 'road', 'e': road};
    }
    final goal = _goal(income);
    if (goal != null) {
      final (cost, missing) = goal;
      final need = _sum(missing);
      if (need > 0) {
        if (g.canPlayCard(kPlenty) && _sum(g.bank) > 1) {
          final r = List.of(missing);
          for (var i = 0; _sum(r) > 2; i = (i + 1) % 5) {
            if (r[i] > 0) r[i]--;
          }
          for (var i = 4; _sum(r) < 2; i = (i + 4) % 5) {
            if (g.bank[i] > r[i]) r[i]++;
          }
          if ([for (var i = 0; i < 5; i++) r[i] <= g.bank[i]].every((x) => x)) return {'a': 'plenty', 'r': r};
        }
        final wanted = missing.indexWhere((x) => x > 0);
        final others = _sum(g.handSizes) - g.handSizes[me];
        if (g.canPlayCard(kMonopoly) && others >= 7) return {'a': 'mono', 't': wanted};
        if (level > 0 || rng.nextBool()) {
          for (var r = 0; r < 5; r++) {
            final rate = g.bankRate(me, r);
            if (_hand[r] - cost[r] < rate) continue;
            for (var w = 0; w < 5; w++) {
              if (missing[w] > 0 && g.bank[w] > 0) return {'a': 'bank', 'give': r, 'get': w};
            }
          }
        }
      }
    }
    final full = _sum(_hand) > 7;
    if (g.deckSize > 0 && g.canPay(me, kCardCost) && (full || goal?.$1 == kCardCost)) return {'a': 'buy'};
    if (full && g.canPay(me, kRoadCost) && g.piecesLeft(me, 'road') > 4 && g.roadSpots(me).isNotEmpty) {
      return {'a': 'road', 'e': _choose(g.roadSpots(me), (e) => _roadValue(e, income))};
    }
    return {'a': 'end'};
  }

  bool _likes(TradeOffer o) {
    if (!g.canPay(me, o.get)) return false;
    if (level > 0 && g.publicPoints(g.turn) >= const [10, 9, 8][level]) return false;
    final goal = _goal(_income());
    if (goal == null) return _sum(o.give) > _sum(o.get);
    final later = [for (var i = 0; i < 5; i++) _hand[i] - o.get[i] + o.give[i]];
    final before = _sum(goal.$2), after = _sum(_missing(goal.$1, later));
    return after < before || (after == before && _sum(o.give) > _sum(o.get));
  }

  List<int> _discard() {
    final keep = level == 0 ? List.filled(5, 0) : (_goal(_income())?.$1 ?? List.filled(5, 0));
    final left = List.of(_hand);
    final out = List.filled(5, 0);
    for (var n = g.discards[me]!; n > 0; n--) {
      var pick = 0;
      for (var r = 1; r < 5; r++) {
        final better = left[r] - keep[r] > left[pick] - keep[pick];
        if (left[pick] == 0 || (left[r] > 0 && better)) pick = r;
      }
      left[pick]--;
      out[pick]++;
    }
    return out;
  }

  Json _robber() {
    double worth(int h) {
      var x = 0.0;
      for (final v in _t.hexCorners[h]) {
        final o = g.ownerAt(v);
        if (o == null) continue;
        final weight = _pips(h) * (g.cities.containsKey(v) ? 2 : 1);
        x += o == me ? -weight * 3 : weight * (1 + g.publicPoints(o) * .25);
      }
      return x + (g.robbable(me, h).isEmpty ? 0 : 1);
    }

    final hex = _choose([
      for (var h = 0; h < g.terrain.length; h++)
        if (h != g.robber) h,
    ], worth);
    final victims = g.robbable(me, hex);
    return {
      'a': 'robber',
      'h': hex,
      'from': victims.isEmpty ? null : _choose(victims, (p) => g.publicPoints(p) * 2.0 + g.handSizes[p]),
    };
  }
}
