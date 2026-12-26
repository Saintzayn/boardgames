import 'dart:math';

import 'game.dart';

enum SquareKind { start, street, station, utility, chance, tax, jail, rest, toJail }

class Square {
  const Square(this.kind, this.tr, this.en, [this.price = 0, this.group = -1]);
  final SquareKind kind;
  final String tr;
  final String en;

  /// What it costs to buy, or the amount of a tax.
  final int price;
  final int group;

  bool get ownable => kind == SquareKind.street || kind == SquareKind.station || kind == SquareKind.utility;
}

/// The board: 40 squares, clockwise from the start.
const List<Square> kSquares = [
  Square(SquareKind.start, 'Başlangıç', 'Start'),
  Square(SquareKind.street, 'Kars', 'Kars', 60, 0),
  Square(SquareKind.street, 'Van', 'Van', 60, 0),
  Square(SquareKind.chance, 'Şans', 'Chance'),
  Square(SquareKind.street, 'Erzurum', 'Erzurum', 100, 1),
  Square(SquareKind.station, 'Kuzey Garı', 'North Station', 200),
  Square(SquareKind.street, 'Sivas', 'Sivas', 100, 1),
  Square(SquareKind.street, 'Malatya', 'Malatya', 120, 1),
  Square(SquareKind.tax, 'Vergi', 'Tax', 100),
  Square(SquareKind.street, 'Ordu', 'Ordu', 140, 2),
  Square(SquareKind.jail, 'Hapishane', 'Jail'),
  Square(SquareKind.street, 'Samsun', 'Samsun', 140, 2),
  Square(SquareKind.utility, 'Elektrik İdaresi', 'Power Company', 150),
  Square(SquareKind.street, 'Trabzon', 'Trabzon', 160, 2),
  Square(SquareKind.street, 'Kayseri', 'Kayseri', 180, 3),
  Square(SquareKind.station, 'Doğu Garı', 'East Station', 200),
  Square(SquareKind.chance, 'Şans', 'Chance'),
  Square(SquareKind.street, 'Konya', 'Konya', 180, 3),
  Square(SquareKind.street, 'Eskişehir', 'Eskişehir', 200, 3),
  Square(SquareKind.street, 'Mersin', 'Mersin', 220, 4),
  Square(SquareKind.rest, 'Mola', 'Rest'),
  Square(SquareKind.street, 'Adana', 'Adana', 220, 4),
  Square(SquareKind.street, 'Gaziantep', 'Gaziantep', 240, 4),
  Square(SquareKind.chance, 'Şans', 'Chance'),
  Square(SquareKind.street, 'Çanakkale', 'Çanakkale', 260, 5),
  Square(SquareKind.station, 'Güney Garı', 'South Station', 200),
  Square(SquareKind.street, 'Denizli', 'Denizli', 260, 5),
  Square(SquareKind.utility, 'Su İdaresi', 'Water Company', 150),
  Square(SquareKind.street, 'Muğla', 'Muğla', 280, 5),
  Square(SquareKind.chance, 'Şans', 'Chance'),
  Square(SquareKind.toJail, 'Hapse Git', 'Go to Jail'),
  Square(SquareKind.street, 'Antalya', 'Antalya', 300, 6),
  Square(SquareKind.street, 'Bursa', 'Bursa', 300, 6),
  Square(SquareKind.chance, 'Şans', 'Chance'),
  Square(SquareKind.street, 'İzmir', 'Izmir', 320, 6),
  Square(SquareKind.station, 'Batı Garı', 'West Station', 200),
  Square(SquareKind.street, 'Ankara', 'Ankara', 350, 7),
  Square(SquareKind.chance, 'Şans', 'Chance'),
  Square(SquareKind.tax, 'Vergi', 'Tax', 200),
  Square(SquareKind.street, 'İstanbul', 'Istanbul', 400, 7),
];

const int kBoardSize = 40;
const int kJailSquare = 10;

/// How many different pieces there are to choose from.
const int kPieces = 8;
const int kStartMoney = 1500;
const int kSalary = 100;
const int kBail = 50;

/// After this many rounds the richest player wins, so that a game always fits
/// into an evening.
const int kLastRound = 60;

/// Price of one house, by street group.
const List<int> kHouseCost = [50, 50, 100, 100, 150, 150, 200, 200];

/// Rent multipliers for 0 to 4 houses and a hotel.
const List<int> _growth = [1, 5, 14, 30, 40, 50];

/// How many chance cards there are; see [LandGame._card] for what they do.
const int kChanceCards = 16;

class LandGame extends Game {
  LandGame(this.playerCount, {Random? random}) : _rng = random ?? Random.secure() {
    cash = List.filled(playerCount, kStartMoney);
    pos = List.filled(playerCount, 0);
    jail = List.filled(playerCount, 0);
    keys = List.filled(playerCount, 0);
    out = List.filled(playerCount, false);
    piece = List.filled(playerCount, -1);
  }

  LandGame.fromJson(Json j)
      : playerCount = j['n'] as int,
        _rng = Random() {
    List<int> ints(String k) => List<int>.from(j[k] as List);
    Map<int, int> map(String k) => (j[k] as Map).map((a, b) => MapEntry(int.parse(a as String), b as int));
    cash = ints('cash');
    pos = ints('pos');
    jail = ints('jail');
    keys = ints('keys');
    out = List<bool>.from(j['out'] as List);
    piece = ints('piece');
    owner = map('owner');
    level = map('level');
    pledged = ints('pledged').toSet();
    turn = j['turn'] as int;
    phase = j['phase'] as String;
    dice = j['dice'] == null ? null : ints('dice');
    again = j['again'] as bool;
    round = j['round'] as int;
    offersMade = j['offers'] as int;
    card = j['card'] as int?;
    final a = j['auction'], o = j['offer'];
    auction = a == null ? null : Auction.fromJson((a as Map).cast<String, dynamic>());
    offer = o == null ? null : LandOffer.fromJson((o as Map).cast<String, dynamic>());
    debts = [for (final d in j['debts'] as List) Debt.fromJson((d as Map).cast<String, dynamic>())];
    _winner = j['winner'] as int?;
    log = [for (final e in j['log'] as List) (e as Map).cast<String, dynamic>()];
  }

  @override
  final int playerCount;
  final Random _rng;

  late List<int> cash;
  late List<int> pos;

  /// 0 when free, otherwise the number of the coming try to get out.
  late List<int> jail;

  /// Get-out-of-jail cards.
  late List<int> keys;
  late List<bool> out;

  /// The piece each player moves, or -1 before choosing.
  late List<int> piece;
  Map<int, int> owner = {};

  /// Houses on a street; 5 is a hotel.
  Map<int, int> level = {};
  Set<int> pledged = {};

  int turn = 0;

  /// pick, roll, buy, auction, end, over. Debts and offers come before any of
  /// them.
  String phase = 'pick';
  List<int>? dice;
  bool again = false;
  int _doubles = 0;
  int round = 1;
  int offersMade = 0;

  /// The chance card drawn this turn.
  int? card;
  Auction? auction;
  LandOffer? offer;
  List<Debt> debts = [];
  final List<int> _deck = [];
  int? _winner;
  List<Json> log = [];

  // ---- Reading the board (used by the rules, the bots and the screen) ----

  @override
  bool get over => phase == 'over';
  @override
  int? get winner => _winner;
  @override
  List<int> get waitingFor {
    if (over) return const [];
    if (phase == 'pick') {
      return [
        for (var p = 0; p < playerCount; p++)
          if (piece[p] < 0) p,
      ];
    }
    if (debts.isNotEmpty) return [debts.first.from];
    if (offer != null) return [offer!.to];
    if (phase == 'auction') return [auction!.turn];
    return [turn];
  }

  static List<int> groupOf(int sq) => [
        for (var i = 0; i < kBoardSize; i++)
          if (kSquares[i].kind == kSquares[sq].kind && kSquares[i].group == kSquares[sq].group) i,
      ];

  List<int> owned(int p) => [
        for (var i = 0; i < kBoardSize; i++)
          if (owner[i] == p) i,
      ];

  bool hasGroup(int p, int sq) => groupOf(sq).every((s) => owner[s] == p);

  /// Rent for [sq] at building level [l]; utilities depend on the dice.
  int rentAt(int sq, int l) => max(4, (kSquares[sq].price * .11).round()) * _growth[l];

  int rent(int sq, [int? pips]) {
    final o = owner[sq];
    if (o == null || pledged.contains(sq)) return 0;
    final mates = groupOf(sq).where((s) => owner[s] == o).length;
    switch (kSquares[sq].kind) {
      case SquareKind.station:
        return 25 << (mates - 1);
      case SquareKind.utility:
        return (pips ?? 7) * (mates == 2 ? 10 : 4);
      default:
        final l = level[sq] ?? 0;
        return l == 0 && hasGroup(o, sq) ? rentAt(sq, 0) * 2 : rentAt(sq, l);
    }
  }

  bool canBuild(int p, int sq) {
    if (kSquares[sq].kind != SquareKind.street || !hasGroup(p, sq)) return false;
    final g = groupOf(sq);
    final l = level[sq] ?? 0;
    return l < 5 &&
        g.every((s) => !pledged.contains(s) && (level[s] ?? 0) >= l) &&
        cash[p] >= kHouseCost[kSquares[sq].group];
  }

  bool canSellHouse(int p, int sq) {
    final l = level[sq] ?? 0;
    return owner[sq] == p && l > 0 && groupOf(sq).every((s) => (level[s] ?? 0) <= l);
  }

  bool _bare(int sq) => groupOf(sq).every((s) => (level[s] ?? 0) == 0);

  bool canPledge(int p, int sq) => owner[sq] == p && !pledged.contains(sq) && _bare(sq);

  static int redeemCost(int sq) => (kSquares[sq].price * .55).round();

  /// Streets with houses in their group cannot change hands.
  bool canTrade(int p, int sq) => owner[sq] == p && _bare(sq);

  int worth(int p) {
    var x = cash[p];
    for (final s in owned(p)) {
      x += pledged.contains(s) ? kSquares[s].price ~/ 2 : kSquares[s].price;
      if ((level[s] ?? 0) > 0) x += level[s]! * kHouseCost[kSquares[s].group];
    }
    return x;
  }

  /// Money p could raise by selling every house and pledging everything.
  int reserves(int p) {
    var x = cash[p];
    for (final s in owned(p)) {
      if (!pledged.contains(s)) x += kSquares[s].price ~/ 2;
      if ((level[s] ?? 0) > 0) x += level[s]! * kHouseCost[kSquares[s].group] ~/ 2;
    }
    return x;
  }

  /// Whether p may build, sell, pledge and so on right now.
  bool canManage(int p) =>
      !over &&
      phase != 'pick' &&
      (debts.isNotEmpty ? debts.first.from == p : offer == null && p == turn && phase != 'auction');

  // ---- Changing the state ----

  void _log(String kind, int p, [Json extra = const {}]) {
    log.add({'k': kind, 'p': p, ...extra});
    if (log.length > 60) log.removeAt(0);
  }

  Never _illegal() => throw const GameError('Bu hamle geçerli değil.', 'That move is not legal.');

  void _need(bool ok) {
    if (!ok) _illegal();
  }

  static int _int(Object? raw, int min, int max) {
    if (raw is! int || raw < min || raw > max) {
      throw const GameError('Geçersiz istek.', 'Invalid request.');
    }
    return raw;
  }

  static List<int> _squares(Object? raw) {
    if (raw is! List || raw.toSet().length != raw.length) {
      throw const GameError('Geçersiz istek.', 'Invalid request.');
    }
    return [for (final x in raw) _int(x, 0, kBoardSize - 1)];
  }

  @override
  void apply(int player, Json move) {
    if (over) throw const GameError('Oyun bitti.', 'The game is over.');
    if (player < 0 || player >= playerCount) {
      throw const GameError('Bu oyunda izleyicisin.', 'You are watching this game.');
    }
    if (!waitingFor.contains(player)) throw const GameError('Sıra sende değil.', 'It is not your turn.');
    final a = move['a'];
    final free = debts.isEmpty && offer == null;
    switch (a) {
      case 'piece':
        _need(phase == 'pick');
        final i = _int(move['i'], 0, kPieces - 1);
        if (piece.contains(i)) {
          throw const GameError('Bu piyonu başkası aldı.', 'Somebody already has that piece.');
        }
        piece[player] = i;
        if (!piece.contains(-1)) phase = 'roll';
      case 'roll':
        _need(free && phase == 'roll');
        _roll(player, _rng.nextInt(6) + 1, _rng.nextInt(6) + 1);
      case 'bail':
        _need(free && phase == 'roll' && jail[player] > 0);
        _afford(player, kBail);
        cash[player] -= kBail;
        jail[player] = 0;
        _log('bail', player);
      case 'key':
        _need(free && phase == 'roll' && jail[player] > 0 && keys[player] > 0);
        keys[player]--;
        jail[player] = 0;
        _log('key', player);
      case 'buy':
        _need(free && phase == 'buy');
        final sq = pos[player];
        _afford(player, kSquares[sq].price);
        cash[player] -= kSquares[sq].price;
        owner[sq] = player;
        _log('buy', player, {'s': sq, 'n': kSquares[sq].price});
        _afterLanding();
      case 'skip':
        _need(free && phase == 'buy');
        phase = 'auction';
        auction = Auction(pos[player], 0, null, _alive.toList(), player);
        _log('auction', player, {'s': pos[player]});
      case 'bid':
        _need(free && phase == 'auction');
        final n = _int(move['n'], auction!.bid + 10, 1 << 30);
        _afford(player, n);
        auction!
          ..bid = n
          ..leader = player;
        _nextBidder();
      case 'fold':
        _need(free && phase == 'auction');
        final next = _following(player, auction!.players);
        auction!.players.remove(player);
        auction!.turn = next;
        _closeAuction();
      case 'build':
        final sq = _int(move['s'], 0, kBoardSize - 1);
        _need(debts.isEmpty && canManage(player) && canBuild(player, sq));
        cash[player] -= kHouseCost[kSquares[sq].group];
        level[sq] = (level[sq] ?? 0) + 1;
        _log('build', player, {'s': sq, 'l': level[sq]});
      case 'sell':
        final sq = _int(move['s'], 0, kBoardSize - 1);
        _need(canManage(player) && canSellHouse(player, sq));
        cash[player] += kHouseCost[kSquares[sq].group] ~/ 2;
        level[sq] = level[sq]! - 1;
        if (level[sq] == 0) level.remove(sq);
        _log('sell', player, {'s': sq});
      case 'pledge':
        final sq = _int(move['s'], 0, kBoardSize - 1);
        _need(canManage(player) && canPledge(player, sq));
        cash[player] += kSquares[sq].price ~/ 2;
        pledged.add(sq);
        _log('pledge', player, {'s': sq});
      case 'redeem':
        final sq = _int(move['s'], 0, kBoardSize - 1);
        _need(debts.isEmpty && canManage(player) && owner[sq] == player && pledged.contains(sq));
        _afford(player, redeemCost(sq));
        cash[player] -= redeemCost(sq);
        pledged.remove(sq);
        _log('redeem', player, {'s': sq});
      case 'offer':
        _makeOffer(player, move);
      case 'answer':
        _need(debts.isEmpty && offer != null);
        _answer(move['ok'] == true);
      case 'end':
        _need(free && phase == 'end');
        _nextTurn();
      case 'quit':
        _need(phase != 'pick');
        _leave(player, debts.isNotEmpty ? debts.first.to : null);
      default:
        _illegal();
    }
    _settle();
  }

  void _afford(int p, int n) {
    if (cash[p] < n) throw const GameError('Yeterli paran yok.', 'You do not have enough money.');
  }

  Iterable<int> get _alive => [
        for (var p = 0; p < playerCount; p++)
          if (!out[p]) p,
      ];

  void _roll(int p, int a, int b) {
    dice = [a, b];
    card = null;
    again = false;
    _log('roll', p, {
      'd': [a, b],
    });
    if (jail[p] > 0) {
      if (a == b) {
        jail[p] = 0;
        _log('free', p);
      } else if (jail[p] < 3) {
        jail[p]++;
        phase = 'end';
        return;
      } else {
        jail[p] = 0;
        _charge(p, null, kBail, 'bail');
      }
      _advance(p, a + b);
      return;
    }
    if (a == b && ++_doubles == 3) return _arrest(p);
    again = a == b;
    _advance(p, a + b);
  }

  void _advance(int p, int steps) => _goTo(p, (pos[p] + steps) % kBoardSize);

  /// Moves forward to [sq], collecting the salary on the way past the start.
  void _goTo(int p, int sq) {
    if (sq <= pos[p]) {
      cash[p] += kSalary;
      _log('salary', p, {'n': kSalary});
    }
    pos[p] = sq;
    _land(p);
  }

  void _arrest(int p) {
    pos[p] = kJailSquare;
    jail[p] = 1;
    again = false;
    phase = 'end';
    _log('jail', p);
  }

  void _afterLanding() => phase = again && jail[turn] == 0 ? 'roll' : 'end';

  void _land(int p) {
    final sq = pos[p];
    final s = kSquares[sq];
    _afterLanding();
    switch (s.kind) {
      case SquareKind.toJail:
        _arrest(p);
      case SquareKind.tax:
        _charge(p, null, s.price, 'tax');
      case SquareKind.chance:
        _chance(p);
      case SquareKind.street || SquareKind.station || SquareKind.utility:
        final o = owner[sq];
        if (o == null) {
          phase = 'buy';
        } else if (o != p) {
          final r = rent(sq, dice![0] + dice![1]);
          if (r > 0) _charge(p, o, r, 'rent', sq);
        }
      case SquareKind.start || SquareKind.jail || SquareKind.rest:
        break;
    }
  }

  void _chance(int p) {
    if (_deck.isEmpty) _deck.addAll(List.generate(kChanceCards, (i) => i)..shuffle(_rng));
    final c = card = _deck.removeLast();
    _log('card', p, {'c': c});
    _card(p, c);
  }

  void _card(int p, int c) {
    switch (c) {
      case 0:
        cash[p] += 50;
      case 1:
        cash[p] += 100;
      case 2:
        cash[p] += 150;
      case 3:
        cash[p] += 20;
      case 4:
        _charge(p, null, 50, 'card');
      case 5:
        _charge(p, null, 100, 'card');
      case 6:
        _charge(p, null, 30, 'card');
      case 7:
        _goTo(p, 0);
      case 8:
        _arrest(p);
      case 9:
        keys[p]++;
      case 10:
        for (final o in _alive.toList()) {
          if (o != p) _charge(o, p, 25, 'card');
        }
      case 11:
        for (final o in _alive.toList()) {
          if (o != p) _charge(p, o, 25, 'card');
        }
      case 12:
        var n = 0;
        for (final s in owned(p)) {
          final l = level[s] ?? 0;
          n += l == 5 ? 100 : l * 25;
        }
        if (n > 0) _charge(p, null, n, 'card');
      case 13:
        var sq = pos[p];
        do {
          sq = (sq + 1) % kBoardSize;
        } while (kSquares[sq].kind != SquareKind.station);
        _goTo(p, sq);
      case 14:
        pos[p] = (pos[p] - 3 + kBoardSize) % kBoardSize;
        _land(p);
      case 15:
        _goTo(p, kBoardSize - 1);
    }
  }

  /// [to] is null for the bank.
  void _charge(int p, int? to, int n, String why, [int? sq]) {
    if (cash[p] < n || debts.any((d) => d.from == p)) {
      debts.add(Debt(p, to, n));
      _log('owe', p, {'to': to, 'n': n});
      return;
    }
    cash[p] -= n;
    if (to != null) cash[to] += n;
    _log('pay', p, {'to': to, 'n': n, 'why': why, 's': sq});
  }

  /// Pays debts as soon as the money is there.
  void _settle() {
    while (!over && debts.isNotEmpty && cash[debts.first.from] >= debts.first.amount) {
      final d = debts.removeAt(0);
      cash[d.from] -= d.amount;
      if (d.to != null) cash[d.to!] += d.amount;
      _log('pay', d.from, {'to': d.to, 'n': d.amount, 'why': 'debt', 's': null});
    }
  }

  // ---- Auctions ----

  int _following(int p, List<int> players) {
    var q = p;
    do {
      q = (q + 1) % playerCount;
    } while (!players.contains(q));
    return q;
  }

  void _nextBidder() {
    auction!.turn = _following(auction!.turn, auction!.players);
    _closeAuction();
  }

  void _closeAuction() {
    final a = auction!;
    if (a.players.isNotEmpty && !(a.players.length == 1 && a.leader == a.players.single)) return;
    final w = a.leader;
    if (w != null) {
      cash[w] -= a.bid;
      owner[a.square] = w;
      _log('won', w, {'s': a.square, 'n': a.bid});
    } else {
      _log('unsold', turn, {'s': a.square});
    }
    auction = null;
    _afterLanding();
  }

  // ---- Trading ----

  void _makeOffer(int p, Json m) {
    _need(debts.isEmpty && offer == null && p == turn && (phase == 'roll' || phase == 'end'));
    if (offersMade >= 5) {
      throw const GameError('Bu tur yeterince teklif yaptın.', 'You have made enough offers this turn.');
    }
    final to = _int(m['to'], 0, playerCount - 1);
    final give = _squares(m['give']), get = _squares(m['get']);
    final cashIn = _int(m['cash'], -(1 << 20), 1 << 20);
    _need(to != p && !out[to] && (give.isNotEmpty || get.isNotEmpty));
    _need(give.every((s) => canTrade(p, s)) && get.every((s) => canTrade(to, s)));
    _afford(p, cashIn > 0 ? cashIn : 0);
    if (cash[to] < -cashIn) {
      throw const GameError('Karşı tarafın o kadar parası yok.', 'The other player does not have that much.');
    }
    offersMade++;
    offer = LandOffer(p, to, give, get, cashIn);
  }

  void _answer(bool ok) {
    final o = offer!;
    offer = null;
    if (!ok) {
      _log('refuse', o.to, {'to': o.from});
      return;
    }
    if (cash[o.from] < o.cash || cash[o.to] < -o.cash) _illegal();
    cash[o.from] -= o.cash;
    cash[o.to] += o.cash;
    for (final s in o.give) {
      owner[s] = o.to;
    }
    for (final s in o.get) {
      owner[s] = o.from;
    }
    _log('trade', o.from, {'to': o.to, 'give': o.give, 'get': o.get, 'n': o.cash});
  }

  // ---- Leaving and winning ----

  void _leave(int p, int? creditor) {
    for (final s in owned(p)) {
      final l = level.remove(s) ?? 0;
      if (l > 0) cash[p] += l * kHouseCost[kSquares[s].group] ~/ 2;
      if (creditor != null) {
        owner[s] = creditor;
      } else {
        owner.remove(s);
        pledged.remove(s);
      }
    }
    if (creditor != null) {
      cash[creditor] += cash[p];
      keys[creditor] += keys[p];
    }
    cash[p] = 0;
    keys[p] = 0;
    jail[p] = 0;
    out[p] = true;
    debts = [
      for (final d in debts)
        if (d.from != p) (d.to == p ? Debt(d.from, null, d.amount) : d),
    ];
    if (offer?.from == p || offer?.to == p) offer = null;
    _log('out', p, {'to': creditor});
    if (_alive.length == 1) return _finish(_alive.single);
    final a = auction;
    if (a != null && a.players.contains(p)) {
      if (a.leader == p) {
        a
          ..leader = null
          ..bid = 0;
      }
      final next = a.players.length > 1 ? _following(p, a.players) : p;
      a.players.remove(p);
      if (a.turn == p) a.turn = next;
      _closeAuction();
    }
    if (p == turn && auction == null) _nextTurn();
  }

  void _nextTurn() {
    final next = _following(turn, _alive.toList());
    if (next <= turn) round++;
    if (round > kLastRound) {
      final best = _alive.reduce((a, b) => worth(b) > worth(a) ? b : a);
      return _finish(best);
    }
    turn = next;
    phase = 'roll';
    dice = null;
    card = null;
    again = false;
    _doubles = 0;
    offersMade = 0;
  }

  void _finish(int p) {
    phase = 'over';
    _winner = p;
    debts = [];
    offer = null;
    auction = null;
    _log('win', p, {'n': worth(p)});
  }

  @override
  Json view(int viewer) {
    Json strings(Map<int, int> m) => m.map((k, v) => MapEntry('$k', v));
    return {
      'n': playerCount,
      'cash': cash,
      'pos': pos,
      'jail': jail,
      'keys': keys,
      'out': out,
      'piece': piece,
      'owner': strings(owner),
      'level': strings(level),
      'pledged': pledged.toList(),
      'turn': turn,
      'phase': phase,
      'dice': dice,
      'again': again,
      'round': round,
      'offers': offersMade,
      'card': card,
      'auction': auction?.toJson(),
      'offer': offer?.toJson(),
      'debts': [for (final d in debts) d.toJson()],
      'winner': _winner,
      'over': over,
      'log': log,
    };
  }
}

class Auction {
  Auction(this.square, this.bid, this.leader, this.players, this.turn);
  factory Auction.fromJson(Json j) => Auction(
      j['s'] as int, j['bid'] as int, j['lead'] as int?, List<int>.from(j['in'] as List), j['turn'] as int);
  final int square;
  int bid;
  int? leader;

  /// Those still bidding.
  final List<int> players;
  int turn;
  Json toJson() => {'s': square, 'bid': bid, 'lead': leader, 'in': players, 'turn': turn};
}

class LandOffer {
  LandOffer(this.from, this.to, this.give, this.get, this.cash);
  factory LandOffer.fromJson(Json j) => LandOffer(
        j['from'] as int,
        j['to'] as int,
        List<int>.from(j['give'] as List),
        List<int>.from(j['get'] as List),
        j['cash'] as int,
      );
  final int from;
  final int to;
  final List<int> give;
  final List<int> get;

  /// Paid by [from]; negative when [from] receives money.
  final int cash;
  Json toJson() => {'from': from, 'to': to, 'give': give, 'get': get, 'cash': cash};
}

class Debt {
  Debt(this.from, this.to, this.amount);
  factory Debt.fromJson(Json j) => Debt(j['from'] as int, j['to'] as int?, j['n'] as int);
  final int from;
  final int? to;
  final int amount;
  Json toJson() => {'from': from, 'to': to, 'n': amount};
}
