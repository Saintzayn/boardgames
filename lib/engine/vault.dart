import 'dart:math';

import 'game.dart';
import 'vault_cards.dart';

export 'vault_cards.dart';

const int kHeroes = 6;
const int kHearts = 3;

/// The highest level short of beating the guardian, which makes it one more.
const int kTopLevel = 7;
const int kHandLimit = 6;
const int kTrainCost = 12;
const int kHealCost = 3;

/// After this many rounds the highest level wins, so that a game always ends.
const int kVaultRounds = 30;

/// What a die plus bonuses has to reach to get away.
const int kFleeTarget = 5;

/// A fight that is going on.
class Fight {
  Fight(this.monsters, this.die);
  Fight.fromJson(Json j)
      : monsters = List<int>.from(j['m'] as List),
        die = j['die'] as int,
        ours = j['ours'] as int,
        theirs = j['theirs'] as int,
        extraLoot = j['loot'] as int,
        helper = j['helper'] as int?,
        share = j['share'] as int,
        asking = j['asking'] as int?,
        ready = Set<int>.from(j['ready'] as List),
        refused = Set<int>.from(j['refused'] as List),
        played = [for (final e in j['played'] as List) List<int>.from(e as List)];

  /// Indexes into [kDoors].
  final List<int> monsters;

  /// The fighter's luck, rolled as the fight begins.
  final int die;

  /// Strength added by cards.
  int ours = 0;
  int theirs = 0;
  int extraLoot = 0;
  int? helper;

  /// How much of the loot the helper gets.
  int share = 0;

  /// Who is being asked for help right now.
  int? asking;
  Set<int> ready = {};
  Set<int> refused = {};

  /// [player, card, 1 for the heroes or 0 for the monster].
  List<List<int>> played = [];

  bool get guardian => kDoors[monsters.first].copies == 0;
  int get loot => monsters.fold(extraLoot, (n, m) => n + kDoors[m].loot);
  int get danger => monsters.fold(0, (n, m) => max(n, kDoors[m].danger));

  Json toJson() => {
        'm': monsters,
        'die': die,
        'ours': ours,
        'theirs': theirs,
        'loot': extraLoot,
        'helper': helper,
        'share': share,
        'asking': asking,
        'ready': ready.toList(),
        'refused': refused.toList(),
        'played': played,
      };
}

/// The Dark Vault: open doors, fight, arm yourself, and be the first to beat
/// the guardian. An original game with rules and cards of its own.
class VaultGame extends Game {
  VaultGame(this.playerCount, {Random? random}) : _rng = random ?? Random() {
    if (playerCount < 2 || playerCount > 6) {
      throw const GameError('2-6 kişi oynanır.', 'For 2 to 6 players.');
    }
    guardian = 18 + _rng.nextInt(3);
    for (var i = 0; i < kDoors.length; i++) {
      _doorPile.addAll(List.filled(kDoors[i].copies, i));
    }
    for (var i = 0; i < kLoot.length; i++) {
      _lootPile.addAll(List.filled(kLoot[i].copies, i));
    }
    _doorPile.shuffle(_rng);
    _lootPile.shuffle(_rng);
    for (var p = 0; p < playerCount; p++) {
      hands[p].addAll([for (var k = 0; k < 4; k++) _drawLoot()!]);
    }
    sizes = [for (final h in hands) h.length];
  }

  VaultGame.fromJson(Json j)
      : playerCount = (j['level'] as List).length,
        _rng = Random() {
    List<int> ints(String k) => List<int>.from(j[k] as List);
    phase = j['phase'] as String;
    turn = j['turn'] as int;
    round = j['round'] as int;
    guardian = j['guardian'] as int;
    scars = j['scars'] as int;
    hero = ints('hero');
    level = ints('level');
    hearts = ints('hearts');
    gold = ints('gold');
    sizes = ints('sizes');
    hints = ints('hints');
    doors = ints('doors');
    piles = ints('piles');
    opened = j['opened'] as int?;
    hands = [for (final h in j['hands'] as List) List<int>.from(h as List)];
    gear = [for (final h in j['gear'] as List) List<int>.from(h as List)];
    fight = j['fight'] == null ? null : Fight.fromJson(j['fight'] as Json);
    log = [for (final e in j['log'] as List) e as Json];
    _winner = j['winner'] as int?;
    _waiting = ints('waiting');
  }

  final Random _rng;
  @override
  final int playerCount;

  /// 'hero' while choosing, then per turn 'door', maybe 'fight' or 'after'
  /// (nothing to fight behind the door), and 'main'; 'over' at the end.
  String phase = 'hero';
  int turn = 0;
  int round = 1;

  /// Index into [kDoors] of the monster that guards the treasury.
  int guardian = 18;

  /// Lost fights against the guardian. Each leaves it weaker for good.
  int scars = 0;
  late List<int> hero = List.filled(playerCount, -1);
  late List<int> level = List.filled(playerCount, 1);
  late List<int> hearts = List.filled(playerCount, kHearts);
  late List<int> gold = List.filled(playerCount, 3);

  /// Indexes into [kLoot]; empty for other players in a view.
  late List<List<int>> hands = List.generate(playerCount, (_) => []);
  List<int> sizes = [];

  /// What everybody wears; public.
  late List<List<int>> gear = List.generate(playerCount, (_) => []);

  /// The two doors to choose from: how dangerous they sound, and the cards
  /// themselves where the viewer may know them.
  List<int> hints = [];
  List<int> doors = [];

  /// The last card behind a door this turn.
  int? opened;
  Fight? fight;
  List<Json> log = [];
  int? _winner;

  /// In a view the answer has to come from the server, which sees all hands.
  List<int>? _waiting;

  /// Door cards left, door cards used, loot left, loot used; and the top card
  /// of the two discard piles, or -1.
  late List<int> piles = [0, 0, 0, 0, -1, -1];
  void _count() => piles = [
        _doorPile.length,
        _doorBin.length,
        _lootPile.length,
        _lootBin.length,
        _doorBin.lastOrNull ?? -1,
        _lootBin.lastOrNull ?? -1,
      ];

  final List<int> _doorPile = [];
  final List<int> _doorBin = [];
  final List<int> _lootPile = [];
  final List<int> _lootBin = [];

  @override
  bool get over => phase == 'over';
  @override
  int? get winner => _winner;

  @override
  List<int> get waitingFor {
    if (_waiting != null) return _waiting!;
    if (over) return const [];
    if (phase == 'hero') {
      return [
        for (var p = 0; p < playerCount; p++)
          if (hero[p] < 0) p,
      ];
    }
    final f = fight;
    if (f == null) return [turn];
    if (f.asking != null) return [f.asking!];
    return [_nextInFight ?? turn];
  }

  // ---- Numbers the screen and the bots need too ----

  /// Strength of [p] outside a fight.
  int power(int p) => level[p] + gear[p].fold(0, (n, i) => n + kLoot[i].power);

  /// What [p] adds to the fight that is going on.
  int side(int p) {
    final f = fight!;
    final ward = f.monsters.any((m) => kDoors[m].ward);
    final undead = f.monsters.any((m) => kDoors[m].undead);
    var n = level[p];
    for (final i in gear[p]) {
      if (ward && kLoot[i].slot == 'hand') continue;
      n += kLoot[i].power;
    }
    if (hero[p] == 0 && f.helper == null) n += 1;
    if (hero[p] == 2) n += 1;
    if (hero[p] == 4 && undead) n += 3;
    if (hero[p] == 5) n += 2 * (kHearts - hearts[p]);
    return n;
  }

  /// What the gear of [p] is worth in this fight.
  int gearPower(int p) {
    final ward = fight?.monsters.any((m) => kDoors[m].ward) ?? false;
    return gear[p].fold(0, (n, i) => n + (ward && kLoot[i].slot == 'hand' ? 0 : kLoot[i].power));
  }

  /// What the talent of [p] adds in this fight.
  int talentPower(int p) => side(p) - level[p] - gearPower(p);

  /// What a card that was played is worth.
  int playedPower(int p, int card) =>
      kLoot[card].power + (kLoot[card].kind == 'brew' && hero[p] == 1 ? 2 : 0);

  int get ourPower =>
      side(turn) + (fight!.helper == null ? 0 : side(fight!.helper!)) + fight!.ours + fight!.die;
  int get theirPower => fight!.monsters.fold(fight!.theirs, (n, m) => n + monsterPower(m));

  int monsterPower(int m) => kDoors[m].power - (kDoors[m].copies == 0 ? min(8, scars) : 0);

  /// A draw is not enough.
  bool get winning => ourPower > theirPower;

  /// The lowest roll that gets [p] away from the current monsters.
  int fleeNeed(int p) {
    var n = kFleeTarget - (hero[p] == 2 ? 2 : 0);
    n -= gear[p].fold(0, (x, i) => x + kLoot[i].flee);
    n += fight!.monsters.map((m) => kDoors[m].swift).reduce(max);
    return n.clamp(2, 6);
  }

  int sellPrice(int p, int card) => kLoot[card].gold + (hero[p] == 3 ? 2 : 0);

  /// Whether [p] can play the card in the current fight.
  bool usable(int p, int card) => switch (kLoot[card].kind) {
        'brew' || 'rage' => true,
        'horn' => !fight!.guardian && fight!.monsters.length < 2,
        'heal' => (p == turn || p == fight!.helper) && hearts[p] < kHearts,
        'smoke' => p == turn || p == fight!.helper,
        _ => false,
      };

  /// Cards a bystander could play; who has none is not kept waiting for.
  bool _meddles(int p) => hands[p].any((i) => usable(p, i));

  int? get _nextInFight {
    final f = fight!;
    for (var k = 0; k < playerCount; k++) {
      final p = (turn + k) % playerCount;
      if (f.ready.contains(p)) continue;
      if (p == turn || _meddles(p)) return p;
    }
    return null;
  }

  // ---- Moves ----

  @override
  void apply(int player, Json move) {
    if (over) throw const GameError('Oyun bitti.', 'The game is over.');
    if (player < 0 || player >= playerCount) {
      throw const GameError('Bu oyunda izleyicisin.', 'You are watching this game.');
    }
    if (phase == 'hero') {
      _chooseHero(player, move);
      return;
    }
    if (!waitingFor.contains(player)) throw const GameError('Sıra sende değil.', 'It is not your turn.');
    if (fight != null) {
      _fightMove(player, move);
    } else {
      _turnMove(player, move);
    }
    sizes = [for (final h in hands) h.length];
  }

  static Never _no() => throw const GameError('Bu şu an yapılamaz.', 'That is not possible right now.');

  void _chooseHero(int p, Json move) {
    final h = move['i'];
    if (move['a'] != 'hero' || h is! int || h < 0 || h >= kHeroes || hero[p] >= 0) _no();
    if (hero.contains(h)) throw const GameError('Bu kahramanı başkası aldı.', 'Somebody has that hero.');
    hero[p] = h;
    if (h == 3) gold[p] += 5;
    if (!hero.contains(-1)) _startTurn();
  }

  /// Takes one copy of a card out of the hand.
  int _take(int p, Json move) {
    final i = move['c'];
    if (i is! int || !hands[p].contains(i)) _no();
    return i;
  }

  void _spend(int p, int card) {
    hands[p].remove(card);
    _lootBin.add(card);
  }

  void _turnMove(int p, Json move) {
    switch (move['a']) {
      case 'door':
        final i = move['i'];
        if (phase != 'door' || i is! int || i < 0 || i >= doors.length) _no();
        final card = doors[i];
        _doorPile.insertAll(0, [
          for (var k = 0; k < doors.length; k++)
            if (k != i) doors[k],
        ]);
        _enter(card);
      case 'guardian':
        if (phase != 'door' || level[p] < kTopLevel) _no();
        _doorPile.insertAll(0, doors);
        _meet(guardian);
      case 'again':
        if (phase != 'after') _no();
        phase = 'door';
        _layDoors(second: true);
      case 'search':
        if (phase != 'after') _no();
        _loot(p, 1);
        phase = 'main';
      case 'wear':
        _wear(p, _take(p, move));
      case 'sell':
        final i = move['c'];
        final from = move['worn'] == true ? gear[p] : hands[p];
        if (i is! int || !from.contains(i)) _no();
        from.remove(i);
        _lootBin.add(i);
        gold[p] += sellPrice(p, i);
        _note('sell', p, {'c': i, 'n': sellPrice(p, i)});
      case 'train':
        if (gold[p] < kTrainCost || level[p] >= kTopLevel) _no();
        gold[p] -= kTrainCost;
        level[p]++;
        _note('level', p, {'n': level[p]});
      case 'cure':
        if (gold[p] < kHealCost || hearts[p] >= kHearts) _no();
        gold[p] -= kHealCost;
        hearts[p]++;
        _note('heal', p, {'n': 1});
      case 'use':
        final i = _take(p, move);
        switch (kLoot[i].kind) {
          case 'heal':
            _drink(p, i);
          case 'level':
            if (level[p] >= kTopLevel) {
              throw const GameError('Son seviye için bekçiyi yenmelisin.', 'Only the guardian is left.');
            }
            _spend(p, i);
            level[p]++;
            _note('level', p, {'n': level[p]});
          case 'wound' || 'decay' || 'doom':
            _curse(p, i, move['to']);
          default:
            _no();
        }
      case 'end':
        if (phase != 'main') _no();
        if (hands[p].length > kHandLimit) {
          throw const GameError('Elinde en çok 6 kart kalabilir. Fazlasını sat.',
              'You may keep at most 6 cards. Sell the rest.');
        }
        _endTurn();
      default:
        _no();
    }
  }

  void _wear(int p, int card) {
    final c = kLoot[card];
    if (c.kind != 'gear') _no();
    // Whatever is in the way goes back to the hand.
    hands[p].remove(card);
    final same = [
      for (final i in gear[p])
        if (kLoot[i].slot == c.slot) i,
    ];
    if (c.slot == 'hand') {
      same.sort((a, b) => kLoot[a].power - kLoot[b].power);
      var used = same.fold(0, (n, i) => n + kLoot[i].hands);
      while (used + c.hands > 2) {
        used -= kLoot[same.first].hands;
        gear[p].remove(same.first);
        hands[p].add(same.removeAt(0));
      }
    } else {
      for (final i in same) {
        gear[p].remove(i);
        hands[p].add(i);
      }
    }
    gear[p].add(card);
    _note('wear', p, {'c': card});
  }

  void _drink(int p, int card) {
    if (hearts[p] >= kHearts) throw const GameError('Canın zaten tam.', 'You are at full health.');
    _spend(p, card);
    final before = hearts[p];
    hearts[p] = min(kHearts, before + kLoot[card].power);
    _note('heal', p, {'n': hearts[p] - before});
  }

  void _curse(int p, int card, Object? to) {
    if (to is! int || to < 0 || to >= playerCount || to == p) _no();
    final kind = kLoot[card].kind;
    if (kind == 'decay' && gear[to].isEmpty) {
      throw const GameError('Onun eşyası yok.', 'They wear nothing.');
    }
    if (kind == 'doom' && level[to] <= 1) {
      throw const GameError('Seviyesi daha fazla düşemez.', 'Their level cannot drop.');
    }
    _spend(p, card);
    _note('curse', p, {'c': card, 'to': to});
    switch (kind) {
      case 'wound':
        _hurt(to, 1);
      case 'decay':
        _loseBest(to);
      default:
        level[to]--;
    }
  }

  // ---- Doors ----

  void _startTurn() {
    phase = 'door';
    opened = null;
    _layDoors();
  }

  int _drawDoor() {
    if (_doorPile.isEmpty) {
      _doorPile.addAll(_doorBin);
      _doorBin.clear();
      _doorPile.shuffle(_rng);
    }
    return _doorPile.removeLast();
  }

  void _layDoors({bool second = false}) {
    doors = [_drawDoor(), _drawDoor()];
    if (second) {
      // The second room is never empty.
      for (var tries = 0; tries < 40 && doors.any((d) => kDoors[d].kind != DoorKind.monster); tries++) {
        final k = doors.indexWhere((d) => kDoors[d].kind != DoorKind.monster);
        _doorPile.insert(0, doors[k]);
        doors[k] = _drawDoor();
      }
    }
    hints = [for (final d in doors) kDoors[d].danger];
  }

  void _enter(int card) {
    final d = kDoors[card];
    if (d.kind == DoorKind.monster) {
      _meet(card);
      return;
    }
    doors = [];
    hints = [];
    opened = card;
    _doorBin.add(card);
    _note('room', turn, {'d': card});
    phase = 'after';
    final p = turn;
    switch (d.effect) {
      case 'hurt':
        _hurt(p, 1);
      case 'rust':
        _loseBest(p);
      case 'forget':
        if (level[p] > 1) level[p]--;
      case 'steal':
        gold[p] = gold[p] ~/ 2;
      case 'burn':
        for (var k = 0; k < 2 && hands[p].isNotEmpty; k++) {
          _spend(p, hands[p][_rng.nextInt(hands[p].length)]);
        }
      case 'heal':
        hearts[p] = min(kHearts, hearts[p] + 2);
      case 'chest':
        _loot(p, 2);
      case 'gold':
        gold[p] += 5;
      case 'learn':
        if (level[p] < kTopLevel) level[p]++;
    }
  }

  void _meet(int card) {
    doors = [];
    hints = [];
    opened = card;
    phase = 'fight';
    fight = Fight([card], 1 + _rng.nextInt(6));
    _note('meet', turn, {'d': card, 'n': fight!.die});
  }

  // ---- Fights ----

  void _fightMove(int p, Json move) {
    final f = fight!;
    if (f.asking != null) {
      if (move['a'] != 'answer' || move['ok'] is! bool) _no();
      f.asking = null;
      if (move['ok'] as bool) {
        f.helper = p;
        f.ready.clear();
        _note('help', p, {'to': turn, 'n': f.share});
      } else {
        f.refused.add(p);
        f.share = 0;
        _note('refuse', p, {'to': turn});
      }
      return;
    }
    switch (move['a']) {
      case 'play':
        final i = _take(p, move);
        if (!usable(p, i)) _no();
        final c = kLoot[i];
        if (c.kind == 'heal') {
          _drink(p, i);
          return;
        }
        if (c.kind == 'smoke') {
          _spend(p, i);
          _note('smoke', p, {});
          _closeFight();
          return;
        }
        final help = c.kind == 'brew' && move['side'] != 0;
        _spend(p, i);
        f.played.add([p, i, help ? 1 : 0]);
        _note('play', p, {'c': i, 'n': help ? 1 : 0});
        if (c.kind == 'horn') {
          f.monsters.add(_drawMonster());
          _note('join', p, {'d': f.monsters.last});
        } else {
          final n = c.power + (c.kind == 'brew' && hero[p] == 1 ? 2 : 0);
          help ? f.ours += n : f.theirs += n;
          if (c.kind == 'rage' && !f.guardian) f.extraLoot++;
        }
        // Everybody may answer to that.
        f.ready.clear();
      case 'ask':
        final to = move['p'], share = move['n'];
        if (p != turn || f.helper != null || f.guardian) _no();
        if (to is! int || to < 0 || to >= playerCount || to == p || f.refused.contains(to)) _no();
        if (share is! int || share < 0 || share > f.loot) _no();
        f.asking = to;
        f.share = share;
        _note('ask', p, {'to': to, 'n': share});
      case 'ready':
        f.ready.add(p);
        if (_nextInFight == null) _resolve();
      default:
        _no();
    }
  }

  int _drawMonster() {
    for (var k = _doorPile.length - 1; k >= 0; k--) {
      if (kDoors[_doorPile[k]].kind == DoorKind.monster) return _doorPile.removeAt(k);
    }
    _doorPile.insertAll(0, _doorBin);
    _doorBin.clear();
    return _doorPile.removeAt(_doorPile.indexWhere((d) => kDoors[d].kind == DoorKind.monster));
  }

  void _resolve() {
    final f = fight!, p = turn;
    if (winning) {
      if (f.guardian) {
        level[p] = kTopLevel + 1;
        _finish(p);
        return;
      }
      final up = f.danger == 3 ? 2 : 1;
      level[p] = min(kTopLevel, level[p] + up);
      final coins = f.danger;
      gold[p] += coins;
      _note('beat', p, {'d': f.monsters.first, 'n': f.loot, 'g': coins});
      if (hero[p] == 4) hearts[p] = min(kHearts, hearts[p] + 1);
      final total = f.loot, share = f.helper == null ? 0 : min(f.share, total);
      if (share > 0) _loot(f.helper!, share);
      _loot(p, total - share + (hero[p] == 3 && f.helper == null ? 1 : 0));
    } else {
      if (f.guardian) scars++;
      for (final q in [p, if (f.helper != null) f.helper!]) {
        final roll = 1 + _rng.nextInt(6);
        final away = roll >= fleeNeed(q);
        _note(away ? 'fled' : 'caught', q, {'n': roll, 'd': f.monsters.first});
        if (!away) _suffer(q, f);
      }
    }
    _closeFight();
  }

  void _closeFight() {
    _doorBin.addAll(fight!.monsters.where((m) => kDoors[m].copies > 0));
    fight = null;
    phase = 'main';
  }

  void _suffer(int p, Fight f) {
    var harm = 0;
    for (final m in f.monsters) {
      final d = kDoors[m];
      harm = max(harm, d.harm);
      switch (d.takes) {
        case 'level':
          if (level[p] > 1) level[p]--;
        case 'gold':
          gold[p] = gold[p] ~/ 2;
        case '':
          break;
        default:
          final worn = gear[p].where((i) => kLoot[i].slot == d.takes).firstOrNull;
          if (worn != null) {
            gear[p].remove(worn);
            _lootBin.add(worn);
            _note('lose', p, {'c': worn});
          }
      }
    }
    if (hero[p] == 0) harm--;
    if (harm > 0) _hurt(p, harm);
  }

  void _hurt(int p, int n) {
    hearts[p] -= n;
    if (hearts[p] > 0) return;
    // Carried out of the vault: the hand and the best item stay behind.
    hearts[p] = kHearts;
    _note('fall', p, {});
    _lootBin.addAll(hands[p]);
    hands[p].clear();
    _loseBest(p);
  }

  void _loseBest(int p) {
    if (gear[p].isEmpty) return;
    final best = gear[p].reduce((a, b) => kLoot[b].power > kLoot[a].power ? b : a);
    gear[p].remove(best);
    _lootBin.add(best);
    _note('lose', p, {'c': best});
  }

  int? _drawLoot() {
    if (_lootPile.isEmpty) {
      _lootPile.addAll(_lootBin);
      _lootBin.clear();
      _lootPile.shuffle(_rng);
    }
    return _lootPile.isEmpty ? null : _lootPile.removeLast();
  }

  void _loot(int p, int n) {
    for (var k = 0; k < n; k++) {
      final card = _drawLoot();
      if (card != null) hands[p].add(card);
    }
  }

  void _endTurn() {
    turn = (turn + 1) % playerCount;
    if (turn == 0 && ++round > kVaultRounds) {
      round = kVaultRounds;
      var best = 0;
      int score(int p) => level[p] * 1000 + power(p) * 20 + gold[p];
      for (var p = 1; p < playerCount; p++) {
        if (score(p) > score(best)) best = p;
      }
      _finish(best);
      return;
    }
    _startTurn();
  }

  void _finish(int p) {
    fight = null;
    phase = 'over';
    _winner = p;
    _note('win', p, {});
  }

  void _note(String k, int p, Json more) {
    log.add({'k': k, 'p': p, ...more, 'i': log.isEmpty ? 0 : (log.last['i'] as int) + 1});
    if (log.length > 60) log.removeAt(0);
  }

  @override
  Json view(int viewer) {
    if (_waiting == null) _count();
    return {
      'piles': piles,
      'phase': phase,
      'turn': turn,
      'round': round,
      'guardian': guardian,
      'scars': scars,
      'hero': hero,
      'level': level,
      'hearts': hearts,
      'gold': gold,
      'sizes': sizes,
      'gear': gear,
      'hands': [for (var p = 0; p < playerCount; p++) p == viewer ? hands[p] : const <int>[]],
      'hints': hints,
      // Only the scout knows what is behind a door before it opens.
      'doors': viewer == turn && viewer >= 0 && hero[viewer] == 2 ? doors : const <int>[],
      'opened': opened,
      'fight': fight?.toJson(),
      'waiting': waitingFor,
      'over': over,
      'winner': _winner,
      'log': log,
    };
  }
}
