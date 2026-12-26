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

  /// The address friends on the same Wi-Fi can reach, or null when there is
  /// none. PCs often have extra virtual adapters (VirtualBox, Hyper-V,
  /// emulators) that nobody else can reach, so ask the system first which
  /// adapter it really uses, and only then go by the adapter names.
  static Future<String?> lanAddress() async {
    final all = [
      for (final i in await NetworkInterface.list(type: InternetAddressType.IPv4))
        for (final a in i.addresses) (i.name, a.address),
    ];
    return pickAddress(all, all.length > 1 ? await _routeAddress() : null);
  }

  /// Chooses from (adapter name, address) pairs; [used] is the address the
  /// system uses to reach the internet, when known.
  static String? pickAddress(List<(String, String)> all, String? used) {
    final found = <(int, String)>[];
    for (final (name, ip) in all) {
      final n = name.toLowerCase();
      if (_virtual.hasMatch(n) || ip.startsWith('192.168.56.') || !_private.hasMatch(ip)) continue;
      if (ip == used) return ip;
      final wifi = RegExp('wi-?fi|wlan|wireless|kablosuz|^ap|en0').hasMatch(n);
      found.add(((wifi ? 0 : 10) + (ip.startsWith('192.168.') ? 0 : 1), ip));
    }
    found.sort((a, b) => a.$1.compareTo(b.$1));
    return found.firstOrNull?.$2;
  }

  static final _virtual = RegExp('virtual|vmware|vethernet|hyper-v|docker|wsl|vpn|tun|tap|rmnet|ccmni');
  static final _private = RegExp(r'^(10\.|192\.168\.|172\.(1[6-9]|2\d|3[01])\.)');

  /// Opens and closes a connection to a public address just to see which of
  /// this device's own addresses the system picks for it.
  static Future<String?> _routeAddress() async {
    try {
      final s = await Socket.connect('1.1.1.1', 443, timeout: const Duration(milliseconds: 1500));
      final ip = s.address.address;
      s.destroy();
      return ip;
    } catch (_) {
      return null; // no internet; the names decide
    }
  }
}
