import 'dart:async';
import 'dart:js_interop';

/// Browsers can join rooms but cannot host them.
const bool canHost = false;

@JS('WebSocket')
extension type _Ws._(JSObject _) implements JSObject {
  external _Ws(String url);
  external void send(String data);
  external void close();
  external set onopen(JSFunction f);
  external set onclose(JSFunction f);
  external set onmessage(JSFunction f);
}

extension type _Msg._(JSObject _) implements JSObject {
  external JSAny? get data;
}

class Link {
  Link._(this._ws);
  final _Ws _ws;

  static Future<Link> open(String url, void Function(String) onText, void Function() onClosed) {
    final done = Completer<Link>();
    final ws = _Ws(url);
    ws.onopen = (() => done.complete(Link._(ws))).toJS;
    ws.onmessage = ((_Msg m) {
      final d = m.data;
      if (d.isA<JSString>()) onText((d! as JSString).toDart);
    }).toJS;
    ws.onclose = (() {
      if (done.isCompleted) {
        onClosed();
      } else {
        done.completeError(StateError('connection failed'));
      }
    }).toJS;
    return done.future;
  }

  void send(String s) => _ws.send(s);
  void close() => _ws.close();
}

Future<List<String>> startHosting() async => throw UnsupportedError('hosting');
String get hostUrl => '';
Future<void> stopHosting() async {}

Map<String, dynamic> loadSettings() => {};
void saveSettings(Map<String, dynamic> s) {}
