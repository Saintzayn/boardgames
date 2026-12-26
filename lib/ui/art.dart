import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/catan.dart';
import '../engine/land.dart';
import 'app_state.dart';
import 'land_view.dart' show LandPainter, isPower, kGroupColors, squareTitle;
import 'theme.dart';
import 'vault_art.dart' show drawVaultLid;

/// Everything here is drawn by code: there are no image assets.

const List<Color> kTerrain = [
  Color(0xFF3C7D50),
  Color(0xFFC2603B),
  Color(0xFF94C254),
  Color(0xFFEDC04A),
  Color(0xFF8790A2),
  Color(0xFFDCC58E),
];
const Color kSea = Color(0xFF3F97B5);
const Color kSeaDeep = Color(0xFF2F7F9C);

Paint _fill(Color c) => Paint()..color = c;
Paint _stroke(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Path hexPath(Offset c, double r) {
  final p = Path();
  for (var i = 0; i < 6; i++) {
    final o = c + Offset(sin(pi / 3 * i), -cos(pi / 3 * i)) * r;
    i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
  }
  return p..close();
}

void _tree(Canvas c, Offset o, double s, Color col) {
  c.drawRect(
    Rect.fromCenter(center: o + Offset(0, s * .42), width: s * .14, height: s * .24),
    _fill(const Color(0xFF6B4A2E)),
  );
  for (var i = 0; i < 2; i++) {
    final y = o.dy + (i == 0 ? .32 : 0.02) * s, w = s * (i == 0 ? .36 : .28);
    c.drawPath(
      Path()
        ..moveTo(o.dx - w, y)
        ..lineTo(o.dx + w, y)
        ..lineTo(o.dx, y - s * .52)
        ..close(),
      _fill(col),
    );
  }
}

void _sheep(Canvas c, Offset o, double s) {
  final legs = _stroke(const Color(0xFF3B3B3B), s * .08);
  c.drawLine(o + Offset(-s * .16, s * .12), o + Offset(-s * .16, s * .36), legs);
  c.drawLine(o + Offset(s * .14, s * .12), o + Offset(s * .14, s * .36), legs);
  final wool = _fill(const Color(0xFFFDFBF3));
  for (final d in const [(-.22, 0.0), (0.0, -.1), (.2, 0.0), (0.0, .08)]) {
    c.drawCircle(o + Offset(d.$1 * s, d.$2 * s), s * .19, wool);
  }
  c.drawOval(
    Rect.fromCenter(center: o + Offset(-s * .4, -s * .04), width: s * .22, height: s * .28),
    _fill(const Color(0xFF3B3B3B)),
  );
}

void _brick(Canvas c, Offset o, double s) {
  void b(double x, double y) {
    final r = RRect.fromRectAndRadius(
      Rect.fromCenter(center: o + Offset(x * s, y * s), width: s * .44, height: s * .22),
      Radius.circular(s * .04),
    );
    c.drawRRect(r, _fill(const Color(0xFFE58A5E)));
    c.drawRRect(r, _stroke(const Color(0xFF7E351C), s * .04));
  }

  b(-.23, .2);
  b(.23, .2);
  b(0, -.04);
}

void _wheat(Canvas c, Offset o, double s, Color col) {
  final st = _stroke(col, s * .06);
  for (final a in const [-.32, 0.0, .32]) {
    final top = o + Offset(sin(a) * s * .8, -s * .42 * cos(a));
    final foot = o + Offset(0, s * .42);
    c.drawLine(foot, top, st);
    for (var i = 0; i < 3; i++) {
      final p = Offset.lerp(top, foot, i * .15)!;
      for (final side in const [-1, 1]) {
        c.drawOval(
          Rect.fromCenter(center: p + Offset(side * s * .07, 0), width: s * .1, height: s * .16),
          _fill(col),
        );
      }
    }
  }
}

void _ore(Canvas c, Offset o, double s) {
  void peak(double x, double h, double w, Color col) {
    final base = o.dy + s * .34;
    final p = Offset(o.dx + x * s, base - h * s);
    c.drawPath(
      Path()
        ..moveTo(p.dx - w * s, base)
        ..lineTo(p.dx, p.dy)
        ..lineTo(p.dx + w * s, base)
        ..close(),
      _fill(col),
    );
    c.drawPath(
      Path()
        ..moveTo(p.dx, p.dy)
        ..lineTo(p.dx - w * s * .34, p.dy + h * s * .34)
        ..lineTo(p.dx, p.dy + h * s * .24)
        ..lineTo(p.dx + w * s * .34, p.dy + h * s * .34)
        ..close(),
      _fill(const Color(0xFFF4F5F8)),
    );
  }

  peak(.2, .5, .3, const Color(0xFF4C5468));
  peak(-.14, .72, .36, const Color(0xFF5F687F));
}

/// The symbol of one resource, about [s] wide.
void drawResource(Canvas c, int r, Offset o, double s) {
  switch (r) {
    case 0:
      _tree(c, o, s, const Color(0xFF1F5535));
    case 1:
      _brick(c, o, s);
    case 2:
      _sheep(c, o + Offset(s * .06, 0), s);
    case 3:
      _wheat(c, o, s, const Color(0xFF9A6410));
    case 4:
      _ore(c, o, s);
  }
}

/// A terrain tile with side [r].
void drawTile(Canvas c, int terrain, Offset o, double r) {
  c.drawPath(hexPath(o, r), _fill(const Color(0xFFEADFBE)));
  final p = hexPath(o, r * .94);
  c.drawPath(p, _fill(kTerrain[terrain]));
  c.save();
  c.clipPath(p);
  final shade = _fill(const Color(0x14000000));
  c.drawOval(Rect.fromCenter(center: o + Offset(0, r * 1.05), width: r * 2.2, height: r * 1.1), shade);
  switch (terrain) {
    case 0:
      for (final d in const [(-.42, -.42), (.42, -.42), (0.0, -.6), (-.58, .3), (.58, .3), (0.0, .66)]) {
        _tree(c, o + Offset(d.$1 * r, d.$2 * r), r * .4, const Color(0xFF23593A));
      }
    case 1:
      for (final d in const [(-.3, -.46), (.32, -.5), (0.0, .7)]) {
        _brick(c, o + Offset(d.$1 * r, d.$2 * r), r * .42);
      }
    case 2:
      for (final d in const [(-.26, -.48), (.36, -.4), (-.5, .36), (.18, .68)]) {
        _sheep(c, o + Offset(d.$1 * r, d.$2 * r), r * .32);
      }
    case 3:
      for (final d in const [(-.4, -.4), (0.0, -.58), (.4, -.4), (-.6, .26), (.6, .26), (0.0, .7)]) {
        _wheat(c, o + Offset(d.$1 * r, d.$2 * r), r * .36, const Color(0xFFB07A17));
      }
    case 4:
      _ore(c, o + Offset(-r * .05, -r * .5), r * .8);
      _ore(c, o + Offset(r * .1, r * .66), r * .42);
    case 5:
      final st = _stroke(const Color(0xFFBFA266), r * .05);
      for (final y in const [-.42, .06, .5]) {
        c.drawPath(
          Path()
            ..moveTo(o.dx - r * .55, o.dy + y * r)
            ..quadraticBezierTo(o.dx - r * .25, o.dy + (y - .22) * r, o.dx, o.dy + y * r)
            ..quadraticBezierTo(o.dx + r * .25, o.dy + (y + .22) * r, o.dx + r * .55, o.dy + y * r),
          st,
        );
      }
  }
  c.restore();
}

void drawText(
  Canvas c,
  String s,
  Offset o,
  double size,
  Color col, {
  String font = 'Figtree',
  FontWeight weight = FontWeight.w800,
}) {
  final t = TextPainter(
    text: TextSpan(
      text: s,
      style: TextStyle(fontFamily: font, fontSize: size, color: col, fontWeight: weight, height: 1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  t.paint(c, o - Offset(t.width / 2, t.height / 2));
}

void drawNumber(Canvas c, int n, Offset o, double r) {
  final hot = n == 6 || n == 8;
  final col = hot ? const Color(0xFFC42B1F) : kInk;
  c.drawCircle(o + Offset(0, r * .03), r * .33, _fill(const Color(0x33000000)));
  c.drawCircle(o, r * .32, _fill(const Color(0xFFFBF6E6)));
  drawText(c, '$n', o - Offset(0, r * .05), r * .34, col);
  final dots = 6 - (7 - n).abs();
  for (var i = 0; i < dots; i++) {
    c.drawCircle(o + Offset((i - (dots - 1) / 2) * r * .075, r * .185), r * .027, _fill(col));
  }
}

Color _edgeOf(Color c) => c.computeLuminance() > .6 ? const Color(0xFF4A4638) : const Color(0xFFFFFFFF);

void drawHouse(Canvas c, Offset o, double s, Color col) {
  final p = Path()
    ..moveTo(o.dx - s * .5, o.dy + s * .5)
    ..lineTo(o.dx - s * .5, o.dy - s * .1)
    ..lineTo(o.dx, o.dy - s * .6)
    ..lineTo(o.dx + s * .5, o.dy - s * .1)
    ..lineTo(o.dx + s * .5, o.dy + s * .5)
    ..close();
  c.drawPath(p, _stroke(_edgeOf(col), s * .24));
  c.drawPath(p, _fill(col));
}

void drawCity(Canvas c, Offset o, double s, Color col) {
  final p = Path()
    ..moveTo(o.dx - s * .75, o.dy + s * .5)
    ..lineTo(o.dx - s * .75, o.dy - s * .45)
    ..lineTo(o.dx - s * .35, o.dy - s * .85)
    ..lineTo(o.dx + s * .05, o.dy - s * .45)
    ..lineTo(o.dx + s * .05, o.dy - s * .1)
    ..lineTo(o.dx + s * .75, o.dy - s * .1)
    ..lineTo(o.dx + s * .75, o.dy + s * .5)
    ..close();
  c.drawPath(p, _stroke(_edgeOf(col), s * .24));
  c.drawPath(p, _fill(col));
  c.drawRect(
    Rect.fromCenter(center: o + Offset(-s * .35, -s * .2), width: s * .2, height: s * .26),
    _fill(_edgeOf(col).withValues(alpha: .8)),
  );
}

void drawRoad(Canvas c, Offset a, Offset b, double w, Color col) {
  final p = Offset.lerp(a, b, .17)!, q = Offset.lerp(a, b, .83)!;
  c.drawLine(p, q, _stroke(_edgeOf(col), w * 1.55));
  c.drawLine(p, q, _stroke(col, w));
}

void drawRobber(Canvas c, Offset o, double s) {
  final body = Path()
    ..moveTo(o.dx - s * .34, o.dy + s * .55)
    ..quadraticBezierTo(o.dx - s * .3, o.dy - s * .1, o.dx, o.dy - s * .12)
    ..quadraticBezierTo(o.dx + s * .3, o.dy - s * .1, o.dx + s * .34, o.dy + s * .55)
    ..close();
  final rim = _stroke(const Color(0xFFFBF6E6), s * .14);
  c.drawPath(body, rim);
  c.drawCircle(o - Offset(0, s * .3), s * .24, rim);
  c.drawPath(body, _fill(const Color(0xFF23252B)));
  c.drawCircle(o - Offset(0, s * .3), s * .24, _fill(const Color(0xFF23252B)));
}

void drawStone(Canvas c, Offset o, double r, bool white, bool king) {
  final base = white ? const Color(0xFFF6EFDC) : const Color(0xFF2B2A30);
  final rim = white ? const Color(0xFFC9B88F) : const Color(0xFF0F0F13);
  final ring = white ? const Color(0xFFD9CBA6) : const Color(0xFF4A4852);
  c.drawCircle(o + Offset(0, r * .12), r, _fill(const Color(0x40000000)));
  c.drawCircle(o + Offset(0, r * .06), r, _fill(rim));
  c.drawCircle(o - Offset(0, r * .04), r * .96, _fill(base));
  c.drawCircle(o - Offset(0, r * .04), r * .68, _stroke(ring, r * .09));
  if (king) {
    final g = _fill(kSun);
    final k = o - Offset(0, r * .02);
    c.drawPath(
      Path()
        ..moveTo(k.dx - r * .42, k.dy + r * .28)
        ..lineTo(k.dx - r * .5, k.dy - r * .26)
        ..lineTo(k.dx - r * .2, k.dy - r * .02)
        ..lineTo(k.dx, k.dy - r * .42)
        ..lineTo(k.dx + r * .2, k.dy - r * .02)
        ..lineTo(k.dx + r * .5, k.dy - r * .26)
        ..lineTo(k.dx + r * .42, k.dy + r * .28)
        ..close(),
      g,
    );
    if (white) {
      c.drawCircle(o - Offset(0, r * .04), r * .82, _stroke(kSun, r * .07));
    }
  }
}

const String _glyphs = '\u265F\u265E\u265D\u265C\u265B\u265A';

/// [piece] uses the engine's codes (positive is white).
void drawChessPiece(Canvas c, int piece, Offset o, double size) {
  final g = _glyphs[piece.abs() - 1];
  final white = piece > 0;
  for (final outline in const [true, false]) {
    final paint = outline
        ? _stroke(white ? const Color(0xFF2B2A30) : const Color(0xFFF3EBD6), size * .055)
        : _fill(white ? const Color(0xFFFFFBEF) : const Color(0xFF2B2A30));
    final t = TextPainter(
      text: TextSpan(
        text: g,
        style: TextStyle(fontFamily: 'Pieces', fontSize: size * .8, height: 1, foreground: paint),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // Centre the drawn shape itself (it spans about 0 to .74 em above the
    // baseline); line boxes differ between platforms.
    final baseline = o.dy + size * .8 * .37;
    t.paint(
      c,
      Offset(o.dx - t.width / 2, baseline - t.computeDistanceToActualBaseline(TextBaseline.alphabetic)),
    );
  }
}

class _FnPainter extends CustomPainter {
  _FnPainter(this.fn, this.key);
  final void Function(Canvas, Size) fn;
  final Object key;
  @override
  void paint(Canvas canvas, Size size) => fn(canvas, size);
  @override
  bool shouldRepaint(_FnPainter old) => old.key != key;
}

/// A small drawing; [id] says when it has to be redrawn.
class Drawing extends StatelessWidget {
  const Drawing(this.id, this.draw, {super.key, this.width, this.height});
  final Object id;
  final void Function(Canvas, Size) draw;
  final double? width;
  final double? height;
  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width ?? double.infinity, height ?? width ?? double.infinity),
        painter: _FnPainter(draw, id),
      );
}

class ResourceIcon extends StatelessWidget {
  const ResourceIcon(this.resource, {super.key, this.size = 22});
  final int resource;
  final double size;
  @override
  Widget build(BuildContext context) => Drawing(
        (resource, size),
        (c, s) => drawResource(c, resource, s.center(Offset.zero), size),
        width: size,
      );
}

class Die extends StatelessWidget {
  const Die(this.value, {super.key, this.size = 40, this.red = false});
  final int value;
  final double size;
  final bool red;
  static const _pips = [
    [(0, 0)],
    [(-1, -1), (1, 1)],
    [(-1, -1), (0, 0), (1, 1)],
    [(-1, -1), (1, 1), (-1, 1), (1, -1)],
    [(-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)],
    [(-1, -1), (1, 1), (-1, 1), (1, -1), (-1, 0), (1, 0)],
  ];
  @override
  Widget build(BuildContext context) => Drawing((value, red), (c, s) {
        c.drawRRect(
          RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(size * .2)),
          _fill(red ? kCoral : kPaper),
        );
        for (final (x, y) in _pips[value - 1]) {
          c.drawCircle(
              s.center(Offset(x * size * .26, y * size * .26)), size * .09, _fill(red ? kPaper : kInk));
        }
      }, width: size);
}

/// Circle for red, diamond for blue, bar for nobody, cross for the trap.
void drawOwnerMark(Canvas c, int owner, Offset o, double s, Color col) {
  switch (owner) {
    case 0:
      c.drawCircle(o, s * .4, _fill(col));
    case 1:
      final r = s * .5;
      c.drawPath(
        Path()..addPolygon([o + Offset(0, -r), o + Offset(r, 0), o + Offset(0, r), o + Offset(-r, 0)], true),
        _fill(col),
      );
    case 2:
      c.drawLine(o - Offset(s * .32, 0), o + Offset(s * .32, 0), _stroke(col, s * .2));
    default:
      c.drawLine(o - Offset(s * .3, s * .3), o + Offset(s * .3, s * .3), _stroke(col, s * .22));
      c.drawLine(o + Offset(s * .3, -s * .3), o + Offset(-s * .3, s * .3), _stroke(col, s * .22));
  }
}

/// A word card, face up when [owner] is given.
void drawWordCard(Canvas c, Rect r, String word, int? owner) {
  const colors = [Color(0xFFD8433B), Color(0xFF2F74D0), Color(0xFFCDBE9C), Color(0xFF1B1B20)];
  final face = owner == null ? kPaper : colors[owner];
  final ink = owner == null || owner == 2 ? kInk : kPaper;
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.height * .16));
  c.drawRRect(rr.shift(Offset(0, r.height * .06)), _fill(const Color(0x40000000)));
  c.drawRRect(rr, _fill(face));
  if (owner != null)
    drawOwnerMark(c, owner, r.topRight + Offset(-r.height * .2, r.height * .2), r.height * .2, ink);
  final size = min(r.height * .3, r.width / max(word.length, 4) * 1.35);
  drawText(c, word, r.center + Offset(0, owner == null ? 0 : r.height * .06), size, ink);
}

/// The app's mark: two tumbling dice.
void drawLogo(Canvas c, Size s) {
  void die(Offset o, double r, double turn, Color face, Color pip, List<Offset> pips) {
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(turn);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2),
        Radius.circular(r * .42),
      ),
      _fill(face),
    );
    for (final p in pips) {
      c.drawCircle(p * r * .5, r * .17, _fill(pip));
    }
    c.restore();
  }

  final r = s.height * .3;
  die(Offset(s.width * .34, s.height * .4), r, -.28, kSun, kInk, const [
    Offset(-1, -1),
    Offset(1, 1),
    Offset.zero,
  ]);
  die(Offset(s.width * .69, s.height * .64), r, .3, kCoral, kPaper, const [
    Offset(-1, -1), Offset(1, 1), Offset(-1, 1), Offset(1, -1), //
  ]);
}

/// A faint board behind the home screen.
void drawBackdrop(Canvas c, Size s) {
  final q = max(s.shortestSide / 5, 90.0);
  c.save();
  c.clipRect(Offset.zero & s);
  c.translate(s.width, 0);
  c.rotate(.42);
  final p = _fill(const Color(0xFF1B3B43));
  for (var x = -9; x < 3; x++) {
    for (var y = -3; y < 12; y++) {
      if ((x + y).isEven) c.drawRect(Rect.fromLTWH(x * q, y * q, q, q), p);
    }
  }
  c.restore();
}

void drawIcon(Canvas c, IconData icon, Offset o, double size, Color col) {
  final t = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(
          fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: col, height: 1),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  t.paint(c, o - Offset(t.width / 2, t.height / 2));
}

/// A little house for the street band, or a hotel.
void drawBuilding(Canvas c, Offset o, double s, {bool hotel = false}) {
  final w = hotel ? s * .95 : s * .5;
  final p = Path()
    ..moveTo(o.dx - w, o.dy + s * .5)
    ..lineTo(o.dx - w, o.dy - s * .1)
    ..lineTo(o.dx - (hotel ? w * .55 : 0), o.dy - s * .6)
    ..lineTo(o.dx + (hotel ? w * .55 : 0), o.dy - s * .6)
    ..lineTo(o.dx + w, o.dy - s * .1)
    ..lineTo(o.dx + w, o.dy + s * .5)
    ..close();
  c.drawPath(p, _stroke(kInk, s * .2));
  c.drawPath(p, _fill(hotel ? kSun : const Color(0xFFFFFFFF)));
}

void drawLandBoard(Canvas c, Size size, LandGame g, List<int> shown, int? open) {
  final unit = LandPainter.unit(size);
  final u = min(unit.width, unit.height);
  final rr = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(u * .25));
  c.save();
  c.clipRRect(rr);
  c.drawRect(Offset.zero & size, _fill(const Color(0xFFDDEBDD)));
  final names = unit.width >= 40;
  final line = _stroke(const Color(0xFF2F4A50), max(1, u * .025));
  for (var i = 0; i < kBoardSize; i++) {
    final q = kSquares[i];
    final r = LandPainter.cell(i, size);
    final corner = i % 10 == 0;
    final side = i ~/ 10;
    c.drawRect(r, _fill(corner ? const Color(0xFFCFE0D3) : kPaper));
    // [w] runs along the edge of the board, [h] towards its middle.
    final flat = side.isEven;
    final w = flat ? r.width : r.height, h = flat ? r.height : r.width;
    final street = q.kind == SquareKind.street;
    final o = g.owner[i];
    c.save();
    c.translate(r.center.dx, r.center.dy);
    c.rotate(side * pi / 2);
    if (street) {
      c.drawRect(Rect.fromLTWH(-w / 2, -h / 2, w, h * .24), _fill(kGroupColors[q.group]));
      final l = g.level[i] ?? 0;
      final b = min(w * .21, h * .17);
      if (l == 5) {
        drawBuilding(c, Offset(0, -h * .38), b * 1.2, hotel: true);
      } else {
        for (var k = 0; k < l; k++) {
          drawBuilding(c, Offset((k - (l - 1) / 2) * w * .235, -h * .38), b);
        }
      }
    }
    if (o != null) {
      c.drawRect(Rect.fromLTWH(-w / 2, h * .38, w, h * .12), _fill(kSeatColors[o]));
      if (o == 2) c.drawLine(Offset(-w / 2, h * .38), Offset(w / 2, h * .38), line);
    }
    c.restore();
    // Pictures and words stay upright, in the space the bands leave free.
    final top = street ? h * .24 : 0.0, bottom = q.ownable ? h * .12 : 0.0;
    final area = switch (side) {
      0 => Rect.fromLTRB(r.left, r.top + top, r.right, r.bottom - bottom),
      1 => Rect.fromLTRB(r.left + bottom, r.top, r.right - top, r.bottom),
      2 => Rect.fromLTRB(r.left, r.top + bottom, r.right, r.bottom - top),
      _ => Rect.fromLTRB(r.left + top, r.top, r.right - bottom, r.bottom),
    };
    final mid = area.center;
    final icon = switch (q.kind) {
      SquareKind.start => Icons.flag,
      SquareKind.station => Icons.train,
      SquareKind.utility => isPower(i) ? Icons.bolt : Icons.water_drop,
      SquareKind.chance => Icons.question_mark,
      SquareKind.tax => Icons.receipt_long,
      SquareKind.jail => Icons.lock,
      SquareKind.rest => Icons.park,
      SquareKind.toJail => Icons.local_police,
      SquareKind.street => null,
    };
    final tall = area.height >= 52;
    if (icon != null) {
      final words = names && tall;
      drawIcon(c, icon, mid - Offset(0, words ? area.height * .16 : 0),
          min(area.shortestSide * (words ? .42 : .66), 44), kInk);
      if (words) {
        _wrapped(c, squareTitle(i), mid + Offset(0, area.height * .26),
            min(area.width * (corner ? .13 : .165), 15), area.width * .94, area.height * .4);
      }
    } else if (names) {
      _wrapped(c, squareTitle(i), mid - Offset(0, tall ? area.height * .12 : 0), min(area.width * .24, 16),
          area.width * .92, area.height * .8);
      if (tall) {
        drawText(c, '${q.price}', mid + Offset(0, area.height * .24), min(area.width * .18, 13),
            const Color(0xFF4A6166),
            weight: FontWeight.w600);
      }
    } else {
      // Too small for whole names: the first three letters.
      final short = squareTitle(i).substring(0, 3);
      drawText(c, app.turkish ? short.replaceAll('i', 'İ').toUpperCase() : short.toUpperCase(), mid, u * .34,
          kInk);
    }
    if (g.pledged.contains(i)) {
      c.drawRect(r, _fill(const Color(0xB3FFFFFF)));
      drawIcon(c, Icons.block, r.center, u * .7, const Color(0xFFC42B1F));
    }
    c.drawRect(r, line);
  }
  if (open != null) c.drawRect(LandPainter.cell(open, size).deflate(u * .04), _stroke(kSun, u * .11));
  c.restore();
  c.drawRRect(rr, _stroke(const Color(0xFF2F4A50), max(1.5, u * .05)));
  for (var i = 0; i < kBoardSize; i++) {
    final here = [
      for (var p = 0; p < shown.length; p++)
        if (!g.out[p] && g.piece[p] >= 0 && shown[p] == i) p,
    ];
    if (here.isEmpty) continue;
    final r = LandPainter.cell(i, size);
    final many = here.length > 1;
    for (final (k, p) in here.indexed) {
      final turn = k * 2 * pi / here.length;
      final o =
          r.center + (many ? Offset(cos(turn) * r.width * .24, sin(turn) * r.height * .24) : Offset.zero);
      drawToken(c, o, max(u * (many ? .32 : .42), 9), kSeatColors[p], g.piece[p], g.turn == p && !g.over);
    }
  }
}

/// One street as a card, used by the lessons.
void drawStreetCard(Canvas c, Rect r, int sq, int? owner, int level) {
  final q = kSquares[sq];
  final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * .08));
  c.save();
  c.clipRRect(rr);
  c.drawRect(r, _fill(kPaper));
  c.drawRect(Rect.fromLTWH(r.left, r.top, r.width, r.height * .25), _fill(kGroupColors[q.group]));
  if (owner != null) {
    c.drawRect(
        Rect.fromLTWH(r.left, r.bottom - r.height * .12, r.width, r.height * .12), _fill(kSeatColors[owner]));
  }
  c.restore();
  if (level == 5) {
    drawBuilding(c, Offset(r.center.dx, r.top + r.height * .13), r.width * .22, hotel: true);
  } else {
    for (var k = 0; k < level; k++) {
      drawBuilding(c, Offset(r.center.dx + (k - (level - 1) / 2) * r.width * .24, r.top + r.height * .13),
          r.width * .18);
    }
  }
  _wrapped(c, squareTitle(sq), r.center - Offset(0, r.height * .03), r.width * .17, r.width * .9);
  drawText(c, '₺${q.price}', Offset(r.center.dx, r.bottom - r.height * .22), r.width * .16, kInk);
}

/// A piece standing on a disc in its player's colour.
void drawToken(Canvas c, Offset o, double r, Color col, int piece, bool active) {
  c.drawCircle(o + Offset(0, r * .18), r * 1.12, _fill(const Color(0x55000000)));
  c.drawCircle(o, r * 1.16, _fill(active ? kSun : const Color(0xFFFFFFFF)));
  c.drawCircle(o, r, _fill(col));
  c.drawCircle(o, r, _stroke(kInk, r * .08));
  drawPiece(c, piece, o - Offset(0, r * .12), r * 1.75);
}

/// The pieces of the property game, cast in metal, about [s] tall.
void drawPiece(Canvas c, int piece, Offset o, double s) {
  c.save();
  c.translate(o.dx, o.dy);
  c.scale(s / 100);
  final edge = _stroke(kInk, 5);
  final metal = Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFFFFFFFF), Color(0xFFD3DADF), Color(0xFF8D99A3), Color(0xFFC3CCD2)],
      stops: [0, .35, .75, 1],
    ).createShader(const Rect.fromLTRB(-45, -48, 45, 48));
  final dark = _fill(const Color(0xFF5E6A74));
  final crease = _stroke(const Color(0xFF5E6A74), 3.5);
  final shine = _stroke(const Color(0xE6FFFFFF), 4);

  // Outlines first, so that the parts of one piece melt into each other.
  void cast(List<Path> parts) {
    for (final p in parts) {
      c.drawPath(p, edge..strokeWidth = 9);
    }
    for (final p in parts) {
      c.drawPath(p, metal);
    }
  }

  Path oval(double x, double y, double w, double h) =>
      Path()..addOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h));
  Path box(double l, double t, double r, double b, [double round = 4]) =>
      Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(l, t, r, b), Radius.circular(round)));
  Path poly(List<Offset> p) => Path()..addPolygon(p, true);
  void eye(double x, double y, [double r = 3.6]) => c.drawCircle(Offset(x, y), r, _fill(kInk));

  switch (piece) {
    case 0: // fox, sitting
      cast([
        Path()
          ..moveTo(8, 40)
          ..cubicTo(48, 46, 50, 8, 30, -6)
          ..cubicTo(34, 12, 24, 20, 8, 24)
          ..close(),
        Path()
          ..moveTo(-24, 42)
          ..cubicTo(-24, 14, -18, 0, -6, -6)
          ..cubicTo(14, 0, 22, 20, 18, 42)
          ..close(),
        poly(const [
          Offset(-32, -46),
          Offset(-15, -34),
          Offset(-1, -34),
          Offset(16, -46),
          Offset(17, -20),
          Offset(-8, 6),
          Offset(-33, -20)
        ]),
      ]);
      c.drawPath(
        poly(const [
          Offset(-32, -18),
          Offset(-15, -15),
          Offset(-8, -2),
          Offset(-1, -15),
          Offset(16, -18),
          Offset(-8, 6)
        ]),
        _fill(const Color(0xFFFFFFFF)),
      );
      eye(-17, -21);
      eye(1, -21);
      eye(-8, 3, 4);
      c.drawLine(const Offset(-8, 24), const Offset(-8, 40), crease);
    case 1: // elephant
      cast([
        box(-34, 14, -18, 42),
        box(6, 14, 22, 42),
        oval(-8, 4, 66, 50),
        oval(24, -12, 40, 40),
        Path()
          ..moveTo(28, -6)
          ..cubicTo(40, 4, 34, 24, 36, 34)
          ..quadraticBezierTo(42, 38, 46, 31)
          ..lineTo(48, 37)
          ..cubicTo(42, 48, 28, 44, 27, 32)
          ..cubicTo(26, 20, 24, 8, 20, 2)
          ..close(),
      ]);
      c.drawPath(oval(9, -10, 26, 34), dark);
      c.drawPath(oval(8, -11, 21, 29), metal);
      eye(31, -15);
      c.drawArc(const Rect.fromLTRB(-36, -18, 6, 24), 3.6, 1.2, false, shine);
    case 2: // rabbit
      cast([
        oval(-30, 26, 18, 18),
        oval(-6, 22, 50, 42),
        oval(14, -4, 34, 32),
        Path()
          ..addOval(const Rect.fromLTRB(-1, -50, 11, -10))
          ..addOval(const Rect.fromLTRB(14, -50, 26, -10)),
        oval(8, 40, 34, 11),
      ]);
      c.drawLine(const Offset(5, -41), const Offset(5, -20), crease);
      c.drawLine(const Offset(20, -41), const Offset(20, -20), crease);
      eye(19, -7);
      eye(30, 0, 2.8);
      c.drawArc(const Rect.fromLTRB(-24, 12, 6, 42), 2.9, 2.4, false, crease);
    case 3: // owl
      cast([
        Path()
          ..moveTo(-27, -46)
          ..quadraticBezierTo(0, -30, 27, -46)
          ..cubicTo(35, -8, 34, 36, 0, 42)
          ..cubicTo(-34, 36, -35, -8, -27, -46)
          ..close(),
      ]);
      c.drawPath(oval(0, 22, 32, 34), dark);
      c.drawPath(oval(0, 22, 27, 29), metal);
      for (final y in const [14.0, 23.0]) {
        c.drawArc(Rect.fromLTRB(-9, y, 0, y + 7), 0, pi, false, crease);
        c.drawArc(Rect.fromLTRB(0, y, 9, y + 7), 0, pi, false, crease);
      }
      for (final x in const [-13.0, 13.0]) {
        c.drawCircle(Offset(x, -17), 13, _fill(kInk));
        c.drawCircle(Offset(x, -17), 10, _fill(const Color(0xFFFFFFFF)));
        eye(x, -17, 5.5);
      }
      c.drawPath(poly(const [Offset(-6, -10), Offset(6, -10), Offset(0, 1)]), _fill(kInk));
    case 4: // teapot
      c.drawArc(const Rect.fromLTRB(16, -16, 48, 22), -1.7, 3.6, false, _stroke(kInk, 14));
      c.drawArc(const Rect.fromLTRB(16, -16, 48, 22), -1.7, 3.6, false, _stroke(const Color(0xFFA9B4BC), 6));
      cast([
        Path()
          ..moveTo(-20, 22)
          ..cubicTo(-38, 14, -32, -6, -47, -14)
          ..lineTo(-36, -20)
          ..cubicTo(-24, -12, -24, -2, -14, 0)
          ..close(),
        oval(0, 10, 58, 50),
        box(-17, 32, 17, 41),
        oval(0, -16, 38, 13),
        oval(0, -28, 13, 13),
      ]);
      c.drawArc(const Rect.fromLTRB(-20, -14, 20, -6), 0, pi, false, crease);
      c.drawArc(const Rect.fromLTRB(-20, -6, 16, 30), 2.8, 1, false, shine);
    case 5: // crown
      cast([
        Path()
          ..moveTo(-34, 26)
          ..lineTo(-42, -20)
          ..lineTo(-20, 0)
          ..lineTo(0, -34)
          ..lineTo(20, 0)
          ..lineTo(42, -20)
          ..lineTo(34, 26)
          ..close(),
        box(-36, 24, 36, 40),
        oval(-42, -22, 13, 13),
        oval(0, -38, 14, 14),
        oval(42, -22, 13, 13),
      ]);
      c.drawLine(const Offset(-33, 24), const Offset(33, 24), crease);
      for (final x in const [-20.0, 0.0, 20.0]) {
        c.drawCircle(Offset(x, 32), 4, dark);
      }
      c.drawPath(poly(const [Offset(0, -10), Offset(8, 2), Offset(0, 14), Offset(-8, 2)]), dark);
    case 6: // plane, seen from above
      c.rotate(.6);
      cast([
        poly(const [Offset(-6, -14), Offset(-46, 12), Offset(-46, 21), Offset(-6, 11)]),
        poly(const [Offset(6, -14), Offset(46, 12), Offset(46, 21), Offset(6, 11)]),
        poly(const [
          Offset(0, 24),
          Offset(-19, 38),
          Offset(-19, 45),
          Offset(0, 40),
          Offset(19, 45),
          Offset(19, 38)
        ]),
        Path()
          ..moveTo(0, -50)
          ..cubicTo(11, -40, 10, -10, 5, 42)
          ..lineTo(-5, 42)
          ..cubicTo(-10, -10, -11, -40, 0, -50)
          ..close(),
      ]);
      c.drawPath(oval(0, -34, 9, 8), _fill(kInk));
      c.drawLine(const Offset(0, -20), const Offset(0, 26), crease);
    default: // steam engine
      cast([
        box(12, -32, 40, 24),
        box(6, -42, 46, -31),
        box(-36, -10, 18, 20, 11),
        poly(const [Offset(-32, -10), Offset(-35, -38), Offset(-13, -38), Offset(-16, -10)]),
        oval(0, -11, 15, 15),
        poly(const [Offset(-34, 14), Offset(-48, 38), Offset(-30, 38)]),
        box(-34, 16, 42, 28),
      ]);
      c.drawPath(box(19, -24, 33, -7, 3), _fill(kInk));
      c.drawLine(const Offset(-26, -2), const Offset(8, -2), shine);
      for (final (x, r) in const [(-21.0, 9.0), (1.0, 9.0), (27.0, 13.0)]) {
        c.drawCircle(Offset(x, 43 - r), r + 2, _fill(kInk));
        c.drawCircle(Offset(x, 43 - r), r - 1.5, metal);
        c.drawCircle(Offset(x, 43 - r), 3, _fill(kInk));
      }
  }
  c.restore();
}

void _wrapped(Canvas c, String s, Offset o, double size, double width, [double height = double.infinity]) {
  TextPainter lay(String text, double size) => TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Figtree',
            fontWeight: FontWeight.w600,
            fontSize: size,
            color: kInk,
            height: 1.08,
          ),
        ),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
      );
  // Long single words shrink instead of breaking.
  final longest = s.split(' ').map((w) => (lay(w, size)..layout()).width).reduce(max);
  var fit = longest > width ? size * width / longest * .96 : size;
  var t = lay(s, fit)..layout(maxWidth: width);
  while (t.height > height && fit > 5) {
    fit *= .92;
    t = lay(s, fit)..layout(maxWidth: width);
  }
  t.paint(c, o - Offset(t.width / 2, t.height / 2));
}

/// Lid art for the home screen.
void drawLid(Canvas c, Size s, String game) {
  c.save();
  c.clipRect(Offset.zero & s);
  switch (game) {
    case 'chess':
      c.drawRect(Offset.zero & s, _fill(const Color(0xFF5E8A7B)));
      final q = max(s.height / 3, 56.0);
      for (var y = 0; y * q < s.height; y++) {
        for (var x = 0; x * q < s.width + q; x++) {
          if ((x + y).isEven) {
            c.drawRect(Rect.fromLTWH(s.width - (x + 1) * q, y * q, q, q), _fill(const Color(0xFF517A6D)));
          }
        }
      }
      final z = min(min(s.height * .86, 230.0), s.width * .62);
      drawChessPiece(c, -5, Offset(s.width - z * .98, s.height * .5), z * .86);
      drawChessPiece(c, 2, Offset(s.width - z * .42, s.height * .56), z);
    case 'checkers':
      c.drawRect(Offset.zero & s, _fill(const Color(0xFFC0553A)));
      final q = max(s.height / 3, 56.0);
      for (var y = 0; y * q < s.height; y++) {
        for (var x = 0; x * q < s.width + q; x++) {
          if ((x + y).isOdd) {
            c.drawRect(Rect.fromLTWH(s.width - (x + 1) * q, y * q, q, q), _fill(const Color(0xFFE9C9A0)));
          }
        }
      }
      final r = q * .4;
      for (final (x, y, w, k) in const [
        (0, 0, false, false),
        (2, 0, false, false),
        (1, 1, true, true),
        (0, 2, true, false),
        (2, 2, true, false),
      ]) {
        drawStone(c, Offset(s.width - (x + .5) * q, (y + .5) * q), r, w, k);
      }
    case 'land':
      c.drawRect(Offset.zero & s, _fill(const Color(0xFF7FB58A)));
      final w = min(max(s.height / 3.1, 52.0), s.width * .36);
      c.save();
      c.translate(s.width - w * 1.62, s.height * .52);
      c.rotate(-.2);
      for (var k = -5; k < 3; k++) {
        final r = Rect.fromLTWH(k * w - w / 2, -w * .72, w, w * 1.44);
        c.drawRect(r, _fill(kPaper));
        c.drawRect(Rect.fromLTWH(r.left, r.top, w, w * .36), _fill(kGroupColors[(k + 8) % 8]));
        c.drawRect(r, _stroke(kInk, w * .035));
        if (k == 0) drawBuilding(c, Offset(0, -w * .54), w * .24, hotel: true);
        if (k == -1) {
          drawBuilding(c, Offset(-w * 1.16, -w * .54), w * .2);
          drawBuilding(c, Offset(-w * .84, -w * .54), w * .2);
        }
      }
      drawToken(c, Offset(0, w * .18), w * .3, kSeatColors[0], 3, true);
      drawToken(c, Offset(-w * 1.02, w * .2), w * .3, kSeatColors[1], 0, false);
      c.restore();
    case 'vault':
      drawVaultLid(c, s);
    case 'words':
      c.drawRect(Offset.zero & s, _fill(const Color(0xFF5B4B8A)));
      final h = min(max(s.height / 3.4, 46.0), s.width * .31), w = h * 1.55, gap = h * .14;
      final cards = app.turkish
          ? const [
              ('deniz', 1),
              ('anahtar', null),
              ('köprü', 0),
              ('elma', null),
              ('roket', 0),
              ('sis', null),
              ('kedi', 2),
              ('ay', null),
              ('şapka', 1)
            ]
          : const [
              ('sea', 1),
              ('key', null),
              ('bridge', 0),
              ('apple', null),
              ('rocket', 0),
              ('fog', null),
              ('cat', 2),
              ('moon', null),
              ('hat', 1)
            ];
      c.save();
      c.translate(s.width - w * 1.45, s.height / 2);
      c.rotate(-.13);
      for (var k = 0; k < 9; k++) {
        final x = (k % 3 - 1) * (w + gap), y = (k ~/ 3 - 1) * (h + gap);
        drawWordCard(c, Rect.fromCenter(center: Offset(x, y), width: w, height: h), cards[k].$1, cards[k].$2);
      }
      c.restore();
    default:
      c.drawRect(Offset.zero & s, _fill(kSea));
      final r = max(s.height * .3, 48.0);
      final w = r * sqrt(3);
      final base = Offset(s.width - w * .55, s.height * .5);
      for (final (x, y, t) in const [
        (0.0, 0, 3),
        (-1.0, 0, 0),
        (.5, -1, 4),
        (-.5, -1, 2),
        (.5, 1, 1),
        (-.5, 1, 4),
        (-1.5, 1, 3),
      ]) {
        drawTile(c, t, base + Offset(x * w, y * r * 1.5), r);
      }
      drawNumber(c, 8, base, r);
      drawNumber(c, 5, base - Offset(w, 0), r);
      final v = base + Offset(-w / 2, -r / 2), v2 = base + Offset(-w / 2, r / 2);
      drawRoad(c, v, v2, r * .15, kSeatColors[0]);
      drawHouse(c, v, r * .3, kSeatColors[0]);
      drawCity(c, v2 + Offset(0, r * .02), r * .32, kSeatColors[1]);
  }
  c.restore();
}

/// The colony board. [scale] is the hex side length in pixels.
class ColonyPainter extends CustomPainter {
  ColonyPainter(this.g, this.mode, this.spots, this.picked, this.color);
  final CatanGame g;

  /// 'corner', 'edge', 'hex' or '' when nothing can be tapped.
  final String mode;
  final List<int> spots;
  final int? picked;
  final Color color;

  /// How far the sea reaches beyond the middle of the outer hexes.
  static const _sea = 1.95;

  static double scaleFor(Size s, Topology t) =>
      min(s.width / (2 * (t.hexX.reduce(max) + _sea)), s.height / (2 * (t.hexY.reduce(max) + _sea)));

  static Offset spot(Size s, Topology t, String mode, int i) {
    final p = switch (mode) {
      'corner' => Offset(t.vx[i], t.vy[i]),
      'edge' => Offset(
          (t.vx[t.edges[i][0]] + t.vx[t.edges[i][1]]) / 2,
          (t.vy[t.edges[i][0]] + t.vy[t.edges[i][1]]) / 2,
        ),
      _ => Offset(t.hexX[i], t.hexY[i]),
    };
    return s.center(p * scaleFor(s, t));
  }

  @override
  void paint(Canvas c, Size s) {
    final t = g.island;
    final k = scaleFor(s, t);
    Offset v(int i) => spot(s, t, 'corner', i);
    Offset h(int i) => spot(s, t, 'hex', i);
    final hexes = g.terrain.length;
    for (var i = 0; i < hexes; i++) {
      c.drawCircle(h(i), k * _sea, _fill(kSea));
    }
    for (var i = 0; i < hexes; i++) {
      c.drawPath(hexPath(h(i), k * 1.12), _fill(const Color(0xFF6FB9CF)));
    }
    for (final e in g.harbors.entries) {
      final a = v(t.edges[e.key][0]), b = v(t.edges[e.key][1]);
      final mid = Offset.lerp(a, b, .5)!;
      final inland = h(t.edgeHexes[e.key][0]);
      final o = mid + (mid - inland) * .62;
      final dock = _stroke(const Color(0xFF7A5636), k * .09);
      c.drawLine(a, o, dock);
      c.drawLine(b, o, dock);
      c.drawCircle(o, k * .37, _fill(const Color(0xFF7A5636)));
      c.drawCircle(o, k * .32, _fill(kPaper));
      if (e.value < 5) {
        drawResource(c, e.value, o - Offset(0, k * .08), k * .36);
        drawText(c, '2:1', o + Offset(0, k * .19), k * .17, kInk);
      } else {
        drawText(c, '3:1', o, k * .25, kInk);
      }
    }
    for (var i = 0; i < hexes; i++) {
      drawTile(c, g.terrain[i], h(i), k);
      if (g.numbers[i] > 0) drawNumber(c, g.numbers[i], h(i) + Offset(0, k * .06), k);
    }
    drawRobber(c, h(g.robber) + Offset(g.terrain[g.robber] == 5 ? 0 : k * .47, k * .05), k * .46);
    for (final r in g.roads.entries) {
      drawRoad(c, v(t.edges[r.key][0]), v(t.edges[r.key][1]), k * .14, kSeatColors[r.value]);
    }
    for (final x in g.settlements.entries) {
      drawHouse(c, v(x.key), k * .32, kSeatColors[x.value]);
    }
    for (final x in g.cities.entries) {
      drawCity(c, v(x.key), k * .34, kSeatColors[x.value]);
    }
    for (final i in spots) {
      final o = spot(s, t, mode, i);
      if (i == picked) continue;
      if (mode == 'hex') {
        c.drawPath(hexPath(o, k * .8), _stroke(kPaper.withValues(alpha: .85), k * .06));
      } else {
        c.drawCircle(o, k * .19, _fill(kInk.withValues(alpha: .55)));
        c.drawCircle(o, k * .14, _fill(kSun));
      }
    }
    final p = picked;
    if (p != null) {
      final o = spot(s, t, mode, p);
      switch (mode) {
        case 'edge':
          drawRoad(c, v(t.edges[p][0]), v(t.edges[p][1]), k * .17, color);
          c.drawCircle(o, k * .42, _stroke(kSun, k * .09));
        case 'corner':
          g.settlements.containsKey(p) ? drawCity(c, o, k * .38, color) : drawHouse(c, o, k * .36, color);
          c.drawCircle(o, k * .48, _stroke(kSun, k * .09));
        default:
          c.drawPath(hexPath(o, k * .86), _stroke(kSun, k * .12));
      }
    }
  }

  @override
  bool shouldRepaint(ColonyPainter old) => true;
}
