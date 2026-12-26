import 'package:flutter/material.dart';

const Color kTable = Color(0xFF2C3536);
const Color kTableDeep = Color(0xFF20282A);
const Color kPanel = Color(0xFF3B4846);
const Color kLine = Color(0xFF8C7A52);
const Color kPaper = Color(0xFFEFE4C8);
const Color kInk = Color(0xFF231C20);
const Color kMuted = Color(0xFFBDB89C);

/// Menu tiles, and the softer text that is readable on them.
const Color kTile = Color(0xFF4B5B55);
const Color kSoft = Color(0xFFDAD3B6);
const Color kSun = Color(0xFFE5AE42);
const Color kCoral = Color(0xFFD9614A);

/// Everything is cut from stone and board: corners are barely rounded.
BorderRadius cut(double r) => BorderRadius.circular(r > 40 ? r : r.clamp(0, 4).toDouble());

/// The bronze rim around panels and tiles.
const BorderSide kBronze = BorderSide(color: kLine, width: 2);

const List<Color> kSeatColors = [
  Color(0xFFD8433B),
  Color(0xFF2F74D0),
  Color(0xFFF7F4EA),
  Color(0xFF7A3FB0),
  Color(0xFFF08A24),
  Color(0xFFE667A8),
];

const TextStyle kDisplay = TextStyle(
  fontFamily: 'Texturina',
  fontFamilyFallback: ['Figtree'],
  fontWeight: FontWeight.w700,
  color: kPaper,
  height: 1.05,
  letterSpacing: 0,
  fontFeatures: [FontFeature.liningFigures()],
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
  const shape = BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6)));
  const label = TextStyle(
      fontFamily: 'Texturina',
      fontFamilyFallback: ['Figtree'],
      fontWeight: FontWeight.w700,
      fontSize: 16,
      fontFeatures: [FontFeature.liningFigures()]);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Figtree',
    scaffoldBackgroundColor: kTable,
    splashFactory: InkRipple.splashFactory,
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        shape: shape,
        side: const BorderSide(color: Color(0xFFFFDD8F), width: 1.5),
        minimumSize: const Size(48, 46),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        textStyle: label,
        disabledBackgroundColor: const Color(0xFF46524F),
        disabledForegroundColor: const Color(0xFF9A9A86),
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
        borderRadius: cut(10),
        borderSide: const BorderSide(color: kLine),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: cut(10),
        borderSide: const BorderSide(color: kSun, width: 2),
      ),
      border: OutlineInputBorder(borderRadius: cut(10)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: kPanel,
      shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10)), side: kBronze),
      titleTextStyle: kDisplay.copyWith(fontSize: 24),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: kPanel,
      shape: BeveledRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(12)), side: kBronze),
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
