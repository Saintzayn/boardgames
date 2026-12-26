import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Gives every picture in the app the same hand: chipped, faceted surfaces
/// under a warm light from the upper left. Small words stay clean.
abstract final class Retro {
  static List<(Float64List, TextPainter, Offset)>? _words;
  static ui.Image? _grain;

  /// [facets] is how strongly the surface is broken up.
  static void paint(Canvas c, Size s, void Function(Canvas, Size) draw, {double facets = .4}) {
    if (!s.isFinite || s.isEmpty || _words != null || s.shortestSide < 56) {
      draw(c, s);
      return;
    }
    final words = _words = [];
    final rec = ui.PictureRecorder();
    try {
      draw(Canvas(rec), s);
    } finally {
      _words = null;
    }
    final pic = rec.endRecording();
    final all = Offset.zero & s;
    c.saveLayer(all.inflate(30), Paint());
    c.drawPicture(pic);
    if (facets > 0) {
      c.drawRect(
          all,
          Paint()
            ..blendMode = BlendMode.srcATop
            ..color = Color.fromRGBO(0, 0, 0, facets)
            ..shader = ImageShader(_grain ??= _makeGrain(), TileMode.repeated, TileMode.repeated,
                Matrix4.diagonal3Values(.5, .5, 1).storage,
                filterQuality: FilterQuality.medium));
    }
    c.drawRect(
        all,
        Paint()
          ..blendMode = BlendMode.srcATop
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x1FFFF0C8), Color(0x00FFFFFF), Color(0x291A1430)],
            stops: [0, .45, 1],
          ).createShader(all));
    c.restore();
    for (final (m, t, o) in words) {
      c.save();
      c.transform(m);
      t.paint(c, o);
      c.restore();
    }
  }

  /// Paints text; small words wait until the surface is done.
  static void text(Canvas c, TextPainter t, Offset o, double size) {
    final w = _words;
    w == null || size > 26 ? t.paint(c, o) : w.add((c.getTransform(), t, o));
  }

  /// A tile of crooked triangles, each a little lighter or darker.
  static ui.Image _makeGrain() {
    const n = 12, cell = 64.0, size = n * cell;
    final rng = Random(11);
    final shift = [
      for (var i = 0; i < n * n; i++) Offset(rng.nextDouble() - .5, rng.nextDouble() - .5) * cell * .75,
    ];
    Offset at(int x, int y) => Offset(x * cell, y * cell) + shift[(y % n) * n + x % n];
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final a = at(x, y), b = at(x + 1, y), d = at(x, y + 1), e = at(x + 1, y + 1);
        for (final t in (x + y).isEven
            ? [
                [a, b, d],
                [b, e, d]
              ]
            : [
                [a, b, e],
                [a, e, d]
              ]) {
          final v = rng.nextDouble() * 2 - 1;
          final paint = Paint()
            ..isAntiAlias = false
            ..color = v > 0 ? Color.fromRGBO(255, 244, 214, v * .16) : Color.fromRGBO(24, 16, 40, -v * .18);
          // Drawn again on the far side, so that the tile has no seams.
          for (final by in const [Offset.zero, Offset(-size, 0), Offset(0, -size), Offset(-size, -size)]) {
            c.drawPath(Path()..addPolygon([for (final q in t) q + by], true), paint);
          }
        }
      }
    }
    final pic = rec.endRecording();
    final img = pic.toImageSync(size.toInt(), size.toInt());
    pic.dispose();
    return img;
  }
}
