import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../engine/game.dart';
import 'hub.dart';
import 'lan_code.dart';

class _SocketPeer implements Peer {
  _SocketPeer(this.ws);
  final WebSocket ws;
  @override
  void send(Json message) {
    try {
      ws.add(jsonEncode(message));
    } catch (_) {
      // The socket is closing; onDone will tell the hub.
    }
  }
}

/// A WebSocket front for [Hub]. The app runs one when you host a room;
/// `dart run bin/server.dart` runs the same thing on its own.
class GameServer {
  GameServer._(this._http, this.hub) {
    _http.listen(_accept);
    _timer = Timer.periodic(const Duration(minutes: 5), (_) => hub.sweep());
  }

  final HttpServer _http;
  final Hub hub;
  final Set<WebSocket> _sockets = {};
  late final Timer _timer;

  int get port => _http.port;

  static Future<GameServer> start({int? port, String? fixedCode}) async {
    Object? failure;
    for (final p in port != null ? [port] : [for (var i = 0; i < 8; i++) kBasePort + i]) {
      try {
        final http = await HttpServer.bind(InternetAddress.anyIPv4, p);
        return GameServer._(http, Hub(fixedCode: fixedCode));
      } on SocketException catch (e) {
        failure = e;
      }
    }
    throw failure!;
  }

  Future<void> _accept(HttpRequest req) async {
    if (!WebSocketTransformer.isUpgradeRequest(req)) {
      req.response.write('boardgames');
      await req.response.close();
      return;
    }
    final WebSocket ws;
    try {
      ws = await WebSocketTransformer.upgrade(req);
    } catch (_) {
      return;
    }
    ws.pingInterval = const Duration(seconds: 8);
    _sockets.add(ws);
    final peer = _SocketPeer(ws);
    ws.listen(
      (data) {
        if (data is! String || data.length > 8192) return;
        Object? msg;
        try {
          msg = jsonDecode(data);
        } on FormatException {
          return;
        }
        if (msg is Map<String, dynamic>) hub.onMessage(peer, msg);
      },
      onDone: () {
        _sockets.remove(ws);
        hub.onClose(peer);
      },
      onError: (_) {},
    );
  }

  Future<void> stop() async {
    _timer.cancel();
    for (final s in _sockets.toList()) {
      unawaited(s.close());
    }
    await _http.close(force: true);
  }

  /// This device's addresses, most likely one first. Virtual adapters
  /// (VirtualBox, Hyper-V, emulators) go last: friends cannot reach those.
  static Future<List<String>> addresses() async {
    final found = <(int, String)>[];
    for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4)) {
      final n = i.name.toLowerCase();
      for (final a in i.addresses) {
        if (a.isLoopback || a.isLinkLocal) continue;
        var score = 0;
        if (RegExp('virtual|vmware|vethernet|hyper-v|docker|wsl|vpn|tun|tap|rmnet|ccmni').hasMatch(n) ||
            a.address.startsWith('192.168.56.')) {
          score += 100;
        }
        if (!RegExp('wi-?fi|wlan|wireless|kablosuz|^ap|en0').hasMatch(n)) score += 10;
        if (!a.address.startsWith('192.168.')) score += 1;
        found.add((score, a.address));
      }
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    return [for (final f in found) f.$2];
  }
}
