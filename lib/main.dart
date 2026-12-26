import 'package:flutter/material.dart';

import 'ui/app_state.dart';
import 'ui/home.dart';
import 'ui/theme.dart';

void main() {
  runApp(const BoardgamesApp());
}

class BoardgamesApp extends StatelessWidget {
  const BoardgamesApp({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) => MaterialApp(
      title: 'Boardgames',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // Very large system fonts would push the boards off a phone screen.
      builder: (context, child) => MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: child!),
      home: const HomeScreen(),
    ),
  );
}
