import 'dart:io';

import 'package:boardgames/net/server.dart';

/// Runs the online server: `dart run bin/server.dart [port]` (default 8080).
Future<void> main(List<String> args) async {
  final port = int.parse(args.firstOrNull ?? Platform.environment['PORT'] ?? '8080');
  final server = await GameServer.start(port: port);
  stdout.writeln('boardgames server is running on port ${server.port}');
}
