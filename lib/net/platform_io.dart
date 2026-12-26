import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../engine/game.dart';
import 'lan_code.dart';
import 'server.dart';
import 'web_roots.dart';

const bool canHost = true;

class Link {
  Link._(this._ws, void Function(String) onText, void Function() onClosed) {
    _ws.pingInterval = const Duration(seconds: 8);
    _ws.listen(
      (d) {
        if (d is String) onText(d);
      },
      onDone: onClosed,
      onError: (_) {},
    );
  }
  final WebSocket _ws;

  static Future<Link> open(String url, void Function(String) onText, void Function() onClosed) async {
    final client = HttpClient(context: _webContext)..connectionTimeout = const Duration(seconds: 5);
    final ws = await WebSocket.connect(url, customClient: client).timeout(const Duration(seconds: 6));
    return Link._(ws, onText, onClosed);
  }

  void send(String s) => _ws.add(s);
  void close() => unawaited(_ws.close());
}

/// The system's trusted roots plus our own copies of the common ones.
final SecurityContext _webContext = () {
  final c = SecurityContext(withTrustedRoots: true);
  for (final pem in kWebRoots) {
    try {
      c.setTrustedCertificatesBytes(utf8.encode(pem));
    } on TlsException {
      // The system already has this one.
    }
  }
  return c;
}();

GameServer? _server;

/// Starts hosting on this device and returns the code friends type in.
Future<String> startHosting() async {
  await stopHosting();
  final ip = await GameServer.lanAddress();
  if (ip == null) {
    throw const GameError('Bir Wi-Fi ağına bağlı değilsin.', 'You are not connected to a Wi-Fi network.');
  }
  final server = _server = await GameServer.start(fixedCode: 'LAN');
  return encodeLan(ip, server.port);
}

String get hostUrl => 'ws://127.0.0.1:${_server!.port}';

Future<void> stopHosting() async {
  final s = _server;
  _server = null;
  await s?.stop();
}

// Small settings file (name, language, server). On Android systemTemp is the
// app's own private folder.
File get _file => File('${Directory.systemTemp.path}/boardgames_settings.json');

Map<String, dynamic> loadSettings() {
  try {
    return jsonDecode(_file.readAsStringSync()) as Map<String, dynamic>;
  } catch (_) {
    return {};
  }
}

void saveSettings(Map<String, dynamic> s) {
  try {
    _file.writeAsStringSync(jsonEncode(s));
  } catch (_) {
    // Not being able to remember a name must never break the app.
  }
}
