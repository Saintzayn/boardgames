import 'dart:math';

import 'package:flutter/material.dart';

import '../engine/catan.dart';
import '../engine/land.dart';
import 'app_state.dart';
import 'poly.dart';
import 'retro.dart';
import 'land_view.dart' show LandPainter, isPower, kGroupColors, squareTitle;
import 'theme.dart';
import 'vault_art.dart' show drawVaultLid;

/// Everything here is drawn by code: there are no image assets.

const List<Color> kTerrain = [
  Color(0xFF4E7F4C),
  Color(0xFFB9653F),
  Color(0xFF93AE55),
  Color(0xFFD9AE4B),
  Color(0xFF8B8A98),
  Color(0xFFD3BC86),
];
const Color kSea = Color(0xFF4C93A0);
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

/// The symbol of one resource, about [s] wide.
void drawResource(Canvas c, int r, Offset o, double s) {
  void at(Mesh m, double y, double k) =>
      m.draw(c, o + Offset(0, y * s), s * k, tilt: .45, outline: kInk, line: .045);
  switch (r) {
    case 0:
      at(treeMesh(const Color(0xFF3F7A45)), .48, .82);
    case 1:
      at(bricksMesh(), .24, .92);
    case 2:
      at(sheepMesh(), .36, 1.05);
    case 3:
      at(sheafMesh(), .46, .84);
    case 4:
      at(peakMesh(), .38, .92);
  }
}

/// A terrain tile with side [r].
void drawTile(Canvas c, int terrain, Offset o, double r) {
  c.drawPath(hexPath(o + Offset(0, r * .05), r), _fill(const Color(0xFF8A7650)));
  c.drawPath(hexPath(o, r), _fill(const Color(0xFFE0CFA0)));
  final p = hexPath(o, r * .93);
  c.save();
  c.clipPath(p);
  c.drawRect(Rect.fromCircle(center: o, radius: r), _fill(kTerrain[terrain]));
  // Uneven ground: a crooked fan of triangles.
  final rng = Random(terrain * 31 + (o.dx ~/ 7) * 5 + (o.dy ~/ 7));
  final ring = [
    for (var i = 0; i < 12; i++) Offset(sin(pi / 6 * i), -cos(pi / 6 * i)) * r * (i.isEven ? 1 : .87),
  ];
  final mids = [
    for (var i = 0; i < 6; i++)
      Offset(sin(pi / 3 * i + .4), -cos(pi / 3 * i + .4)) * r * (.36 + rng.nextDouble() * .26),
  ];
  void tri(Offset x, Offset y, Offset z) {
    final v = rng.nextDouble() * 2 - 1;
    c.drawPath(Path()..addPolygon([o + x, o + y, o + z], true),
        _fill(v > 0 ? Color.fromRGBO(255, 244, 200, v * .2) : Color.fromRGBO(30, 20, 40, -v * .2)));
  }

  for (var i = 0; i < 6; i++) {
    final a = mids[i], b = mids[(i + 1) % 6];
    tri(Offset.zero, a, b);
    tri(a, ring[i * 2], ring[i * 2 + 1]);
    tri(a, ring[i * 2 + 1], b);
    tri(b, ring[i * 2 + 1], ring[(i * 2 + 2) % 12]);
  }
  c.restore();
  void put(Mesh m, List<(double, double)> where, double k) {
    for (final (x, y) in where) {
      final at = o + Offset(x * r, y * r);
      c.drawOval(Rect.fromCenter(center: at + Offset(r * .03, 0), width: r * k * .8, height: r * k * .34),
          _fill(const Color(0x33201430)));
      m.draw(c, at, r * k, turn: .5 + x);
    }
  }

  switch (terrain) {
    case 0:
      put(treeMesh(const Color(0xFF3F7A45)),
          const [(0, -.42), (-.44, -.24), (.44, -.24), (-.6, .4), (.6, .4), (-.26, .74), (.26, .76)], .42);
    case 1:
      put(bricksMesh(), const [(-.32, -.36), (.34, -.42), (0, .74)], .5);
    case 2:
      put(sheepMesh(), const [(-.24, -.38), (.4, -.26), (-.5, .5), (.24, .8)], .46);
    case 3:
      put(sheafMesh(), const [(0, -.42), (-.42, -.22), (.42, -.22), (-.58, .46), (.58, .46), (0, .82)], .36);
    case 4:
      put(peakMesh(), const [(-.02, -.22)], .8);
      put(peakMesh(), const [(.06, .82)], .42);
    case 5:
      put(_cactus, const [(-.34, -.3), (.4, .5)], .5);
  }
}

final Mesh _cactus = Mesh.lathe(const [(.13, 0), (.13, .8), (.06, .92)], const Color(0xFF6E9450), n: 6) +
    Mesh.lathe(const [(.08, .3), (.08, .62), (.03, .7)], const Color(0xFF7DA55A), n: 5).move(.27, 0, 0) +
    Mesh.box(.1, .3, -.05, .3, .4, .05, const Color(0xFF6E9450));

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
  Retro.text(c, t, o - Offset(t.width / 2, t.height / 2), size);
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
  houseMesh(col)
      .draw(c, o + Offset(0, s * .38), s * 1.12, turn: .62, tilt: .62, outline: _edgeOf(col), line: .07);
}

void drawCity(Canvas c, Offset o, double s, Color col) {
  cityMesh(col)
      .draw(c, o + Offset(0, s * .5), s * 1.12, turn: .4, tilt: .55, outline: _edgeOf(col), line: .07);
}

void drawRoad(Canvas c, Offset a, Offset b, double w, Color col) {
  final p = Offset.lerp(a, b, .17)!, q = Offset.lerp(a, b, .83)!;
  final down = Offset(0, w * .38);
  Paint flat(Color x, double w) => _stroke(x, w)..strokeCap = StrokeCap.square;
  c.drawLine(p + down * .5, q + down * .5, flat(_edgeOf(col), w * 1.7));
  c.drawLine(p + down, q + down, flat(Color.lerp(col, const Color(0xFF211A33), .5)!, w));
  c.drawLine(p, q, flat(col, w));
  c.drawLine(p - down * .7, q - down * .7, flat(Color.lerp(col, const Color(0xFFFFF3D2), .45)!, w * .22));
}

void drawRobber(Canvas c, Offset o, double s) {
  robberMesh().draw(c, o + Offset(0, s * .5), s * 1.05,
      turn: .3, tilt: .4, outline: const Color(0xFFFBF6E6), line: .06);
}

void drawStone(Canvas c, Offset o, double r, bool white, bool king) {
  c.drawOval(Rect.fromCenter(center: o + Offset(r * .06, r * .3), width: r * 2.2, height: r * 1.8),
      _fill(const Color(0x40180F20)));
  stoneMesh(white ? const Color(0xFFEADFC4) : const Color(0xFF4B4556),
          white ? const Color(0xFFC2AE85) : const Color(0xFF352F42), king)
      .draw(c, o + Offset(0, r * (king ? .26 : .16)), r, turn: .26, tilt: .98, outline: kInk, line: .05);
}

/// [piece] uses the engine's codes (positive is white).
void drawChessPiece(Canvas c, int piece, Offset o, double size) {
  final white = piece > 0;
  c.drawOval(
      Rect.fromCenter(center: o + Offset(size * .04, size * .35), width: size * .62, height: size * .24),
      _fill(const Color(0x4D180F20)));
  chessMesh(piece.abs(), white ? const Color(0xFFF1E6CB) : const Color(0xFF57506B),
          white ? const Color(0xFFD9A441) : const Color(0xFFC0733C))
      .draw(c, o + Offset(0, size * .35), size * const [.72, .66, .62, .7, .6, .56][piece.abs() - 1],
          turn: piece.abs() == 2 ? .42 : .2,
          tilt: .42,
          outline: white ? const Color(0xFF33293A) : const Color(0xFF17111F),
          line: .035);
}

class _FnPainter extends CustomPainter {
  _FnPainter(this.fn, this.key, this.facets);
  final double facets;
  final void Function(Canvas, Size) fn;
  final Object key;
  @override
  void paint(Canvas canvas, Size size) => Retro.paint(canvas, size, fn, facets: facets);
  @override
  bool shouldRepaint(_FnPainter old) => old.key != key;
}

/// A small drawing; [id] says when it has to be redrawn.
class Drawing extends StatelessWidget {
  const Drawing(this.id, this.draw, {super.key, this.width, this.height, this.facets = .4});
  final double facets;
  final Object id;
  final void Function(Canvas, Size) draw;
  final double? width;
  final double? height;
  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(width ?? double.infinity, height ?? width ?? double.infinity),
        painter: _FnPainter(draw, id, facets),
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
  @override
  Widget build(BuildContext context) => Drawing(('die', value, red, size), (c, s) {
        dieMesh(value, red ? const Color(0xFFC8553D) : const Color(0xFFEDE1C4), red ? kPaper : kInk).draw(
            c, s.center(Offset(0, size * .02)), size * .66,
            turn: .24, tilt: 1.24, outline: kInk, line: .03);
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
  dieMesh(5, kSun, kInk).draw(c, Offset(s.width * .34, s.height * .4), s.height * .44,
      turn: .7, tilt: .75, outline: kInk, line: .04);
  dieMesh(4, kCoral, kPaper).draw(c, Offset(s.width * .68, s.height * .64), s.height * .42,
      turn: .25, tilt: .7, outline: kInk, line: .04);
}

/// A faint board behind the home screen.
void drawBackdrop(Canvas c, Size s) {
  final rng = Random(21);
  // Evening sky in broad steps, a low sun, and hills behind hills.
  const sky = [0xFF3E5A66, 0xFF4F6B70, 0xFF6B7F78, 0xFF93927A, 0xFFBFA173, 0xFFDDB277];
  for (var i = 0; i < sky.length; i++) {
    c.drawRect(Rect.fromLTRB(0, s.height * .105 * i, s.width, s.height), _fill(Color(sky[i])));
  }
  final sun = Offset(s.width * .74, s.height * .4);
  c.drawPath(
      Path()
        ..addPolygon(
            [for (var i = 0; i < 9; i++) sun + Offset(cos(i * pi / 4.5), sin(i * pi / 4.5)) * 58], true),
      _fill(const Color(0xFFF6DB9A)));
  void hills(double base, double height, double step, Color col) {
    var last = Offset(-step, s.height * base);
    var crest = true;
    for (var x = 0.0; last.dx < s.width; x += step) {
      final next = Offset(x + rng.nextDouble() * step * .4,
          s.height * base - (crest ? height * (.55 + rng.nextDouble() * .45) : 0));
      final foot = Offset((last.dx + next.dx) / 2 + step * .2, s.height);
      c.drawPath(Path()..addPolygon([last, next, Offset(next.dx, s.height), Offset(last.dx, s.height)], true),
          _fill(col));
      c.drawPath(Path()..addPolygon([last, next, foot], true),
          _fill(crest ? const Color(0x1FFFE9B8) : const Color(0x33201838)));
      last = next;
      crest = !crest;
    }
  }

  final u = max(s.shortestSide / 5, 80.0);
  hills(.56, u * 1.7, u * .95, const Color(0xFF7F8686));
  hills(.66, u * 1.15, u * .8, const Color(0xFF5F7570));
  hills(.77, u * .7, u * .9, const Color(0xFF486455));
  for (var i = 0; i < s.width / 34; i++) {
    final x = i * 34.0 + rng.nextDouble() * 26, k = 38 + rng.nextDouble() * 34;
    treeMesh(const Color(0xFF3F6B48))
        .draw(c, Offset(x, s.height * (.8 + rng.nextDouble() * .05)), k, turn: x);
  }
  hills(.88, u * .28, u * .8, const Color(0xFF3B5344));
  c.drawRect(Offset.zero & s, _fill(const Color(0x2E1C2430)));
}

/// Large worn blocks behind a running game.
void drawStoneWall(Canvas c, Size s) {
  final rng = Random(8);
  c.drawRect(Offset.zero & s, _fill(const Color(0xFF242A2C)));
  const h = 84.0;
  for (var y = 0; y * h < s.height; y++) {
    var x = -rng.nextInt(90).toDouble();
    while (x < s.width) {
      final w = 110.0 + rng.nextInt(90);
      final r = Rect.fromLTWH(x + 1.5, y * h + 1.5, w - 3, h - 3), q = r.deflate(9);
      final col = Color.lerp(const Color(0xFF364042), const Color(0xFF434C4A), rng.nextDouble())!;
      void side(List<Offset> p, double lit) =>
          c.drawPath(Path()..addPolygon(p, true), _fill(Mesh.shade(col, lit)));
      side([r.topLeft, r.topRight, q.topRight, q.topLeft], .78);
      side([r.topLeft, q.topLeft, q.bottomLeft, r.bottomLeft], .68);
      side([r.topRight, r.bottomRight, q.bottomRight, q.topRight], .3);
      side([r.bottomLeft, q.bottomLeft, q.bottomRight, r.bottomRight], .2);
      final m = q.center + Offset((rng.nextDouble() - .5) * q.width * .5, (rng.nextDouble() - .5) * 20);
      side([q.topLeft, q.topRight, m], .6);
      side([q.topRight, q.bottomRight, m], .5);
      side([q.bottomRight, q.bottomLeft, m], .46);
      side([q.bottomLeft, q.topLeft, m], .56);
      x += w;
    }
  }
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
  hotel
      ? hotelMesh().draw(c, o + Offset(0, s * .5), s * 1.05, turn: .3, tilt: .5, outline: kInk, line: .07)
      : houseMesh(const Color(0xFFF1E6CB))
          .draw(c, o + Offset(0, s * .5), s * 1.05, turn: .6, tilt: .5, outline: kInk, line: .09);
}

void drawLandBoard(Canvas c, Size size, LandGame g, List<int> shown, int? open) {
  final unit = LandPainter.unit(size);
  final u = min(unit.width, unit.height);
  final rr = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(u * .25));
  c.save();
  c.clipRRect(rr);
  c.drawRect(Offset.zero & size, _fill(const Color(0xFFB9C29A)));
  final names = unit.width >= 40;
  final line = _stroke(const Color(0xFF4A3F35), max(1, u * .025));
  for (var i = 0; i < kBoardSize; i++) {
    final q = kSquares[i];
    final r = LandPainter.cell(i, size);
    final corner = i % 10 == 0;
    final side = i ~/ 10;
    c.drawRect(r, _fill(corner ? const Color(0xFFC9BE97) : kPaper));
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
  _skyline(c, LandPainter.inner(size));
  if (open != null) c.drawRect(LandPainter.cell(open, size).deflate(u * .04), _stroke(kSun, u * .11));
  c.restore();
  c.drawRRect(rr, _stroke(const Color(0xFF4A3F35), max(1.5, u * .05)));
}

/// A small town along the lower edge of the board's middle.
void _skyline(Canvas c, Rect r) {
  final rng = Random(12);
  c.save();
  c.clipRect(r);
  const tones = [0xFFC9A877, 0xFFB98C6B, 0xFF9DA38A, 0xFFD6BE8E, 0xFFA7907F];
  final k = r.height * .1, n = (r.width / (k * 1.15)).ceil();
  for (final back in const [true, false]) {
    for (var i = 0; i <= n; i++) {
      final x = r.left + (i + (back ? .5 : 0)) * k * 1.15;
      final o = Offset(x, r.bottom - (back ? k * .75 : k * .1));
      // Low in the middle, so that the words there have room.
      final edge = ((x - r.center.dx).abs() / (r.width / 2)).clamp(0.0, 1.0);
      final h = (back ? .7 : .4) + edge * edge * (back ? 2.4 : 1.1) * (.6 + rng.nextDouble() * .5);
      final col = Color.lerp(Color(tones[rng.nextInt(5)]), const Color(0xFFB9C29A), back ? .5 : .25)!;
      if (!back && rng.nextInt(3) == 0) {
        treeMesh(const Color(0xFF6E9156)).draw(c, o, k * .8, turn: x, tilt: .3, kept: false);
      } else if (h > 1.3) {
        (Mesh.box(-.42, 0, -.4, .42, h, .4, col) + Mesh.box(-.26, h, -.24, .26, h + .22, .24, col))
            .draw(c, o, k, turn: .5, tilt: .3, kept: false);
      } else {
        Mesh.house(.46, .4, h * .75, h * .75 + .4, col,
                Color.lerp(const Color(0xFFA85B43), col, back ? .5 : .1)!)
            .draw(c, o, k, turn: .5, tilt: .3, kept: false);
      }
    }
  }
  c.restore();
}

void drawLandTokens(Canvas c, Size size, LandGame g, List<int> shown) {
  final unit = LandPainter.unit(size);
  final u = min(unit.width, unit.height);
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
  final metal = _fill(const Color(0xFFC6CDD2));
  final dark = _fill(const Color(0xFF5E6A74));
  final crease = _stroke(const Color(0xFF5E6A74), 3.5);
  final shine = _stroke(const Color(0xE6FFFFFF), 4);

  // Outlines first, so that the parts of one piece melt into each other.
  void cast(List<Path> parts) {
    for (final p in parts) {
      c.drawPath(p, edge..strokeWidth = 5);
    }
    for (final p in parts) {
      facet(c, p, const Color(0xFFC6CDD2));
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
  Retro.text(c, t, o - Offset(t.width / 2, t.height / 2), fit);
}

/// Lid art for the home screen.
void drawLid(Canvas c, Size s, String game) {
  c.save();
  c.clipRect(Offset.zero & s);
  switch (game) {
    case 'chess':
      c.drawRect(Offset.zero & s, _fill(const Color(0xFF7C8E72)));
      final q = max(s.height / 3, 56.0);
      for (var y = 0; y * q < s.height; y++) {
        for (var x = 0; x * q < s.width + q; x++) {
          if ((x + y).isEven) {
            c.drawRect(Rect.fromLTWH(s.width - (x + 1) * q, y * q, q, q), _fill(const Color(0xFF64775F)));
          }
        }
      }
      if (s.height > s.width * 1.2) {
        final z = s.width;
        drawChessPiece(c, -5, Offset(s.width * .62, s.height * .36), z * 1.05);
        drawChessPiece(c, 2, Offset(s.width * .38, s.height * .74), z * 1.1);
      } else {
        final z = min(min(s.height * .9, 230.0), s.width * .62);
        drawChessPiece(c, -5, Offset(s.width - z * 1.02, s.height * .5), z);
        drawChessPiece(c, 2, Offset(s.width - z * .4, s.height * .54), z);
      }
    case 'checkers':
      c.drawRect(Offset.zero & s, _fill(const Color(0xFF9C5A3E)));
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
      c.drawRect(Offset.zero & s, _fill(const Color(0xFF8E9E74)));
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
      c.drawRect(Offset.zero & s, _fill(const Color(0xFF5C5376)));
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
  void paint(Canvas c, Size s) => Retro.paint(c, s, _paint, facets: .3);

  void _paint(Canvas c, Size s) {
    final t = g.island;
    final k = scaleFor(s, t);
    Offset v(int i) => spot(s, t, 'corner', i);
    Offset h(int i) => spot(s, t, 'hex', i);
    final hexes = g.terrain.length;
    for (var i = 0; i < hexes; i++) {
      c.drawCircle(h(i), k * _sea, _fill(kSea));
    }
    for (var i = 0; i < hexes; i++) {
      c.drawPath(hexPath(h(i), k * 1.12), _fill(const Color(0xFF78B3B2)));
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
