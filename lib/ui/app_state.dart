import 'package:flutter/foundation.dart';

import '../net/platform_io.dart' if (dart.library.js_interop) '../net/platform_web.dart' as platform;
import '../net/session.dart';

/// The online server every copy of the app uses, e.g.
/// 'my-server.onrender.com'. Empty hides internet rooms; the address in
/// Settings, when there is one, comes first.
const String kDefaultServer = 'boardgames-8w7n.onrender.com';

/// Settings remembered on this device.
class AppState extends ChangeNotifier {
  AppState() {
    final s = platform.loadSettings();
    name = s['name'] as String? ?? '';
    server = s['server'] as String? ?? '';
    token = s['token'] as String? ?? OnlineSession.newToken();
    turkish = s['tr'] as bool? ?? PlatformDispatcher.instance.locale.languageCode == 'tr';
  }

  String name = '';
  String server = '';
  String token = '';
  bool turkish = true;

  void update({String? name, String? server, bool? turkish}) {
    this.name = name ?? this.name;
    this.server = server ?? this.server;
    this.turkish = turkish ?? this.turkish;
    platform.saveSettings({'name': this.name, 'server': this.server, 'token': token, 'tr': this.turkish});
    notifyListeners();
  }

  /// The online server as a WebSocket address, or '' when none is set.
  String get serverUrl {
    final s = (server.trim().isEmpty ? kDefaultServer : server.trim()).replaceFirst(RegExp('^http'), 'ws');
    if (s.isEmpty || s.startsWith('ws')) return s;
    return RegExp(r'^[\d.]+(:\d+)?$|^localhost').hasMatch(s) ? 'ws://$s' : 'wss://$s';
  }
}

final AppState app = AppState();

/// Picks the text for the current language.
String tx(String tr, String en) => app.turkish ? tr : en;

String gameName(String id) => switch (id) {
  'chess' => tx('Satranç', 'Chess'),
  'checkers' => tx('Dama', 'Checkers'),
  _ => tx('Koloni', 'Colony'),
};
