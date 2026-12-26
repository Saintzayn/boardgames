import 'package:boardgames/main.dart';
import 'package:boardgames/ui/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a mistyped server address falls back to the default', () {
    expect(serverAddress('asd', 'x.example.com'), 'wss://x.example.com');
    expect(serverAddress('', 'x.example.com'), 'wss://x.example.com');
    expect(serverAddress(' https://My.example.com/ ', 'x.example.com'), 'wss://my.example.com');
    expect(serverAddress('192.168.1.5:8080', 'x.example.com'), 'ws://192.168.1.5:8080');
  });

  testWidgets('the home screen lists every game', (tester) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app.turkish = false;
    await tester.pumpWidget(const BoardgamesApp());
    expect(find.text('Chess'), findsOneWidget);
    expect(find.text('Checkers'), findsOneWidget);
    expect(find.text('Colony'), findsOneWidget);

    await tester.tap(find.text('TR'));
    await tester.pumpAndSettle();
    expect(find.text('Satranç'), findsOneWidget);
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Chess'), findsOneWidget);
  });
}
