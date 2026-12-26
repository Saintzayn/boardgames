import 'dart:math';

import '../engine/bot.dart';
import '../engine/game.dart';
import 'bots.dart';

/// One connected device, whatever the transport is.
abstract class Peer {
  void send(Json message);
}

class Member {
  Member(this.name, this.token, this.peer, {this.bot});
  final String name;

  /// Secret kept by the device so it can take its seat back after a drop.
  final String token;
  Peer? peer;

  /// Difficulty when this member is a bot.
  int? bot;

  bool get present => peer != null || bot != null;
}

class Room {
  Room(this.code);
  final String code;
  final List<Member> members = [];
  String game = 'chess';
  Game? match;
  BotDriver? bots;
  String language = 'en';

  /// Members seated in the running match, by seat number.
  List<Member> seats = [];
  Member? host;
  DateTime emptySince = DateTime.now();

  GameInfo get info => gameCatalog[game]!;

  Json describe(Member m) => {
        't': 'room',
        'code': code,
        'game': game,
        'playing': match != null,
        'me': members.indexOf(m),
        'members': [
          for (final x in members) {'name': x.name, 'on': x.present, 'host': x == host, 'bot': x.bot},
        ],
        'seat': seats.indexOf(m),
        'seats': [
          for (final x in seats) {'name': x.name, 'on': x.present, 'bot': x.bot},
        ],
      };

  void broadcastRoom() {
    for (final m in members) {
      m.peer?.send(describe(m));
    }
  }

  void sendState(Member m) {
    final g = match;
    if (g != null) m.peer?.send({'t': 'state', 'game': game, 'view': g.view(seats.indexOf(m))});
  }

  void broadcastState() {
    members.forEach(sendState);
    pokeBots();
  }

  /// Bots only play while somebody is there to watch.
  void pokeBots() {
    if (members.any((m) => m.peer != null)) bots?.poke();
  }

  void endMatch() {
    bots?.stop();
    bots = null;
    match = null;
    seats = [];
  }

  /// The host keeps the role while connected; otherwise the next in line gets it.
  void fixHost() {
    if (host == null || !members.contains(host) || host!.peer == null) {
      host = members.where((m) => m.peer != null).firstOrNull ?? host;
    }
  }
}

/// Owns the rooms and is the only place where game state changes, so clients
/// cannot cheat: they send moves and receive only what their seat may see.
class Hub {
  Hub({this.fixedCode});

  /// Set when a player's own device hosts: there is one room with this code.
  final String? fixedCode;
  final Map<String, Room> rooms = {};
  final Map<Peer, (Room, Member)> _where = {};
  final Random _rng = Random.secure();

  static const _noRoom = GameError('Böyle bir oda yok.', 'There is no such room.');
  static const _botNames = [
    'Pixel',
    'Robo',
    'Turbo',
    'Nano',
    'Mega',
    'Gizmo',
    'Dino',
    'Kiwi',
    'Zigzag',
    'Mango',
  ];

  static int _level(Object? raw) => raw is int && raw >= 0 && raw < kBotLevels ? raw : 1;

  static const maxRooms = 500;
  static const maxMembers = 10;

  void onMessage(Peer peer, Json msg) {
    try {
      _handle(peer, msg);
    } on GameError catch (e) {
      peer.send({'t': 'error', 'tr': e.tr, 'en': e.en, 'gone': identical(e, _noRoom)});
    } catch (_) {
      peer.send({'t': 'error', 'tr': 'Geçersiz istek.', 'en': 'Invalid request.'});
    }
  }

  void onClose(Peer peer) {
    final at = _where.remove(peer);
    if (at == null) return;
    final (room, member) = at;
    if (member.peer == peer) member.peer = null;
    if (room.match == null) room.members.remove(member);
    _after(room);
  }

  /// Drops rooms nobody has been in for a while.
  void sweep([Duration idle = const Duration(minutes: 30)]) {
    final now = DateTime.now();
    rooms.removeWhere((_, r) {
      final dead = r.members.every((m) => m.peer == null) && now.difference(r.emptySince) > idle;
      if (dead) r.endMatch();
      return dead;
    });
  }

  void _after(Room room) {
    room.fixHost();
    if (room.members.every((m) => m.peer == null)) room.emptySince = DateTime.now();
    room.broadcastRoom();
  }

  String _newCode() {
    const letters = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
    while (true) {
      final c = List.generate(4, (_) => letters[_rng.nextInt(letters.length)]).join();
      if (!rooms.containsKey(c)) return c;
    }
  }

  void _handle(Peer peer, Json msg) {
    final type = msg['t'];
    if (type == 'create' || type == 'join') {
      if (_where.containsKey(peer)) return;
      return _enter(peer, msg, type == 'create');
    }
    final at = _where[peer];
    if (at == null) throw const GameError('Bir odada değilsin.', 'You are not in a room.');
    final (room, me) = at;

    void hostOnly() {
      if (room.host != me) {
        throw const GameError('Bunu yalnız oda sahibi yapabilir.', 'Only the host can do that.');
      }
    }

    switch (type) {
      case 'move':
        final g = room.match;
        if (g == null) throw const GameError('Oyun başlamadı.', 'The game has not started.');
        try {
          g.apply(room.seats.indexOf(me), (msg['m'] as Map).cast<String, dynamic>());
        } finally {
          room.broadcastState();
        }
      case 'bot':
        hostOnly();
        if (room.match != null || !room.info.bots) return;
        if (room.members.length >= maxMembers) throw const GameError('Oda dolu.', 'The room is full.');
        final name = _botNames.firstWhere((n) => room.members.every((m) => m.name != n), orElse: () => 'Bot');
        room.members.add(Member(name, '', null, bot: _level(msg['level'])));
        room.broadcastRoom();
      case 'level':
        hostOnly();
        final b = room.members[msg['i'] as int];
        if (room.match != null || b.bot == null) return;
        b.bot = _level(msg['level']);
        room.broadcastRoom();
      case 'kick':
        hostOnly();
        final i = msg['i'] as int;
        if (room.match != null || room.members[i].bot == null) return;
        room.members.removeAt(i);
        room.broadcastRoom();
      case 'game':
        hostOnly();
        if (room.match != null || !gameCatalog.containsKey(msg['id'])) return;
        room.game = msg['id'] as String;
        if (!room.info.bots) room.members.removeWhere((m) => m.bot != null);
        room.broadcastRoom();
      case 'up':
        // Seats are given in list order, so moving someone up reseats them.
        hostOnly();
        final i = msg['i'] as int;
        if (room.match != null || i < 1 || i >= room.members.length) return;
        room.members.insert(i - 1, room.members.removeAt(i));
        room.broadcastRoom();
      case 'start':
        hostOnly();
        if (room.match != null) return;
        final ready = room.members.where((m) => m.present).toList();
        if (ready.length < room.info.minPlayers) {
          throw GameError(
            'En az ${room.info.minPlayers} oyuncu gerekli.',
            'You need at least ${room.info.minPlayers} players.',
          );
        }
        room.seats = ready.take(room.info.maxPlayers).toList();
        room.language = msg['lang'] == 'tr' ? 'tr' : 'en';
        _begin(room);
      case 'again':
        hostOnly();
        if (room.match?.over != true) return;
        // Whoever went first goes last next time.
        final k = room.info.shift(room.seats.length);
        room.seats = [...room.seats.skip(k), ...room.seats.take(k)];
        _begin(room);
      case 'lobby': // also ends a match that is still going
        hostOnly();
        room.endMatch();
        room.members.removeWhere((m) => !m.present);
        room.broadcastRoom();
      case 'leave':
        _where.remove(peer);
        me.peer = null;
        if (!room.seats.contains(me)) room.members.remove(me);
        _after(room);
        peer.send({'t': 'left'});
    }
  }

  void _begin(Room room) {
    room.bots?.stop();
    final match = room.match = room.info.create(room.seats.length, room.language);
    room.bots = BotDriver(
        room.game,
        match,
        {
          for (final (i, m) in room.seats.indexed)
            if (m.bot != null) i: m.bot!,
        },
        room.broadcastState);
    room.broadcastRoom();
    room.broadcastState();
  }

  void _enter(Peer peer, Json msg, bool create) {
    var name = '${msg['name'] ?? ''}'.trim();
    if (name.isEmpty) throw const GameError('Bir isim yaz.', 'Enter a name.');
    if (name.length > 16) name = name.substring(0, 16);
    final token = '${msg['token'] ?? ''}';
    if (token.length < 8 || token.length > 64) {
      throw const GameError('Geçersiz istek.', 'Invalid request.');
    }
    Room? room;
    if (fixedCode != null) {
      room = rooms.putIfAbsent(fixedCode!, () => Room(fixedCode!));
    } else if (create) {
      sweep();
      if (rooms.length >= maxRooms) {
        throw const GameError('Sunucu dolu.', 'The server is full.');
      }
      final code = _newCode();
      room = rooms[code] = Room(code);
    } else {
      room = rooms['${msg['code'] ?? ''}'.toUpperCase()];
      if (room == null) throw _noRoom;
    }

    var member = room.members.where((m) => m.token == token).firstOrNull;
    if (member != null) {
      // Same device coming back: replace the old connection.
      final old = member.peer;
      if (old != null) _where.remove(old);
      member.peer = peer;
    } else {
      if (room.members.length >= maxMembers) {
        throw const GameError('Oda dolu.', 'The room is full.');
      }
      final base = name;
      for (var i = 2; room.members.any((m) => m.name == name); i++) {
        name = '$base $i';
      }
      member = Member(name, token, peer);
      room.members.add(member);
    }
    _where[peer] = (room, member);
    if (create && msg['game'] is String && gameCatalog.containsKey(msg['game']) && room.match == null) {
      room.game = msg['game'] as String;
    }
    _after(room);
    room.sendState(member);
    room.pokeBots();
  }
}
