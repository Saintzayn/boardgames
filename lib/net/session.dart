import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../engine/game.dart';
import 'bots.dart';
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
  bool isBot(int seat) => false;

  /// Whether there is a room to go back to after the match.
  bool get hasRoom => false;
  bool get isHost;

  void send(Json move, {int? as});
  void rematch();
  void backToLobby();

  /// Set by the screen to show rejected moves.
  void Function(GameError)? onError;
}

/// Everyone on this device, or one person against bots.
class LocalSession extends GameSession {
  LocalSession(this.gameId, this.names, {this.levels = const {}, this.language = 'en'}) {
    _start();
  }

  @override
  final String gameId;
  @override
  List<String> names;

  /// Bot seats and their difficulty.
  Map<int, int> levels;
  final String language;
  late Game _game;
  late Json _view;
  late BotDriver _bots;

  void _start() {
    _game = gameCatalog[gameId]!.create(names.length, language);
    _bots = BotDriver(gameId, _game, levels, _changed);
    _refresh();
    _bots.poke();
  }

  void _refresh() {
    // Encoding and decoding keeps both modes on exactly the same data.
    _view = jsonDecode(jsonEncode(_game.view(seat))) as Json;
  }

  void _changed() {
    _refresh();
    notifyListeners();
  }

  @override
  int get seat => shared
      ? _game.waitingFor.firstOrNull ?? 0
      : [for (var i = 0; i < names.length; i++) i].firstWhere((i) => !levels.containsKey(i));
  @override
  Json get view => _view;
  @override
  bool get shared => levels.isEmpty;
  @override
  bool isBot(int seat) => levels.containsKey(seat);
  @override
  bool get isHost => true;

  @override
  void send(Json move, {int? as}) {
    try {
      _game.apply(as ?? seat, move);
    } on GameError catch (e) {
      onError?.call(e);
    }
    _changed();
    _bots.poke();
  }

  @override
  void rematch() {
    _bots.stop();
    // Whoever went first goes last next time.
    final k = gameCatalog[gameId]!.shift(names.length);
    names = [...names.skip(k), ...names.take(k)];
    levels = levels.map((s, l) => MapEntry((s - k + names.length) % names.length, l));
    _start();
    notifyListeners();
  }

  @override
  void backToLobby() {}

  void close() => _bots.stop();
}

enum LinkState { connecting, open, lost, gone, closed }

class OnlineSession extends GameSession {
  OnlineSession._(this._url, this._hello, this.lanCode, this._hosting);

  final String _url;
  final Json _hello;

  /// The code of a Wi-Fi room; null in a room on the online server.
  final String? lanCode;
  final bool _hosting;
  platform.Link? _link;
  LinkState state = LinkState.connecting;
  Json? room;
  Json? _view;
  Completer<void>? _entered;
  Timer? _keepAlive;

  /// Lets the app keep one identity per device.
  static String newToken() {
    final r = Random.secure();
    return List.generate(24, (_) => 'abcdefghijklmnopqrstuvwxyz0123456789'[r.nextInt(36)]).join();
  }

  static bool get canHost => platform.canHost;

  static Future<OnlineSession> host(String name, String token, String game) async {
    final code = await platform.startHosting();
    final s = OnlineSession._(
      platform.hostUrl,
      {'t': 'create', 'name': name, 'token': token, 'game': game},
      code,
      true,
    );
    return s._enter();
  }

  static Future<OnlineSession> create(String server, String name, String token, String game) =>
      OnlineSession._(
        server,
        {'t': 'create', 'name': name, 'token': token, 'game': game},
        null,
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
      lan == null ? null : c,
      false,
    )._enter();
  }

  Future<OnlineSession> _enter() async {
    _entered = Completer<void>();
    try {
      await (lanCode == null ? _wakeAndConnect() : _connect());
      await _entered!.future.timeout(const Duration(seconds: 6));
    } on GameError {
      close();
      rethrow;
    } catch (e) {
      close();
      final why = '$e'.replaceAll('\n', ' ');
      final detail = why.length > 160 ? why.substring(0, 160) : why;
      throw lanCode == null
          ? GameError(
              'İnternet sunucusuna ulaşılamadı. Biraz sonra tekrar dene.\nAyrıntı: $detail',
              'Could not reach the online server. Try again in a moment.\nDetails: $detail',
            )
          : const GameError(
              'Bağlanılamadı. Kodu ve aynı Wi-Fi ağında olduğunuzu kontrol edin.',
              'Could not connect. Check the code and that you are on the same Wi-Fi.',
            );
    }
    return this;
  }

  /// A free online server sleeps when nobody plays and needs about a minute
  /// to wake up, so keep trying for a while.
  Future<void> _wakeAndConnect() async {
    final deadline = DateTime.now().add(const Duration(seconds: 100));
    while (true) {
      try {
        return await _connect();
      } catch (e) {
        // Waiting does not help against a certificate that is not trusted.
        if (DateTime.now().isAfter(deadline) || '$e'.contains('CERTIFICATE')) rethrow;
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  Future<void> _connect() async {
    _link = await platform.Link.open(_url, _onText, _onClosed);
    if (state == LinkState.closed) {
      _link!.close();
      return;
    }
    state = LinkState.open;
    _raw(_hello);
    // Long thinking must not look like an empty room to the server's host.
    _keepAlive ??=
        lanCode == null ? Timer.periodic(const Duration(minutes: 2), (_) => _raw({'t': 'ping'})) : null;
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
        } else if (msg['gone'] == true) {
          state = LinkState.gone; // the server restarted and forgot the room
        } else {
          onError?.call(e);
        }
    }
    notifyListeners();
  }

  Future<void> _onClosed() async {
    _link = null;
    if (state == LinkState.closed || state == LinkState.gone || _entered?.isCompleted != true) return;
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

  String get code => lanCode ?? room!['code'] as String;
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
  bool isBot(int seat) => ((room!['seats'] as List)[seat] as Json)['bot'] != null;
  @override
  bool get hasRoom => true;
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
  void start(String language) => _raw({'t': 'start', 'lang': language});
  void chooseGame(String id) => _raw({'t': 'game', 'id': id});
  void addBot(int level) => _raw({'t': 'bot', 'level': level});
  void setLevel(int member, int level) => _raw({'t': 'level', 'i': member, 'level': level});
  void removeBot(int member) => _raw({'t': 'kick', 'i': member});
  void moveUp(int member) => _raw({'t': 'up', 'i': member});

  void close() {
    if (state == LinkState.closed) return;
    state = LinkState.closed;
    _keepAlive?.cancel();
    _raw({'t': 'leave'});
    _link?.close();
    if (_hosting) unawaited(platform.stopHosting());
  }
}
