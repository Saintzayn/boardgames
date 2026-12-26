import 'package:flutter/material.dart';

const Color kTable = Color(0xFF16333A);
const Color kTableDeep = Color(0xFF0F262C);
const Color kPanel = Color(0xFF21454D);
const Color kLine = Color(0xFF3A6069);
const Color kPaper = Color(0xFFF3F1E7);
const Color kInk = Color(0xFF14272C);
const Color kMuted = Color(0xFFA9C2C4);
const Color kSun = Color(0xFFF6B93B);
const Color kCoral = Color(0xFFE8604C);

const List<Color> kSeatColors = [Color(0xFFD8433B), Color(0xFF2F74D0), Color(0xFFF7F4EA), Color(0xFF7A3FB0)];

const TextStyle kDisplay = TextStyle(
  fontFamily: 'Bricolage',
  fontWeight: FontWeight.w800,
  color: kPaper,
  height: 1.05,
  letterSpacing: -0.5,
);

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kSun, brightness: Brightness.dark).copyWith(
    primary: kSun,
    onPrimary: kInk,
    surface: kPanel,
    onSurface: kPaper,
    onSurfaceVariant: kMuted,
    outline: kLine,
    error: kCoral,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(10));
  const label = TextStyle(fontFamily: 'Figtree', fontWeight: FontWeight.w600, fontSize: 15);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: kTable,
    splashFactory: InkRipple.splashFactory,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        textStyle: label,
        disabledBackgroundColor: const Color(0xFF2B525B),
        disabledForegroundColor: const Color(0xFF7E9CA0),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        shape: shape,
        foregroundColor: kPaper,
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        side: const BorderSide(color: kLine, width: 1.5),
        textStyle: label,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: kPaper, textStyle: label, shape: shape),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: kTableDeep,
      hintStyle: const TextStyle(color: kMuted),
      labelStyle: const TextStyle(color: kMuted),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: kLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: kSun, width: 2),
      ),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: kPanel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: kDisplay.copyWith(fontSize: 24),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: kPanel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: kPaper,
      contentTextStyle: TextStyle(fontFamily: 'Figtree', color: kInk, fontWeight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

void toast(BuildContext context, String text) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 3)));
}

/// A sheet that stays readable on phones and does not stretch on PCs.
Future<T?> showPanel<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 520),
  builder: (c) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(20, 22, 20, 20 + MediaQuery.viewInsetsOf(c).bottom),
      child: SingleChildScrollView(child: builder(c)),
    ),
  ),
);
