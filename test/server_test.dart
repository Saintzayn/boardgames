import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:boardgames/engine/game.dart';
import 'package:boardgames/net/lan_code.dart';
import 'package:boardgames/net/platform_io.dart';
import 'package:boardgames/net/server.dart';
import 'package:flutter_test/flutter_test.dart';

class Client {
  Client(this.ws) {
    ws.listen((d) => inbox.add(jsonDecode(d as String) as Json));
  }
  final WebSocket ws;
  final List<Json> inbox = [];

  static Future<Client> open(int port) async => Client(await WebSocket.connect('ws://127.0.0.1:$port'));

  void send(Json m) => ws.add(jsonEncode(m));

  /// Waits for the next message matching [test] and drops everything before it.
  Future<Json> next(bool Function(Json) test) async {
    for (var i = 0; i < 300; i++) {
      final at = inbox.indexWhere(test);
      if (at >= 0) {
        final m = inbox[at];
        inbox.removeRange(0, at + 1);
        return m;
      }
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
    throw TimeoutException('no message');
  }

  Future<Json> type(String t) => next((m) => m['t'] == t);
}

Json hello(String type, String name, {String code = '', String game = 'chess'}) => {
  't': type,
  'name': name,
  'token': 'token-of-$name',
  'code': code,
  'game': game,
};

void main() {
  test('Wi-Fi codes survive a round trip and sloppy typing', () {
    for (final (ip, port) in [('192.168.1.34', 47470), ('10.0.0.7', 47473), ('255.255.255.255', 47477)]) {
      final code = encodeLan(ip, port);
      expect(code.length, 7);
      expect(decodeLan(' ${prettyCode(code).toLowerCase()} '), (ip, port));
    }
    expect(decodeLan('ABC'), null);
  });

  test('a room can be joined, played and rejoined, and enforces turns', () async {
    final server = await GameServer.start(port: 0);
    final a = await Client.open(server.port), b = await Client.open(server.port);
    a.send(hello('create', 'Ayse', game: 'colony'));
    final code = (await a.type('room'))['code'] as String;
    b.send(hello('join', 'Mert', code: code));
    expect(((await b.type('room'))['members'] as List).length, 2);

    b.send({'t': 'start'});
    expect((await b.type('error'))['en'], 'Only the host can do that.');
    a.send({'t': 'start'});
    final va = await a.type('state'), vb = await b.type('state');
    expect(((va['view'] as Json)['hands'] as List)[1], null);
    expect(((vb['view'] as Json)['hands'] as List)[0], null);

    b.send({
      't': 'move',
      'm': {'a': 'settle', 'v': 0},
    });
    expect((await b.type('error'))['en'], 'It is not your turn.');
    a.send({
      't': 'move',
      'm': {'a': 'settle', 'v': 0},
    });
    await b.next((m) => m['t'] == 'state' && ((m['view'] as Json)['settlements'] as Map).isNotEmpty);

    // Nonsense must not break the room.
    b.ws.add('not json');
    b.send({'t': 'move', 'm': 5});
    expect((await b.type('error'))['en'], 'Invalid request.');

    await b.ws.close();
    await a.next((m) => m['t'] == 'room' && ((m['seats'] as List)[1] as Json)['on'] == false);
    final b2 = await Client.open(server.port);
    b2.send(hello('join', 'Mert', code: code));
    expect((await b2.type('room'))['seat'], 1);
    expect((await b2.type('state'))['game'], 'colony');
    await server.stop();
  });

  test('the app can host on this device', () async {
    await startHosting();
    final port = int.parse(hostUrl.split(':').last);
    final host = await Client.open(port), guest = await Client.open(port);
    host.send(hello('create', 'Ev', game: 'checkers'));
    expect((await host.type('room'))['game'], 'checkers');
    guest.send(hello('join', 'Misafir'));
    expect(((await guest.type('room'))['members'] as List).length, 2);
    await stopHosting();
  });
}
