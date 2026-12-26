import 'dart:math';

import 'game.dart';
import 'land.dart';

/// Plays the property game with rules of thumb.
class LandBot {
  LandBot(this.g, this.me, this.level, this.rng);
  final LandGame g;
  final int me;
  final int level;
  final Random rng;

  /// Money kept back. Simulations show that building boldly wins this game,
  /// so careful bots are the weaker ones.
  int get _cushion => const [320, 110, 20][level];

  /// What a property is worth to player [p].
  double _value(int sq, int p) {
    final s = kSquares[sq];
    final group = LandGame.groupOf(sq);
    final mine = group.where((x) => x != sq && g.owner[x] == p).length;
    final foreign = group.where((x) => x != sq && g.owner[x] != null && g.owner[x] != p).length;
    var v = s.price * 1.0;
    if (s.kind == SquareKind.station) return v * (1 + .25 * mine);
    if (s.kind == SquareKind.utility) return v * (mine == 1 ? 1.2 : .8);
    if (mine == group.length - 1) {
      v *= 2.1; // completes the set
    } else if (foreign == 0) {
      v *= 1 + .25 * mine;
    } else {
      v *= .85;
    }
    // Keep others from completing theirs.
    for (final o in {for (final x in group) g.owner[x]}) {
      if (o != null && o != p && group.where((x) => x != sq).every((x) => g.owner[x] == o)) {
        v = max(v, s.price * 1.5);
      }
    }
    return v;
  }

  Json move() {
    if (g.phase == 'pick') {
      final free = [
        for (var i = 0; i < kPieces; i++)
          if (!g.piece.contains(i)) i,
      ];
      return {'a': 'piece', 'i': free[rng.nextInt(free.length)]};
    }
    if (g.debts.isNotEmpty) return _raise(g.debts.first.amount);
    final offer = g.offer;
    if (offer != null) return {'a': 'answer', 'ok': _likes(offer)};
    if (g.phase == 'auction') return _bid();
    if (g.phase == 'buy') {
      final sq = g.pos[me], price = kSquares[sq].price;
      if (level == 0 && rng.nextInt(100) < 65) return {'a': 'skip'};
      final keep = _value(sq, me) > price * 1.4 ? 0 : const [120, 40, 0][level];
      return {'a': g.cash[me] - price >= keep ? 'buy' : 'skip'};
    }
    if (g.phase == 'roll' && g.jail[me] > 0) {
      // Late in the game jail is a safe place.
      final danger = [
        for (var i = 0; i < kBoardSize; i++)
          if (g.owner[i] != null && g.owner[i] != me && g.rent(i) >= 250) i,
      ].length;
      if (danger < 3 || level == 0) {
        if (g.keys[me] > 0) return {'a': 'key'};
        if (g.cash[me] > 300 + _cushion) return {'a': 'bail'};
      }
      return {'a': 'roll'};
    }
    return _develop() ?? _propose() ?? {'a': g.phase == 'roll' ? 'roll' : 'end'};
  }

  Json? _develop() {
    if (level == 0 && rng.nextInt(100) < 75) return null;
    final build = [
      for (final s in g.owned(me))
        if (g.canBuild(me, s) && g.cash[me] - kHouseCost[kSquares[s].group] >= _cushion) s,
    ];
    if (build.isNotEmpty) {
      double gain(int s) {
        final l = g.level[s] ?? 0;
        return (g.rentAt(s, l + 1) - g.rentAt(s, l)) / kHouseCost[kSquares[s].group];
      }

      build.sort((a, b) => gain(b).compareTo(gain(a)));
      return {'a': 'build', 's': build.first};
    }
    for (final s in g.owned(me)) {
      if (g.pledged.contains(s) && g.cash[me] - LandGame.redeemCost(s) > _cushion * 2 + 100) {
        return {'a': 'redeem', 's': s};
      }
    }
    return null;
  }

  Json _bid() {
    final a = g.auction!;
    final limit = min(_value(a.square, me) * const [.3, .95, 1.1][level], (g.cash[me] - _cushion ~/ 2) * 1.0);
    final step = a.bid < 100 ? 10 : 20;
    if (a.leader == me || a.bid + step > limit) return {'a': 'fold'};
    return {'a': 'bid', 'n': a.bid + step};
  }

  /// Gets money together in the least painful order.
  Json _raise(int amount) {
    if (g.reserves(me) < amount) return {'a': 'quit'};
    final own = g.owned(me);
    final pledge = [
      for (final s in own)
        if (g.canPledge(me, s)) s,
    ]..sort((a, b) => _value(a, me).compareTo(_value(b, me)));
    final spare = pledge.where((s) => !g.hasGroup(me, s));
    if (spare.isNotEmpty) return {'a': 'pledge', 's': spare.first};
    final houses = [
      for (final s in own)
        if (g.canSellHouse(me, s)) s,
    ];
    if (houses.isNotEmpty) return {'a': 'sell', 's': houses.first};
    return pledge.isEmpty ? {'a': 'quit'} : {'a': 'pledge', 's': pledge.first};
  }

  /// How much better off [p] would be after swapping [gain] for [loss].
  double _balance(int p, List<int> gain, List<int> loss) {
    double sum(List<int> l) => l.fold(0.0, (a, s) => a + _value(s, p) * (g.pledged.contains(s) ? .6 : 1));
    return sum(gain) - sum(loss);
  }

  static bool _completes(LandGame g, int p, List<int> gain) => gain.any((s) =>
      kSquares[s].kind == SquareKind.street &&
      LandGame.groupOf(s).every((x) => g.owner[x] == p || gain.contains(x)));

  bool _likes(LandOffer o) {
    var x = _balance(me, o.give, o.get) + o.cash;
    // A full set for somebody else has to be paid for, or matched.
    if (_completes(g, o.from, o.get) && !_completes(g, me, o.give)) {
      x -= o.get.fold(0, (a, s) => a + kSquares[s].price) * const [.1, .7, 1.2][level];
    }
    return x > const [-60, 15, 30][level];
  }

  /// Tries to complete a set, by a swap if possible and with money otherwise.
  Json? _propose() {
    if (level == 0 || g.offersMade > 0 || rng.nextInt(100) >= 45) return null;
    for (final s in g.owned(me)) {
      if (kSquares[s].kind != SquareKind.street) continue;
      final missing = LandGame.groupOf(s).where((x) => g.owner[x] != me).toList();
      if (missing.length != 1) continue;
      final want = missing.single, o = g.owner[want];
      if (o == null || !g.canTrade(o, want)) continue;
      // Do not keep asking somebody who has just said no.
      if (g.log.any((e) => e['k'] == 'refuse' && e['p'] == o && e['to'] == me)) continue;
      // Something of mine that helps them.
      final swaps = [
        for (final x in g.owned(me))
          if (g.canTrade(me, x) &&
              kSquares[x].group != kSquares[s].group &&
              LandGame.groupOf(x).any((y) => g.owner[y] == o) &&
              // Never hand the other side a full set.
              !LandGame.groupOf(x).every((y) => y == x || g.owner[y] == o))
            x,
      ]..sort((a, b) => _value(b, o).compareTo(_value(a, o)));
      final spare = g.cash[me] - _cushion;
      if (swaps.isNotEmpty) {
        final x = swaps.first;
        final fair = (_value(want, o) - _value(x, o) + 40).round();
        final cash = max(0, min(fair, spare));
        if (_balance(me, [want], [x]) > cash) {
          return {
            'a': 'offer',
            'to': o,
            'give': [x],
            'get': [want],
            'cash': cash
          };
        }
      }
      final price = (kSquares[want].price * 1.6).round();
      if (spare >= price) {
        return {
          'a': 'offer',
          'to': o,
          'give': <int>[],
          'get': [want],
          'cash': price
        };
      }
    }
    return null;
  }
}
