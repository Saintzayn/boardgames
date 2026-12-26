import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../engine/game.dart';
import 'lan_code.dart';
import 'platform_io.dart' if (dart.library.js_interop) 'platform_web.dart' as platform;

/// What a game screen needs, whether the match is on one device or online.
abstract class GameSession extends ChangeNotifier {
  String get gameId;

  /// The latest state this device may see.
  Json get view;

  /// The seat whose point of view is shown; -1 for spectators.
  int get seat;
  List<String> get names;

  /// True when everyone plays on this device.
  bool get shared;
  bool online(int seat) => true;
  bool get isHost;

  void send(Json move, {int? as});
  void rematch();
  void backToLobby();

  /// Set by the screen to show rejected moves.
  void Function(GameError)? onError;
}

class LocalSession extends GameSession {
  LocalSession(this.gameId, this.names) {
    _start();
  }

  @override
  final String gameId;
  @override
  List<String> names;
  late Game _game;
  late Json _view;

  void _start() {
    _game = gameCatalog[gameId]!.create(names.length);
    _refresh();
  }

  void _refresh() {
    // Encoding and decoding keeps both modes on exactly the same data.
    _view = jsonDecode(jsonEncode(_game.view(seat))) as Json;
  }

  @override
  int get seat => _game.waitingFor.firstOrNull ?? 0;
  @override
  Json get view => _view;
  @override
  bool get shared => true;
  @override
  bool get isHost => true;

  @override
  void send(Json move, {int? as}) {
    try {
      _game.apply(as ?? seat, move);
    } on GameError catch (e) {
      onError?.call(e);
    }
    _refresh();
    notifyListeners();
  }

  @override
  void rematch() {
    names = [...names.skip(1), names.first];
    _start();
    notifyListeners();
  }

  @override
  void backToLobby() {}
}

enum LinkState { connecting, open, lost, closed }

class OnlineSession extends GameSession {
  OnlineSession._(this._url, this._hello, this.codes, this._hosting);

  final String _url;
  final Json _hello;

  /// Codes for this device's Wi-Fi room; empty in a server room.
  final List<String> codes;
  final bool _hosting;
  platform.Link? _link;
  LinkState state = LinkState.connecting;
  Json? room;
  Json? _view;
  Completer<void>? _entered;

  /// Lets the app keep one identity per device.
  static String newToken() {
    final r = Random.secure();
    return List.generate(24, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[r.nextInt(36)]).join();
  }

  static bool get canHost => platform.canHost;

  static Future<OnlineSession> host(String name, String token, String game) async {
    final codes = await platform.startHosting();
    final s = OnlineSession._(
      platform.hostUrl,
      {'t': 'create', 'name': name, 'token': token, 'game': game},
      codes,
      true,
    );
    return s._enter();
  }

  static Future<OnlineSession> create(String server, String name, String token, String game) =>
      OnlineSession._(
        server,
        {'t': 'create', 'name': name, 'token': token, 'game': game},
        const [],
        false,
      )._enter();

  /// A 7-character code is a friend's device on the same Wi-Fi; a 4-letter
  /// one is a room on the online server.
  static Future<OnlineSession> join(String code, String server, String name, String token) {
    final c = cleanCode(code);
    final lan = decodeLan(c);
    if (lan == null && (c.length != 4 || server.isEmpty)) {
      throw const GameError('Kod hatalı görünüyor.', 'That code does not look right.');
    }
    return OnlineSession._(
      lan == null ? server : 'ws://${lan.$1}:${lan.$2}',
      {'t': 'join', 'code': c, 'name': name, 'token': token},
      lan == null ? const [] : [c],
      false,
    )._enter();
  }

  Future<OnlineSession> _enter() async {
    _entered = Completer<void>();
    try {
      await _connect();
      await _entered!.future.timeout(const Duration(seconds: 6));
    } on GameError {
      close();
      rethrow;
    } catch (_) {
      close();
      throw const GameError(
        'Bağlanılamadı. Kodu ve aynı Wi-Fi ağında olduğunuzu kontrol edin.',
        'Could not connect. Check the code and that you are on the same Wi-Fi.',
      );
    }
    return this;
  }

  Future<void> _connect() async {
    _link = await platform.Link.open(_url, _onText, _onClosed);
    if (state == LinkState.closed) {
      _link!.close();
      return;
    }
    state = LinkState.open;
    _raw(_hello);
  }

  void _onText(String text) {
    if (state == LinkState.closed) return;
    final msg = jsonDecode(text) as Json;
    switch (msg['t']) {
      case 'room':
        room = msg;
        if (msg['playing'] != true) _view = null;
        // After a drop, come back to this room instead of making a new one.
        _hello['t'] = 'join';
        _hello['code'] = msg['code'];
        if (_entered?.isCompleted == false) _entered!.complete();
      case 'state':
        _view = msg['view'] as Json;
      case 'error':
        final e = GameError(msg['tr'] as String, msg['en'] as String);
        if (_entered?.isCompleted == false) {
          _entered!.completeError(e);
        } else {
          onError?.call(e);
        }
    }
    notifyListeners();
  }

  Future<void> _onClosed() async {
    _link = null;
    if (state == LinkState.closed || _entered?.isCompleted != true) return;
    state = LinkState.lost;
    notifyListeners();
    while (state == LinkState.lost) {
      await Future<void>.delayed(const Duration(seconds: 2));
      if (state != LinkState.lost) return;
      try {
        await _connect();
        notifyListeners();
      } catch (_) {
        // Keep trying until the player leaves.
      }
    }
  }

  void _raw(Json m) {
    try {
      _link?.send(jsonEncode(m));
    } catch (_) {
      // The link just dropped; _onClosed reconnects.
    }
  }

  String get code => codes.firstOrNull ?? room!['code'] as String;
  bool get playing => room?['playing'] == true && _view != null;
  List<Json> get members => [for (final m in room!['members'] as List) m as Json];

  @override
  String get gameId => room!['game'] as String;
  @override
  Json get view => _view!;
  @override
  int get seat => room!['seat'] as int;
  @override
  List<String> get names => [for (final s in room!['seats'] as List) (s as Json)['name'] as String];
  @override
  bool online(int seat) => ((room!['seats'] as List)[seat] as Json)['on'] as bool;
  @override
  bool get shared => false;
  @override
  bool get isHost {
    final me = room!['me'] as int;
    return me >= 0 && members[me]['host'] == true;
  }

  @override
  void send(Json move, {int? as}) => _raw({'t': 'move', 'm': move});
  @override
  void rematch() => _raw({'t': 'again'});
  @override
  void backToLobby() => _raw({'t': 'lobby'});
  void start() => _raw({'t': 'start'});
  void chooseGame(String id) => _raw({'t': 'game', 'id': id});
  void moveUp(int member) => _raw({'t': 'up', 'i': member});

  void close() {
    if (state == LinkState.closed) return;
    state = LinkState.closed;
    _raw({'t': 'leave'});
    _link?.close();
    if (_hosting) unawaited(platform.stopHosting());
  }
}
