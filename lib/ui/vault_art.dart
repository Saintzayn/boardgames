import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/vault.dart';
import 'art.dart';
import 'poly.dart';
import 'theme.dart';

/// Draws in a square of 100 by 100 around the middle, with an ink outline
/// that keeps every figure of the Dark Vault in one style.
class _Pen {
  _Pen(this.c);
  final Canvas c;
  static final _edge = Paint()
    ..color = kInk
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.4
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round;

  void path(Path p, int col) {
    c.drawPath(p, _edge);
    facet(c, p, Color(col));
  }

  void oval(double x, double y, double w, double h, int col) =>
      path(Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h)), col);
  void box(double l, double t, double r, double b, int col, [double round = 5]) =>
      path(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(l, t, r, b), Radius.circular(round))), col);
  void poly(List<double> p, int col) =>
      path(Path()..addPolygon([for (var i = 0; i < p.length; i += 2) Offset(p[i], p[i + 1])], true), col);

  /// The same shape left and right.
  void pair(void Function() draw) {
    draw();
    c.save();
    c.scale(-1, 1);
    draw();
    c.restore();
  }

  void line(List<double> p, int col, double w) {
    final path = Path()..moveTo(p[0], p[1]);
    for (var i = 2; i < p.length; i += 2) {
      path.lineTo(p[i], p[i + 1]);
    }
    curve(path, col, w);
  }

  void curve(Path p, int col, double w, {bool edge = true}) {
    Paint pen(Color x, double w) => Paint.from(_edge)
      ..color = x
      ..strokeWidth = w;
    if (edge) c.drawPath(p, pen(kInk, w + 3.4));
    if (w < 3) {
      c.drawPath(p, pen(Color(col), w));
      return;
    }
    c.drawPath(p, pen(Mesh.shade(Color(col), .05), w));
    c.drawPath(p.shift(Offset(-w * .12, -w * .14)), pen(Color(col), w * .68));
    c.drawPath(p.shift(Offset(-w * .22, -w * .24)), pen(Mesh.shade(Color(col), 1), w * .24));
  }

  void dot(double x, double y, double r, [int col = 0xFF14272C]) =>
      c.drawCircle(Offset(x, y), r, Paint()..color = Color(col));
  void eyes(double x, double y, double r, [int col = 0xFFF6B93B]) {
    for (final k in [-x, x]) {
      dot(k, y, r + 1.5);
      dot(k, y, r, col);
    }
  }

  void teeth(double y, double half, int n, [double h = 7]) {
    final w = 2 * half / n;
    for (var i = 0; i < n; i++) {
      final x = -half + i * w;
      c.drawPath(Path()..addPolygon([Offset(x, y), Offset(x + w, y), Offset(x + w / 2, y + h)], true),
          Paint()..color = const Color(0xFFFFFFFF));
    }
  }

  void skull(double y, double k, [int col = 0xFFEDE6D2]) {
    box(-15 * k, y + 8 * k, 15 * k, y + 32 * k, col, 6);
    oval(0, y, 54 * k, 46 * k, col);
    for (final x in [-11.0 * k, 11.0 * k]) {
      dot(x, y + 3 * k, 8 * k);
    }
    c.drawPath(
        Path()
          ..addPolygon([Offset(0, y + 9 * k), Offset(-4 * k, y + 17 * k), Offset(4 * k, y + 17 * k)], true),
        Paint()..color = kInk);
    for (final x in [-6.0 * k, 0.0, 6.0 * k]) {
      curve(
          Path()
            ..moveTo(x, y + 24 * k)
            ..lineTo(x, y + 31 * k),
          0xFF14272C,
          2.5 * k,
          edge: false);
    }
  }
}

void _in(Canvas c, Offset o, double s, void Function(_Pen) draw) {
  c.save();
  c.translate(o.dx, o.dy);
  c.scale(s / 100);
  draw(_Pen(c));
  c.restore();
}

/// What is behind a door; [d] is an index into [kDoors].
void drawDoorCard(Canvas c, int d, Offset o, double s) {
  final card = kDoors[d];
  if (card.kind != DoorKind.monster) {
    final (icon, col) = switch (card.effect) {
      'hurt' => (Icons.vertical_align_bottom, const Color(0xFFC94B3A)),
      'rust' => (Icons.cloud, const Color(0xFFB5682C)),
      'forget' => (Icons.blur_on, const Color(0xFF7A5AA6)),
      'steal' => (Icons.back_hand, const Color(0xFF3E4A63)),
      'burn' => (Icons.local_fire_department, const Color(0xFFE2762B)),
      'heal' => (Icons.water_drop, const Color(0xFF3A93C4)),
      'chest' => (Icons.inventory_2, const Color(0xFF9A6A35)),
      'gold' => (Icons.diamond, const Color(0xFFD9A21E)),
      _ => (Icons.menu_book, const Color(0xFF3F8A63)),
    };
    c.drawCircle(o, s * .42, Paint()..color = col);
    drawIcon(c, icon, o, s * .52, kPaper);
    return;
  }
  _in(c, o, s, (p) {
    switch (d) {
      case 0: // rat
        p.curve(
            Path()
              ..moveTo(24, 26)
              ..cubicTo(50, 30, 34, -6, 46, -14),
            0xFFD99A9A,
            4);
        p.oval(4, 14, 62, 44, 0xFF8C7B6E);
        p.oval(-10, -20, 20, 20, 0xFFC79A90);
        p.poly([-44, 6, -22, -16, -2, -10, -4, 14, -24, 18], 0xFF9B8A7C);
        p.dot(-44, 6, 4, 0xFFD96F6F);
        p.dot(-22, -2, 3.5);
        p.poly([-34, 14, -28, 16, -30, 24], 0xFFFFFFFF);
        p.oval(-14, 36, 16, 8, 0xFFC79A90);
        p.oval(18, 36, 16, 8, 0xFFC79A90);
      case 1: // bats
        void bat(double x, double y, double k) {
          p.c.save();
          p.c.translate(x, y);
          p.c.scale(k);
          p.pair(() => p.poly([4, -4, 24, -24, 46, -14, 40, 6, 30, 0, 22, 12, 14, 4, 4, 14], 0xFF5B4A7D));
          p.oval(0, 0, 22, 28, 0xFF7A67A3);
          p.pair(() => p.poly([3, -12, 10, -24, 11, -8], 0xFF7A67A3));
          p.eyes(5, -3, 2.6, 0xFFF25F4C);
          p.teeth(5, 5, 2, 5);
          p.c.restore();
        }
        bat(-18, -22, .62);
        bat(22, -4, .58);
        bat(-6, 24, .8);
      case 2: // slime
        p.path(
            Path()
              ..moveTo(-42, 38)
              ..cubicTo(-46, 6, -22, -2, -18, -24)
              ..cubicTo(-10, -44, 18, -38, 20, -16)
              ..cubicTo(26, 4, 46, 8, 42, 38)
              ..close(),
            0xFF62B24B);
        p.dot(-22, 22, 6, 0xFF9BD97F);
        p.dot(26, 24, 4, 0xFF9BD97F);
        p.dot(-10, -10, 9, 0xFFFFFFFF);
        p.dot(12, -6, 7, 0xFFFFFFFF);
        p.dot(-8, -9, 4);
        p.dot(13, -5, 3.5);
        p.curve(
            Path()
              ..moveTo(-12, 14)
              ..quadraticBezierTo(2, 24, 16, 12),
            0xFF14272C,
            4,
            edge: false);
      case 3: // mushroom
        p.box(-14, 0, 14, 40, 0xFFEFE3C6, 9);
        p.path(
            Path()
              ..moveTo(-44, 6)
              ..cubicTo(-42, -52, 42, -52, 44, 6)
              ..quadraticBezierTo(0, 16, -44, 6)
              ..close(),
            0xFF9C4FB0);
        for (final (x, y, r) in const [(-20.0, -14.0, 7.0), (6.0, -26.0, 8.0), (26.0, -6.0, 5.0)]) {
          p.dot(x, y, r, 0xFFE9C6F2);
        }
        p.eyes(6, 18, 2.5, 0xFF14272C);
        p.line([-5, 29, 5, 27], 0xFF14272C, 0);
      case 4: // bone sentry
        p.line([32, 40, 32, -40], 0xFF9A6A35, 4);
        p.poly([25, -36, 32, -50, 39, -36], 0xFFB9C4CC);
        p.box(-20, 16, 20, 44, 0xFF5A6B78);
        for (final y in const [22.0, 30.0, 38.0]) {
          p.line([-12, y, 12, y], 0xFFEDE6D2, 1);
        }
        p.skull(-16, .95);
        p.path(
            Path()
              ..moveTo(-28, -20)
              ..cubicTo(-28, -50, 28, -50, 28, -20)
              ..close(),
            0xFF7D8C97);
      case 5: // snake
        p.oval(4, 30, 74, 24, 0xFF3F8A55);
        p.oval(0, 18, 52, 20, 0xFF55A56B);
        p.curve(
            Path()
              ..moveTo(6, 12)
              ..cubicTo(34, -6, 0, -14, -4, -26),
            0xFF55A56B,
            13);
        p.oval(-10, -30, 36, 25, 0xFF55A56B);
        p.dot(-14, -34, 4, 0xFFF6B93B);
        p.dot(-15, -34, 1.8);
        p.line([-28, -26, -38, -22], 0xFFD8433B, 1);
      case 6: // spider
        p.pair(() {
          p.line([14, 0, 32, -22, 44, 0], 0xFF3A3350, 3);
          p.line([14, 8, 36, 0, 46, 24], 0xFF3A3350, 3);
          p.line([12, 14, 30, 20, 34, 42], 0xFF3A3350, 3);
        });
        p.oval(0, -8, 52, 46, 0xFF4C4369);
        p.poly([0, -24, 8, -12, 0, 0, -8, -12], 0xFFD8433B);
        p.oval(0, 20, 32, 26, 0xFF5E5480);
        p.eyes(6, 17, 3.5, 0xFFF25F4C);
        p.eyes(11, 24, 2, 0xFFF25F4C);
      case 7: // ghost
        p.path(
            Path()
              ..moveTo(-28, 42)
              ..cubicTo(-36, -10, -28, -46, 2, -46)
              ..cubicTo(32, -46, 34, -8, 30, 36)
              ..lineTo(18, 28)
              ..lineTo(8, 42)
              ..lineTo(-4, 28)
              ..lineTo(-14, 42)
              ..close(),
            0xFFD6EAF2);
        for (final x in const [-9.0, 13.0]) {
          p.c.drawOval(Rect.fromCenter(center: Offset(x, -16), width: 11, height: 17), Paint()..color = kInk);
        }
        p.c.drawOval(
            Rect.fromCenter(center: const Offset(2, 6), width: 13, height: 17), Paint()..color = kInk);
      case 8: // vine
        for (final x in const [-1.0, 1.0]) {
          p.curve(
              Path()
                ..moveTo(4 * x, 44)
                ..cubicTo(44 * x, 34, 12 * x, 4, 38 * x, -18),
              0xFF3F8A43,
              6);
          p.oval(38 * x, -22, 18, 13, 0xFF6DBB55);
          p.oval(32 * x, 22, 18, 11, 0xFF6DBB55);
        }
        p.line([0, 44, 0, 10], 0xFF3F8A43, 8);
        p.oval(0, -12, 48, 44, 0xFFD24F7B);
        p.c.drawOval(
            Rect.fromCenter(center: const Offset(0, -8), width: 34, height: 25), Paint()..color = kInk);
        p.teeth(-18, 14, 4, 8);
        p.c.save();
        p.c.scale(1, -1);
        p.teeth(-3, 13, 4, 7);
        p.c.restore();
      case 9: // wolf
        p.pair(() => p.poly([8, -20, 30, -46, 34, -8], 0xFF3A4150));
        p.poly([-34, -10, 0, -28, 34, -10, 26, 16, 12, 38, -12, 38, -26, 16], 0xFF4B5466);
        p.poly([-12, 8, 0, 2, 12, 8, 9, 34, -9, 34], 0xFF7B869B);
        p.eyes(15, -4, 4);
        p.oval(0, 14, 13, 8, 0xFF14272C);
        p.teeth(26, 8, 3, 7);
      case 10: // scorpion
        p.curve(
            Path()
              ..moveTo(8, 18)
              ..cubicTo(50, 14, 44, -34, 12, -34),
            0xFFC98B3A,
            10);
        p.poly([14, -42, -6, -32, 14, -26], 0xFF7A3B1E);
        for (final x in const [-16.0, 0.0, 16.0]) {
          p.line([x, 26, x - 6, 42], 0xFFC98B3A, 2);
        }
        p.oval(0, 20, 52, 25, 0xFFDDA04A);
        p.line([-22, 14, -34, 0], 0xFFC98B3A, 4);
        p.oval(-34, -8, 22, 18, 0xFFDDA04A);
        p.poly([-44, -14, -30, -20, -34, -8], 0xFF14272C);
        p.dot(-18, 16, 3);
        p.dot(-10, 13, 3);
      case 11: // hollow armour
        p.poly([-34, 44, -26, 6, 26, 6, 34, 44], 0xFF8D99A3);
        p.pair(() => p.oval(30, 10, 24, 20, 0xFFA9B5BE));
        p.path(
            Path()
              ..moveTo(-22, 4)
              ..lineTo(-24, -22)
              ..cubicTo(-20, -48, 20, -48, 24, -22)
              ..lineTo(22, 4)
              ..close(),
            0xFFB9C4CC);
        p.box(-16, -22, 16, -9, 0xFF14272C, 3);
        p.eyes(7, -16, 3, 0xFF63C1EA);
        p.line([0, 14, 0, 40], 0xFF5E6A74, 0);
        p.poly([-4, -40, 4, -40, 14, -50, 0, -48], 0xFFD8433B);
      case 12: // tomb warden
        p.path(
            Path()
              ..moveTo(-34, 44)
              ..cubicTo(-38, -16, -26, -48, 0, -48)
              ..cubicTo(26, -48, 38, -16, 34, 44)
              ..close(),
            0xFF4F6B5B);
        p.skull(-14, .78);
        p.oval(0, 34, 22, 20, 0xFFF6B93B);
        p.box(-9, 24, 9, 28, 0xFF6B4226, 2);
      case 13: // stone golem
        p.box(-40, -6, -22, 34, 0xFF8A8577);
        p.box(22, -6, 40, 34, 0xFF8A8577);
        p.box(-24, -8, 24, 34, 0xFFA09A8A);
        p.box(-20, 30, -4, 46, 0xFF8A8577);
        p.box(4, 30, 20, 46, 0xFF8A8577);
        p.box(-17, -42, 17, -10, 0xFFB3AD9C);
        p.eyes(7, -26, 3.5, 0xFFF08A24);
        p.poly([0, 2, 8, 12, 0, 22, -8, 12], 0xFFF08A24);
      case 14: // shadow rider
        p.poly([-36, 44, -30, 2, -10, -2, 10, -2, 34, 10, 38, 44], 0xFF2E2A45);
        p.path(
            Path()
              ..moveTo(-20, 6)
              ..cubicTo(-30, -44, 14, -56, 22, -18)
              ..lineTo(20, 8)
              ..close(),
            0xFF413A63);
        p.c.drawOval(
            Rect.fromCenter(center: const Offset(-2, -14), width: 24, height: 28), Paint()..color = kInk);
        p.dot(-8, -15, 3, 0xFFB48BF2);
        p.dot(3, -15, 3, 0xFFB48BF2);
        p.line([30, 42, 30, -20], 0xFF9A6A35, 2);
        p.path(
            Path()
              ..moveTo(32, -20)
              ..quadraticBezierTo(12, -44, -4, -36)
              ..quadraticBezierTo(16, -56, 38, -22)
              ..close(),
            0xFFB9C4CC);
      case 15: // ogre
        p.box(-34, 12, 34, 46, 0xFF8A5F3B, 12);
        p.oval(0, -10, 62, 54, 0xFF9DAA5C);
        p.pair(() => p.oval(33, -10, 14, 16, 0xFF9DAA5C));
        p.eyes(12, -16, 4.5, 0xFFFFFFFF);
        p.dot(-12, -16, 2);
        p.dot(12, -16, 2);
        p.oval(0, -5, 16, 11, 0xFF7F8C45);
        p.box(-17, 5, 17, 12, 0xFF14272C, 3);
        p.pair(() => p.poly([8, 10, 16, 10, 12, -2], 0xFFFFFFFF));
        p.line([-24, -30, -6, -24], 0xFF14272C, 0);
        p.line([24, -30, 6, -24], 0xFF14272C, 0);
      case 16: // frost drake
        p.pair(() => p.poly([14, 14, 44, -24, 46, 22, 34, 16, 28, 30], 0xFF3E8FB8));
        p.oval(0, 20, 44, 48, 0xFF63C1EA);
        p.oval(0, 26, 24, 32, 0xFFD6F1FB);
        p.pair(() => p.poly([8, -30, 22, -48, 20, -22], 0xFFFFFFFF));
        p.oval(0, -18, 40, 34, 0xFF63C1EA);
        p.eyes(10, -22, 4);
        p.oval(0, -8, 24, 14, 0xFF8CD6F3);
        p.dot(-5, -9, 1.8);
        p.dot(5, -9, 1.8);
      case 17: // night lord
        p.pair(() => p.poly([0, 44, 0, 0, 24, -28, 42, 44], 0xFF5A1730));
        p.poly([-14, 44, -12, 8, 12, 8, 14, 44], 0xFF2A2438);
        p.oval(0, -14, 42, 46, 0xFFDCD3E0);
        p.path(
            Path()
              ..moveTo(-22, -12)
              ..cubicTo(-26, -46, 26, -46, 22, -12)
              ..lineTo(12, -26)
              ..lineTo(0, -16)
              ..lineTo(-12, -26)
              ..close(),
            0xFF2A2438);
        p.eyes(9, -9, 3.5, 0xFFD8433B);
        p.line([-7, 2, 7, 2], 0xFF14272C, 0);
        p.pair(() => p.poly([3, 2, 7, 2, 5, 9], 0xFFFFFFFF));
      case 18: // ash dragon
        p.pair(() => p.poly([14, -20, 40, -50, 30, -10], 0xFFE9DCC0));
        p.pair(() => p.poly([24, -8, 46, -6, 28, 8], 0xFF7E2A22));
        p.poly([-28, -18, 0, -32, 28, -18, 24, 6, 16, 34, 0, 42, -16, 34, -24, 6], 0xFFB23A2C);
        for (final y in const [-22.0, -10.0, 2.0]) {
          p.poly([-6, y + 5, 0, y - 5, 6, y + 5], 0xFFF08A24);
        }
        p.eyes(15, -6, 5);
        p.dot(-15, -6, 1.8);
        p.dot(15, -6, 1.8);
        p.dot(-6, 17, 3);
        p.dot(6, 17, 3);
        p.teeth(28, 13, 4, 8);
      case 19: // dead king
        p.poly([-40, 46, -26, 14, 26, 14, 40, 46], 0xFF3B4A7A);
        p.oval(0, 28, 14, 14, 0xFF63C1EA);
        p.skull(-8, 1);
        p.eyes(11, -5, 3.5, 0xFF63E0D0);
        p.poly([-27, -22, -31, -48, -14, -36, 0, -52, 14, -36, 31, -48, 27, -22], 0xFFF6B93B);
        p.dot(0, -31, 4, 0xFFD8433B);
      default: // iron colossus
        p.box(-44, -8, -26, 40, 0xFF5E6A74, 8);
        p.box(26, -8, 44, 40, 0xFF5E6A74, 8);
        p.box(-28, -12, 28, 40, 0xFF7D8C97, 8);
        p.oval(0, 14, 30, 30, 0xFF14272C);
        p.oval(0, 14, 18, 18, 0xFFF08A24);
        p.box(-20, -46, 20, -10, 0xFF94A3AE, 9);
        p.box(-14, -34, 14, -25, 0xFF14272C, 3);
        p.dot(0, -29.5, 4, 0xFFF25F4C);
        for (final x in const [-22.0, 22.0]) {
          p.dot(x, -5, 2.5);
          p.dot(x, 33, 2.5);
        }
    }
  });
}

/// A piece of loot; [i] is an index into [kLoot].
void drawLootArt(Canvas c, int i, Offset o, double s) {
  final card = kLoot[i];
  const steel = 0xFFB9C4CC, wood = 0xFF9A6A35, gold = 0xFFF6B93B;
  _in(c, o, s, (p) {
    void blade(double w, double top, int col, int guard) {
      p.poly([-w, 14, -w, top + 14, 0, top, w, top + 14, w, 14], col);
      p.box(-6, 14, 6, 38, wood, 3);
      p.box(-20, 11, 20, 19, guard, 3);
      p.oval(0, 41, 12, 10, guard);
    }

    void bottle(int col, [int glow = 0xFFFFFFFF]) {
      p.box(-9, -40, 9, -14, 0xFFDDE9EC, 3);
      p.oval(0, 14, 64, 58, 0xFFDDE9EC);
      p.c.save();
      p.c.clipPath(Path()..addOval(Rect.fromCenter(center: const Offset(0, 14), width: 56, height: 50)));
      p.c.drawRect(const Rect.fromLTRB(-40, 4, 40, 50), Paint()..color = Color(col));
      p.c.restore();
      p.box(-12, -46, 12, -35, wood, 3);
      p.dot(-10, 20, 4, glow);
      p.dot(8, 28, 3, glow);
      p.dot(12, 14, 2.5, glow);
    }

    void boots(int col, int trim) {
      for (final x in const [-24.0, 16.0]) {
        p.path(
            Path()
              ..moveTo(x - 10, -36)
              ..lineTo(x + 10, -36)
              ..lineTo(x + 10, 14)
              ..quadraticBezierTo(x + 28, 18, x + 28, 36)
              ..lineTo(x - 12, 36)
              ..close(),
            col);
        p.box(x - 13, -40, x + 13, -28, trim, 4);
      }
    }

    void torso(int col) => p.path(
        Path()
          ..moveTo(-16, -40)
          ..quadraticBezierTo(0, -26, 16, -40)
          ..lineTo(42, -26)
          ..lineTo(34, 0)
          ..lineTo(25, -4)
          ..lineTo(25, 42)
          ..lineTo(-25, 42)
          ..lineTo(-25, -4)
          ..lineTo(-34, 0)
          ..lineTo(-42, -26)
          ..close(),
        col);

    switch (card.en) {
      case 'Leather Cap':
        p.path(
            Path()
              ..moveTo(-36, 18)
              ..cubicTo(-36, -46, 36, -46, 36, 18)
              ..close(),
            0xFFA8703A);
        p.box(-42, 12, 42, 26, 0xFF7A4E26, 7);
        p.line([0, -28, 0, 8], 0xFF7A4E26, 0);
      case 'Iron Helm':
        p.path(
            Path()
              ..moveTo(-32, 36)
              ..lineTo(-34, -8)
              ..cubicTo(-30, -48, 30, -48, 34, -8)
              ..lineTo(32, 36)
              ..lineTo(10, 36)
              ..lineTo(10, 4)
              ..lineTo(-10, 4)
              ..lineTo(-10, 36)
              ..close(),
            steel);
        p.box(-34, -8, 34, 5, 0xFF7D8C97, 3);
      case 'Seer’s Circlet':
        p.path(
            Path()
              ..moveTo(-42, -4)
              ..quadraticBezierTo(0, 26, 42, -4)
              ..lineTo(38, 18)
              ..quadraticBezierTo(0, 44, -38, 18)
              ..close(),
            gold);
        p.poly([0, -34, 14, -6, 0, 26, -14, -6], 0xFF63C1EA);
      case 'Padded Vest':
        torso(0xFFC79A5B);
        p.line([0, -26, 0, 38], 0xFF7A4E26, 0);
        for (final y in const [-8.0, 8.0, 24.0]) {
          p.dot(8, y, 3, 0xFF7A4E26);
        }
      case 'Chain Mail':
        torso(0xFF8D99A3);
        for (var y = 0; y < 6; y++) {
          for (var x = -2; x <= 2; x++) {
            p.dot(x * 9.0 + (y.isEven ? 0 : 4), -18 + y * 10.0, 2.6, 0xFFDDE5EA);
          }
        }
      case 'Steel Plate':
        torso(steel);
        p.poly([-16, -18, 0, -8, 16, -18, 14, 12, 0, 24, -14, 12], 0xFFDDE5EA);
        p.line([-22, 32, 22, 32], 0xFF7D8C97, 0);
      case 'Drake Scale':
        torso(0xFF2F7F6B);
        for (var y = 0; y < 4; y++) {
          for (var x = -1; x <= 1; x++) {
            p.poly([x * 14.0 - 6, -14 + y * 14.0, x * 14.0 + 6, -14 + y * 14.0, x * 14.0, -3 + y * 14.0],
                0xFF6FCBA8);
          }
        }
      case 'Iron Boots':
        boots(steel, 0xFF7D8C97);
      case 'Quiet Boots':
        boots(0xFF4B5466, 0xFF7B869B);
      case 'Wind Boots':
        boots(0xFF3E8FB8, 0xFFFFFFFF);
        p.poly([-34, -20, -48, -34, -46, -12], 0xFFFFFFFF);
      case 'Ruby Ring':
        p.curve(
            Path()..addOval(Rect.fromCenter(center: const Offset(0, 14), width: 48, height: 48)), gold, 9);
        p.poly([-15, -26, 15, -26, 21, -14, 0, 4, -21, -14], 0xFFD8433B);
      case 'Moon Pendant':
        p.curve(
            Path()
              ..moveTo(-32, -44)
              ..quadraticBezierTo(0, 24, 32, -44),
            gold,
            3);
        p.path(
            Path()
              ..moveTo(12, -10)
              ..arcToPoint(const Offset(12, 42),
                  radius: const Radius.circular(27), clockwise: false, largeArc: true)
              ..arcToPoint(const Offset(12, -10), radius: const Radius.circular(27))
              ..close(),
            0xFFD6EAF2);
      case 'Sun Seal':
        for (var k = 0; k < 8; k++) {
          p.c.save();
          p.c.rotate(k * pi / 4);
          p.poly([-8, -26, 0, -46, 8, -26], 0xFFF08A24);
          p.c.restore();
        }
        p.oval(0, 0, 54, 54, gold);
        p.oval(0, 0, 26, 26, 0xFFFFF3D6);
      case 'Dagger':
        blade(7, -30, steel, gold);
      case 'Short Sword':
        blade(8, -46, steel, 0xFF7D8C97);
      case 'Rune Sword':
        blade(10, -48, 0xFF8CD6F3, gold);
        for (final y in const [-24.0, -10.0, 4.0]) {
          p.poly([0, y - 5, 4, y, 0, y + 5, -4, y], 0xFF1F4FB8);
        }
      case 'Oak Shield':
        p.path(
            Path()
              ..moveTo(-36, -36)
              ..quadraticBezierTo(0, -46, 36, -36)
              ..cubicTo(38, 10, 22, 34, 0, 46)
              ..cubicTo(-22, 34, -38, 10, -36, -36)
              ..close(),
            0xFFA8703A);
        p.line([-12, -34, -12, 30], 0xFF7A4E26, 0);
        p.line([12, -34, 12, 30], 0xFF7A4E26, 0);
        p.oval(0, -4, 24, 24, steel);
      case 'War Axe':
        p.box(-5, -42, 5, 46, wood, 3);
        p.pair(() => p.path(
            Path()
              ..moveTo(5, -30)
              ..quadraticBezierTo(24, -30, 38, -44)
              ..quadraticBezierTo(48, -16, 36, 8)
              ..quadraticBezierTo(22, -8, 5, -8)
              ..close(),
            steel));
      case 'Long Spear':
        p.c.save();
        p.c.rotate(.6);
        p.box(-4, -22, 4, 56, wood, 3);
        p.poly([-11, -20, 0, -56, 11, -20, 0, -12], steel);
        p.box(-8, -18, 8, -10, 0xFFD8433B, 2);
        p.c.restore();
      case 'Longbow':
        p.line([-14, -44, -14, 44], 0xFFFFFFFF, 0);
        p.curve(
            Path()
              ..moveTo(-14, -44)
              ..cubicTo(34, -30, 34, 30, -14, 44),
            wood,
            7);
        p.line([-34, 0, 38, 0], 0xFFEFE3C6, 1);
        p.poly([34, -8, 48, 0, 34, 8], steel);
      case 'Storm Staff':
        p.line([-26, 44, 14, -20], wood, 6);
        p.oval(20, -26, 36, 36, 0xFF7A67A3);
        p.poly([22, -42, 10, -24, 20, -24, 14, -10, 32, -30, 22, -30], gold);
      case 'Potion of Might':
        bottle(0xFFE05A9C);
      case 'Bottled Flame':
        bottle(0xFFF08A24, 0xFFFFE08A);
      case 'Giant’s Blood':
        bottle(0xFF9C2A2A, 0xFFE57A6A);
      case 'Healing Potion':
        bottle(0xFF3FA34D, 0xFFC9F2B0);
        p.box(-4, 8, 4, 32, 0xFFFFFFFF, 1);
        p.box(-12, 16, 12, 24, 0xFFFFFFFF, 1);
      case 'Lightning Charm':
        p.poly([10, -48, -28, 8, -4, 8, -12, 48, 30, -12, 6, -12], gold);
      case 'Smoke Bomb':
        p.curve(
            Path()
              ..moveTo(10, -22)
              ..quadraticBezierTo(18, -44, 34, -36),
            0xFFEFE3C6,
            3);
        p.oval(-2, 12, 62, 60, 0xFF4B5466);
        p.box(0, -28, 20, -14, 0xFF7D8C97, 3);
        p.oval(36, -38, 14, 14, 0xFFF08A24);
        p.dot(-16, 0, 6, 0xFF8A95A8);
      case 'Stone of Wisdom':
        p.poly([-22, -34, 22, -34, 42, -6, 0, 44, -42, -6], 0xFF5B4BB7);
        p.poly([-22, -34, 22, -34, 14, -6, -14, -6], 0xFF9C8FEA);
        p.poly([-14, -6, 14, -6, 0, 44], 0xFF7A6BD4);
      case 'Blood Rage' || 'Ancient Power':
        final old = card.power > 5;
        p.path(
            Path()
              ..moveTo(0, -48)
              ..cubicTo(8, -20, 40, -8, 32, 22)
              ..cubicTo(28, 46, -28, 46, -32, 22)
              ..cubicTo(-36, 4, -18, -4, -18, -22)
              ..cubicTo(-8, -16, -2, -28, 0, -48)
              ..close(),
            old ? 0xFF7A3FB0 : 0xFFD8433B);
        p.path(
            Path()
              ..moveTo(2, -10)
              ..cubicTo(8, 6, 20, 10, 16, 26)
              ..cubicTo(12, 40, -14, 40, -16, 24)
              ..cubicTo(-16, 12, -2, 8, 2, -10)
              ..close(),
            old ? 0xFFD9A8F5 : gold);
      case 'Calling Horn':
        p.path(
            Path()
              ..moveTo(-42, -30)
              ..cubicTo(-30, 30, 10, 36, 42, 8)
              ..lineTo(26, -26)
              ..cubicTo(8, 2, -20, -4, -34, -36)
              ..close(),
            0xFFE9DCC0);
        p.oval(34, -9, 22, 40, 0xFF6B4226);
        p.line([-20, 6, -8, -8], gold, 4);
      case 'Open Wound':
        p.path(
            Path()
              ..moveTo(0, -44)
              ..cubicTo(10, -18, 32, 0, 30, 18)
              ..cubicTo(26, 50, -26, 50, -30, 18)
              ..cubicTo(-32, 0, -10, -18, 0, -44)
              ..close(),
            0xFFC42B1F);
        p.dot(-12, 16, 6, 0xFFF2857F);
      case 'Curse of Decay':
        blade(9, -44, 0xFFB5682C, 0xFF7A4E26);
        p.line([-10, -14, 0, -8, -4, 0, 10, 4], 0xFF14272C, 0);
      default:
        p.oval(0, 0, 80, 80, 0xFF413A63);
        final spiral = Path()..moveTo(0, 0);
        for (var k = 1; k < 60; k++) {
          spiral.lineTo(cos(k * .24) * k * .55, sin(k * .24) * k * .55);
        }
        p.curve(spiral, 0xFFB48BF2, 5, edge: false);
    }
  });
}

const List<Color> kHeroColors = [
  Color(0xFF7D8C97),
  Color(0xFF5B4BB7),
  Color(0xFF3F8A43),
  Color(0xFF3A3350),
  Color(0xFFD9A21E),
  Color(0xFFB5482C),
];

/// Head and shoulders of a hero.
void drawHero(Canvas c, int h, Offset o, double s) {
  _in(c, o, s, (p) {
    const skins = [0xFFF0C39A, 0xFFE8B78E, 0xFFB57B4F, 0xFFD9A273, 0xFF8E5A3A, 0xFFF0C39A];
    final cloth = kHeroColors[h].toARGB32();
    p.path(
        Path()
          ..moveTo(-40, 48)
          ..cubicTo(-38, 18, -18, 16, 0, 16)
          ..cubicTo(18, 16, 38, 18, 40, 48)
          ..close(),
        cloth);
    if (h == 3 || h == 2) {
      p.path(
          Path()
            ..moveTo(-30, 22)
            ..cubicTo(-36, -34, -14, -48, 0, -48)
            ..cubicTo(14, -48, 36, -34, 30, 22)
            ..close(),
          h == 3 ? 0xFF4C4369 : 0xFF55A56B);
    }
    if (h == 5) p.oval(0, -4, 56, 58, 0xFFB5482C);
    p.oval(0, -4, 42, 48, skins[h]);
    p.dot(-8, -4, 3);
    p.dot(8, -4, 3);
    switch (h) {
      case 0:
        p.path(
            Path()
              ..moveTo(-24, 14)
              ..lineTo(-25, -14)
              ..cubicTo(-22, -46, 22, -46, 25, -14)
              ..lineTo(24, 14)
              ..lineTo(15, 14)
              ..lineTo(15, -12)
              ..lineTo(-15, -12)
              ..lineTo(-15, 14)
              ..close(),
            0xFFB9C4CC);
        p.box(-3, -14, 3, 6, 0xFFB9C4CC, 2);
        p.poly([-4, -38, 4, -38, 16, -50, -2, -50], 0xFFD8433B);
      case 1:
        p.path(
            Path()
              ..moveTo(-16, 8)
              ..quadraticBezierTo(0, 14, 16, 8)
              ..quadraticBezierTo(12, 40, 0, 46)
              ..quadraticBezierTo(-12, 40, -16, 8)
              ..close(),
            0xFFEDE6D2);
        p.poly([-22, -20, 4, -54, 22, -20], 0xFF5B4BB7);
        p.box(-34, -24, 34, -15, 0xFF7A6BD4, 5);
        p.dot(2, -32, 4, 0xFFF6B93B);
      case 2:
        p.box(-20, -22, 20, -15, 0xFF2F6B3A, 3);
        p.poly([22, -28, 40, -46, 30, -18], 0xFFF6B93B);
      case 3:
        p.box(-22, 3, 22, 20, 0xFFD8433B, 5);
        p.box(-20, -22, 20, -14, 0xFF3A3350, 3);
      case 4:
        p.path(
            Path()
              ..moveTo(-24, -8)
              ..cubicTo(-24, -44, 24, -44, 24, -8)
              ..quadraticBezierTo(0, -26, -24, -8)
              ..close(),
            0xFFFFFFFF);
        p.box(-3, 24, 3, 44, 0xFFFFFFFF, 1);
        p.box(-9, 29, 9, 35, 0xFFFFFFFF, 1);
      default:
        p.path(
            Path()
              ..moveTo(-20, 4)
              ..quadraticBezierTo(0, 12, 20, 4)
              ..quadraticBezierTo(18, 34, 0, 36)
              ..quadraticBezierTo(-18, 34, -20, 4)
              ..close(),
            0xFFB5482C);
        p.line([-10, 12, 10, 12], 0xFF14272C, 0);
        p.box(-24, -24, 24, -14, 0xFF6B4226, 3);
        p.pair(() => p.poly([20, -20, 34, -26, 38, -46, 44, -22, 32, -12], 0xFFEFE3C6));
    }
  });
}

/// A closed door, lit by how dangerous it sounds behind it.
void drawVaultDoor(Canvas c, Rect r, int danger) {
  final w = r.width, h = r.height;
  Path arch(double inset, [double foot = 0]) {
    final p = <Offset>[Offset(r.left + inset, r.bottom - foot)];
    for (var i = 0; i <= 6; i++) {
      final a = pi - i * pi / 6;
      p.add(Offset(r.center.dx + cos(a) * (w / 2 - inset), r.top + w / 2 - sin(a) * (w / 2 - inset)));
    }
    p.add(Offset(r.right - inset, r.bottom - foot));
    return Path()..addPolygon(p, true);
  }

  final edge = Paint()
    ..color = kInk
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = w * .022;
  final glow = const [Color(0xFF6CC3DC), Color(0xFF86C25E), Color(0xFFF0983A), Color(0xFFE2503E)][danger];
  // Hewn stones around the opening.
  final d = w * .13;
  void stone(List<Offset> q) {
    final p = Path()..addPolygon(q, true);
    facet(c, p, const Color(0xFF8D8778), step: w * .12);
    c.drawPath(p, edge);
  }

  final spring = r.top + w / 2;
  for (final x in [r.left, r.right - d]) {
    for (var k = 0; k < 3; k++) {
      final y0 = spring + (r.bottom - spring) * k / 3, y1 = spring + (r.bottom - spring) * (k + 1) / 3;
      stone([Offset(x, y0), Offset(x + d, y0), Offset(x + d, y1), Offset(x, y1)]);
    }
  }
  for (var i = 0; i < 7; i++) {
    final a = pi - i * pi / 7, b = pi - (i + 1) * pi / 7;
    Offset at(double t, double q) => Offset(r.center.dx + cos(t) * q, spring - sin(t) * q);
    stone([at(a, w / 2), at(b, w / 2), at(b, w / 2 - d), at(a, w / 2 - d)]);
  }
  // Planks, iron and what shines through.
  c.save();
  c.clipPath(arch(d));
  const tones = [0xFF7A5232, 0xFF6E4829, 0xFF80573A, 0xFF6A4528];
  final pw = (w - 2 * d) / 4;
  for (var k = 0; k < 4; k++) {
    final x = r.left + d + k * pw;
    facet(c, Path()..addRect(Rect.fromLTRB(x, r.top, x + pw, r.bottom)), Color(tones[k]), step: w * .2);
    c.drawLine(Offset(x, r.top), Offset(x, r.bottom), edge);
  }
  c.drawRect(
      r,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.bottomCenter,
          end: Alignment.center,
          colors: [glow.withValues(alpha: .6), glow.withValues(alpha: 0)],
        ).createShader(r));
  for (final y in const [.44, .8]) {
    final iron = Path()..addRect(Rect.fromLTWH(r.left, r.top + h * y, w, h * .055));
    facet(c, iron, const Color(0xFF5B6068), step: w * .16);
    c.drawPath(iron, edge);
    for (var k = 0; k < 4; k++) {
      c.drawCircle(Offset(r.left + d + (k + .5) * pw, r.top + h * (y + .027)), w * .016,
          Paint()..color = const Color(0xFFC9CDD0));
    }
  }
  c.drawRect(Rect.fromLTRB(r.left, r.bottom - h * .03, r.right, r.bottom), Paint()..color = glow);
  c.restore();
  c.drawPath(arch(d), edge);
  final eye = Rect.fromCenter(center: Offset(r.center.dx, r.top + h * .32), width: w * .36, height: h * .1);
  final slot = Path()
    ..addPolygon([
      eye.topLeft + Offset(w * .03, 0),
      eye.topRight - Offset(w * .03, 0),
      eye.centerRight,
      eye.bottomRight - Offset(w * .03, 0),
      eye.bottomLeft + Offset(w * .03, 0),
      eye.centerLeft,
    ], true);
  c.drawPath(slot, Paint()..color = kInk);
  if (danger == 0) {
    c.drawRect(eye.deflate(w * .032), Paint()..color = glow);
  } else {
    for (final x in const [-1.0, 1.0]) {
      final o = eye.center + Offset(x * w * .08, 0);
      c.drawPath(
          Path()
            ..addPolygon([
              o + Offset(-x * w * .045, w * .012),
              o + Offset(x * w * .045, -w * .03),
              o + Offset(x * w * .02, w * .03),
            ], true),
          Paint()..color = glow);
    }
  }
  final ring = Paint()
    ..color = const Color(0xFFE5AE42)
    ..style = PaintingStyle.stroke
    ..strokeWidth = w * .026;
  final knob = Offset(r.right - d - w * .1, r.top + h * .64);
  c.drawCircle(knob, w * .05, Paint.from(edge)..strokeWidth = w * .055);
  c.drawCircle(knob, w * .05, ring);
}

void drawVaultLid(Canvas c, Size s) {
  drawVaultTable(c, s);
  if (s.height > s.width * 1.2) {
    final w = s.width * .74;
    drawVaultDoor(c, Rect.fromLTWH((s.width - w) / 2, s.height - w * 1.45, w, w * 1.47), 3);
    drawDoorCard(c, 19, Offset(s.width * .5, s.height - w * .4), w * .82);
    return;
  }
  final z = min(s.height * .86, s.width * .5);
  drawVaultDoor(c, Rect.fromLTWH(s.width - z * 1.02, s.height - z * 1.02, z * .74, z * 1.04), 3);
  drawDoorCard(c, 19, Offset(s.width - z * 1.36, s.height - z * .42), z * .84);
}

/// The stone table everything lies on, with a torch in both upper corners.
void drawVaultTable(Canvas c, Size s) {
  final r = Offset.zero & s;
  c.save();
  c.clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)));
  c.drawRect(r, Paint()..color = const Color(0xFF2B2736));
  final far = Rect.fromLTRB(s.width * .25, s.height * .13, s.width * .75, s.height * .6);
  final near = Rect.fromLTRB(-s.width * .12, -s.height * .16, s.width * 1.12, s.height * 1.12);
  final rng = Random(5);
  final torches = [
    Offset(far.left - s.width * .07, far.top + far.height * .34),
    Offset(far.right + s.width * .07, far.top + far.height * .34),
  ];
  final reach = s.longestSide * .5;
  void block(List<Offset> q, Color stone) {
    final mid = q.fold(Offset.zero, (a, b) => a + b) / q.length.toDouble();
    final near = torches.map((t) => (t - mid).distance).reduce(min);
    final light = (1 - near / reach).clamp(0.0, 1.0);
    final v = rng.nextDouble() * .16 - .08;
    final col = Color.lerp(Color.lerp(stone, const Color(0xFF231E30), .42 + v - light * .4)!,
        const Color(0xFFF0A24C), light * light * .3)!;
    final small = [for (final p in q) Offset.lerp(p, mid, .05)!];
    final core = [for (final p in q) Offset.lerp(p, mid, .2)!];
    c.drawPath(Path()..addPolygon(small, true), Paint()..color = col);
    for (var i = 0; i < q.length; i++) {
      final j = (i + 1) % q.length;
      final d = small[j] - small[i];
      final up = -(d.dx * .7 + -d.dy * .5) / max(d.distance, 1);
      c.drawPath(
          Path()..addPolygon([small[i], small[j], core[j], core[i]], true),
          Paint()
            ..color =
                up < 0 ? Color.fromRGBO(255, 236, 196, -up * .16) : Color.fromRGBO(16, 10, 26, up * .26));
    }
    c.drawPath(Path()..addPolygon([core[0], core[1], core[2]], true),
        Paint()..color = Color.fromRGBO(255, 240, 210, rng.nextDouble() * .05));
  }

  // [z] runs from the far wall (0) to the viewer (1).
  Rect ring(double z) => Rect.lerp(far, near, z * z * .75 + z * .25)!;
  const deep = 5;
  for (var k = 0; k < deep; k++) {
    final a = ring(k / deep), b = ring((k + 1) / deep);
    for (var i = 0; i < 6; i++) {
      final shift = k.isEven ? 0.0 : .5;
      final x0 = ((i - shift) / 5.5).clamp(0.0, 1.0), x1 = ((i + 1 - shift) / 5.5).clamp(0.0, 1.0);
      if (x1 <= x0) continue;
      Offset on(Rect r, double x, bool floor) => Offset(r.left + r.width * x, floor ? r.bottom : r.top);
      block([on(a, x0, true), on(a, x1, true), on(b, x1, true), on(b, x0, true)], const Color(0xFF8A8172));
      block(
          [on(b, x0, false), on(b, x1, false), on(a, x1, false), on(a, x0, false)], const Color(0xFF5B5566));
    }
    for (var i = 0; i < 5; i++) {
      final y0 = i / 5, y1 = (i + 1) / 5;
      for (final left in const [true, false]) {
        Offset on(Rect r, double y) => Offset(left ? r.left : r.right, r.top + r.height * y);
        final q = [on(b, y0), on(a, y0), on(a, y1), on(b, y1)];
        block(left ? q : [q[1], q[0], q[3], q[2]], const Color(0xFF7D7486));
      }
    }
  }
  for (var y = 0; y < 6; y++) {
    for (var x = -1; x < 8; x++) {
      final w = far.width / 7, h = far.height / 6, off = y.isEven ? 0.0 : w / 2;
      final q = Rect.fromLTWH(far.left + x * w + off, far.top + y * h, w, h).intersect(far);
      if (q.width <= 1) continue;
      block([q.topLeft, q.topRight, q.bottomRight, q.bottomLeft], const Color(0xFF7D7486));
    }
  }
  // Moss on the floor and roots through the ceiling.
  for (var i = 0; i < 9; i++) {
    final o = Offset(rng.nextDouble() * s.width, s.height * (.66 + rng.nextDouble() * .32));
    final k = 8 + rng.nextDouble() * 16;
    c.drawPath(
        Path()
          ..addPolygon([
            for (var j = 0; j < 6; j++)
              o + Offset(cos(j * pi / 3) * k * (1 + rng.nextDouble() * .6), sin(j * pi / 3) * k * .4),
          ], true),
        Paint()..color = const Color(0x556F8F4E));
  }
  for (final t in torches) {
    final k = min(s.shortestSide * .11, 52.0);
    c.drawCircle(
        t,
        k * 5,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0x8CFFB45A), Color(0x00FFB45A)])
              .createShader(Rect.fromCircle(center: t, radius: k * 5)));
    _in(c, t + Offset(0, k * .3), k * 2, (p) {
      p.poly([-7, 6, 7, 6, 4, 48, -4, 48], 0xFF6E4829);
      p.poly([-12, -2, 12, -2, 8, 12, -8, 12], 0xFF6B7078);
      p.poly([-12, -2, -17, -22, -8, -18, -3, -46, 7, -24, 14, -30, 12, -2], 0xFFF08A2C);
      p.poly([-6, -3, -8, -15, 0, -28, 7, -13, 5, -3], 0xFFFFD873);
    });
  }
  c.restore();
  c.drawRect(
      r.deflate(1.5),
      Paint()
        ..color = kLine
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3);
}

/// Outline of what belongs into an empty place of the hero's mat.
void drawSlotHint(Canvas c, String slot, Offset o, double s) {
  final like = switch (slot) {
    'head' => 'Iron Helm',
    'body' => 'Steel Plate',
    'hand' => 'Short Sword',
    'feet' => 'Iron Boots',
    _ => 'Ruby Ring',
  };
  final box = Rect.fromCenter(center: o, width: s * 1.3, height: s * 1.3);
  c.saveLayer(box, Paint()..colorFilter = const ColorFilter.mode(Color(0x4DBBD0D1), BlendMode.srcIn));
  drawLootArt(c, kLoot.indexWhere((k) => k.en == like), o, s);
  c.restore();
}

/// The back of a card: a keyhole for doors, a chest for loot.
void drawVaultBack(Canvas c, Rect r, bool door) {
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * .1));
  c.drawRRect(rr, Paint()..color = door ? const Color(0xFF6B4226) : const Color(0xFF2F6B5B));
  c.drawRRect(
      rr.deflate(r.width * .07),
      Paint()
        ..color = kSun
        ..style = PaintingStyle.stroke
        ..strokeWidth = r.width * .03);
  drawIcon(c, door ? Icons.door_front_door : Icons.diamond, r.center, r.width * .52, kSun);
}
