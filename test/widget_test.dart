import 'package:boardgames/main.dart';
import 'package:boardgames/ui/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('the home screen lists every game', (tester) async {
    tester.view
      ..physicalSize = const Size(1400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app.turkish = false;
    await tester.pumpWidget(const BoardgamesApp());
    expect(find.text('Chess'), findsOneWidget);
    expect(find.text('Turkish Draughts'), findsOneWidget);
    expect(find.text('Colony'), findsOneWidget);
  });
}
