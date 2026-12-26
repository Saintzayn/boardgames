import 'dart:math';

import 'game.dart';
import 'vault.dart';

/// Plays the Dark Vault with rules of thumb.
class VaultBot {
  VaultBot(this.g, this.me, this.level, this.rng);
  final VaultGame g;
  final int me;
  final int level;
  final Random rng;

  List<int> get hand => g.hands[me];
  Iterable<int> _have(String kind) => hand.where((i) => kLoot[i].kind == kind);

  Json move() {
    if (g.phase == 'hero') {
      final free = [
        for (var h = 0; h < kHeroes; h++)
          if (!g.hero.contains(h)) h,
      ];
      return {'a': 'hero', 'i': free[rng.nextInt(free.length)]};
    }
    final f = g.fight;
    if (f != null) {
      if (f.asking == me) return {'a': 'answer', 'ok': _helps(f)};
      return me == g.turn ? _fight(f) : _meddle(f);
    }
    return _manage() ??
        switch (g.phase) {
          'door' => _door(),
          'after' => _expected(1.5) > 2 && (level > 0 || rng.nextBool()) ? {'a': 'again'} : {'a': 'search'},
          _ => {'a': 'end'},
        };
  }

  // ---- Own turn ----

  /// How far ahead of a monster of this danger we expect to be.
  double _expected(double danger) => g.power(me) + 3.5 - (danger * 5 - 1.5);

  /// How much better wearing [card] would make us.
  int _gain(int card) {
    final c = kLoot[card];
    final worn = [
      for (final i in g.gear[me])
        if (kLoot[i].slot == c.slot) kLoot[i],
    ];
    int worth(LootCard x) => x.power * 2 + x.flee;
    if (c.slot != 'hand') return worth(c) - worn.fold(0, (n, x) => n + worth(x));
    worn.sort((a, b) => a.power - b.power);
    var used = worn.fold(0, (n, x) => n + x.hands), lost = 0;
    while (used + c.hands > 2) {
      used -= worn.first.hands;
      lost += worth(worn.removeAt(0));
    }
    return worth(c) - lost;
  }

  Json? _manage() {
    // Beginners overlook what they hold every now and then.
    if (level == 0 && rng.nextInt(5) < 3) {
      if (g.phase == 'main' && hand.length > kHandLimit)
        return {'a': 'sell', 'c': hand[rng.nextInt(hand.length)]};
      return null;
    }
    final gear = _have('gear').toList()..sort((a, b) => _gain(b) - _gain(a));
    if (gear.isNotEmpty && _gain(gear.first) > 0) return {'a': 'wear', 'c': gear.first};
    if (g.level[me] < kTopLevel) {
      if (_have('level').isNotEmpty) return {'a': 'use', 'c': _have('level').first};
      if (g.gold[me] >= kTrainCost && (level > 0 || rng.nextInt(3) == 0)) return {'a': 'train'};
    }
    final hurt = kHearts - g.hearts[me];
    if (hurt >= 2 && _have('heal').isNotEmpty) return {'a': 'use', 'c': _have('heal').first};
    if (hurt >= (level == 0 ? 1 : 2) && g.gold[me] >= kHealCost) return {'a': 'cure'};
    // Curses go to whoever is closest to winning.
    if (level > 0 || rng.nextInt(4) == 0) {
      final rivals = [
        for (var p = 0; p < g.playerCount; p++)
          if (p != me) p,
      ]..sort((a, b) => _threat(b) - _threat(a));
      final to = rivals.first;
      if (level < 2 || g.level[to] >= 4) {
        for (final i in hand) {
          final ok = switch (kLoot[i].kind) {
            'wound' => true,
            'decay' => g.gear[to].isNotEmpty,
            'doom' => g.level[to] > 1,
            _ => false,
          };
          if (ok) return {'a': 'use', 'c': i, 'to': to};
        }
      }
    }
    // Old gear is only good for its gold.
    if (gear.isNotEmpty) return {'a': 'sell', 'c': gear.last};
    if (g.phase == 'main' && hand.length > kHandLimit) {
      final by = [...hand]..sort((a, b) => _keep(a) - _keep(b));
      return {'a': 'sell', 'c': by.first};
    }
    return null;
  }

  int _threat(int p) => g.level[p] * 10 + g.power(p);
  int _keep(int i) => switch (kLoot[i].kind) {
        'level' => 9,
        'brew' => 3 + kLoot[i].power,
        'heal' => 5,
        'smoke' => 4,
        _ => 3 + kLoot[i].power ~/ 3,
      };

  Json _door() {
    if (g.level[me] >= kTopLevel) {
      final brews = _have('brew').fold(0, (n, i) => n + kLoot[i].power + (g.hero[me] == 1 ? 2 : 0));
      final gap = g.monsterPower(g.guardian) - g.power(me);
      if (gap < brews + const [2, 4, 2][level] || g.round > 22) return {'a': 'guardian'};
    }
    if (level == 0) return {'a': 'door', 'i': rng.nextInt(2)};
    double worth(int i) {
      if (g.doors.isNotEmpty) {
        final d = kDoors[g.doors[i]];
        if (d.kind == DoorKind.trap) return -5;
        if (d.kind == DoorKind.room) return 1.5;
        return _odds(g.power(me) + 3.5 - d.power, d.danger, d.loot);
      }
      final danger = g.hints[i];
      if (danger == 0) return .2;
      return _odds(_expected(danger * 1.0), danger, danger);
    }

    return {'a': 'door', 'i': worth(0) >= worth(1) ? 0 : 1};
  }

  /// Reward when the lead is good enough, trouble when it is not.
  double _odds(double lead, int danger, int loot) =>
      lead > 0 ? 2.0 + loot + (danger == 3 ? 2 : 0) + min(lead, 2) : lead * .8;

  // ---- Fights ----

  int _brew(int i) => kLoot[i].power + (g.hero[me] == 1 ? 2 : 0);

  Json _fight(Fight f) {
    if (g.winning) return {'a': 'ready'};
    final short = g.theirPower - g.ourPower + 1;
    final brews = _have('brew').toList()..sort((a, b) => _brew(a) - _brew(b));
    var all = brews.fold(0, (n, i) => n + _brew(i));
    if (level == 0 && rng.nextInt(10) < 6) all = 0;
    // The best players save their brews for the guardian once it is near.
    if (level == 2 && !f.guardian && g.level[me] >= 6 && f.danger < 3) all = 0;
    // Somebody strong enough, for a share that grows with how much is missing.
    if (!f.guardian && f.helper == null && (all < short || short > 4)) {
      final able = [
        for (var p = 0; p < g.playerCount; p++)
          if (p != me && !f.refused.contains(p) && g.side(p) >= short) p,
      ]..sort((a, b) => g.level[a] - g.level[b]);
      if (able.isNotEmpty && (level > 0 || rng.nextBool())) {
        return {'a': 'ask', 'p': able.first, 'n': min(f.loot, f.loot <= 2 ? 1 : 2)};
      }
    }
    if (all >= short) {
      // The smallest card that is enough, or else the biggest.
      return {
        'a': 'play',
        'c': brews.firstWhere((i) => _brew(i) >= short, orElse: () => brews.last),
        'side': 1
      };
    }
    final smoke = _have('smoke');
    if (smoke.isNotEmpty && g.fleeNeed(me) > 3 && (f.danger > 1 || g.hearts[me] == 1)) {
      return {'a': 'play', 'c': smoke.first};
    }
    return {'a': 'ready'};
  }

  bool _helps(Fight f) {
    if (f.share == 0) return false;
    if (g.level[g.turn] >= (level == 2 ? 5 : 6)) return false;
    final wins = g.ourPower + g.side(me) > g.theirPower;
    return wins ? level == 0 || g.level[g.turn] <= g.level[me] + f.share : false;
  }

  Json _meddle(Fight f) {
    const pass = {'a': 'ready'};
    if (f.helper == me) {
      if (!g.winning) {
        final short = g.theirPower - g.ourPower + 1;
        final enough = _have('brew').where((i) => _brew(i) >= short);
        if (enough.isNotEmpty) return {'a': 'play', 'c': enough.first, 'side': 1};
      }
      return pass;
    }
    if (!g.winning) return pass;
    final lead = g.ourPower - g.theirPower;
    // Cards are kept for the fights that matter.
    final urgent = f.guardian;
    if (!urgent) {
      if (level == 0 ? rng.nextInt(5) > 0 : g.level[g.turn] < (level == 2 ? 5 : 4)) return pass;
    }
    final bad = [
      for (final i in hand)
        if (kLoot[i].kind == 'rage' || (kLoot[i].kind == 'brew' && urgent)) i,
    ]..sort((a, b) => kLoot[a].power - kLoot[b].power);
    int hit(int i) => kLoot[i].kind == 'brew' ? _brew(i) : kLoot[i].power;
    final total = bad.fold(0, (n, i) => n + hit(i));
    if (total >= lead) {
      return {'a': 'play', 'c': bad.firstWhere((i) => hit(i) >= lead, orElse: () => bad.last), 'side': 0};
    }
    final horn = _have('horn');
    if (horn.isNotEmpty && g.usable(me, horn.first) && lead < 9) return {'a': 'play', 'c': horn.first};
    return pass;
  }
}
