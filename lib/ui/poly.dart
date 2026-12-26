import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A point; y points up.
typedef V3 = (double, double, double);

class Face {
  const Face(this.points, this.color);
  final List<V3> points;
  final Color color;
}

/// A model of a few flat faces, enough for game pieces.
class Mesh {
  Mesh([List<Face>? faces]) : faces = faces ?? [];
  final List<Face> faces;

  /// Turns an outline of (radius, height) pairs, bottom to top.
  factory Mesh.lathe(List<(double, double)> line, Color col, {int n = 8, double turn = 0}) {
    final m = Mesh();
    V3 at((double, double) p, int i) {
      final a = (i + turn) * 2 * pi / n;
      return (cos(a) * p.$1, p.$2, sin(a) * p.$1);
    }

    for (var k = 0; k + 1 < line.length; k++) {
      for (var i = 0; i < n; i++) {
        final a = at(line[k], i), b = at(line[k + 1], i), c = at(line[k + 1], i + 1), d = at(line[k], i + 1);
        m.faces.add(Face([
          if (line[k].$1 > 0) a,
          b,
          if (line[k + 1].$1 > 0) c,
          d,
        ], col));
      }
    }
    if (line.last.$1 > 0) m.faces.add(Face([for (var i = n; i > 0; i--) at(line.last, i)], col));
    return m;
  }

  factory Mesh.box(double x0, double y0, double z0, double x1, double y1, double z1, Color col) => Mesh([
        Face([(x0, y1, z0), (x0, y1, z1), (x1, y1, z1), (x1, y1, z0)], col),
        Face([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], col),
        Face([(x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0)], col),
        Face([(x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1)], col),
        Face([(x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0)], col),
      ]);

  /// A flat outline in x and y (counter-clockwise), [half] thick to each side
  /// and swelling to [bulge] around [mid].
  factory Mesh.cut(List<(double, double)> line, double half, double bulge, (double, double) mid, Color col) {
    final m = Mesh();
    for (var i = 0; i < line.length; i++) {
      final a = line[i], b = line[(i + 1) % line.length];
      m.faces.add(Face([(a.$1, a.$2, half), (b.$1, b.$2, half), (mid.$1, mid.$2, bulge)], col));
      m.faces.add(Face([(b.$1, b.$2, -half), (a.$1, a.$2, -half), (mid.$1, mid.$2, -bulge)], col));
      m.faces
          .add(Face([(a.$1, a.$2, -half), (b.$1, b.$2, -half), (b.$1, b.$2, half), (a.$1, a.$2, half)], col));
    }
    return m;
  }

  /// A house with its ridge along x.
  factory Mesh.house(double w, double d, double wall, double ridge, Color walls, Color roof) => Mesh([
        ...Mesh.box(-w, 0, -d, w, wall, d, walls).faces.skip(1),
        Face([(w, wall, d), (w, wall, -d), (w, ridge, 0)], walls),
        Face([(-w, wall, -d), (-w, wall, d), (-w, ridge, 0)], walls),
        Face([(-w, wall, d), (w, wall, d), (w, ridge, 0), (-w, ridge, 0)], roof),
        Face([(w, wall, -d), (-w, wall, -d), (-w, ridge, 0), (w, ridge, 0)], roof),
      ]);

  Mesh _map(V3 Function(V3) f) => Mesh([
        for (final x in faces) Face([for (final p in x.points) f(p)], x.color)
      ]);
  Mesh move(double x, double y, double z) => _map((p) => (p.$1 + x, p.$2 + y, p.$3 + z));
  Mesh grow(double k) => _map((p) => (p.$1 * k, p.$2 * k, p.$3 * k));
  Mesh spin(double a) => _map((p) => (p.$1 * cos(a) + p.$3 * sin(a), p.$2, p.$3 * cos(a) - p.$1 * sin(a)));
  Mesh operator +(Mesh o) => Mesh([...faces, ...o.faces]);

  /// Finished pictures of models. Boards redraw many times a second while a
  /// piece slides, and most pieces look the same every time.
  static final Map<Object, (ui.Image, Rect)> _sprites = {};

  /// Draws the model with its origin at [o], [size] pixels per unit, seen
  /// from [tilt] above the horizon. Models made on the spot are not [kept].
  void draw(Canvas c, Offset o, double size,
      {double turn = .5, double tilt = .6, Color? outline, double line = .06, bool kept = true}) {
    if (!kept) {
      _render(c, o, size, turn, tilt, outline, line);
      return;
    }
    final sharp = ui.PlatformDispatcher.instance.views.first.devicePixelRatio.clamp(1.0, 3.0) * 1.25;
    final key = (identityHashCode(this), (size * 4).round(), (turn * 50).round(), tilt, outline, sharp);
    var hit = _sprites.remove(key);
    if (hit == null) {
      final reach = 1.0 +
          faces.fold(0.0, (n, f) => f.points.fold(n, (n, p) => max(n, p.$1.abs() + p.$2.abs() + p.$3.abs())));
      final r = Rect.fromLTRB(-reach, -reach, reach, reach * .7);
      final w = (r.width * size * sharp).ceil(), h = (r.height * size * sharp).ceil();
      if (w > 1600 || h > 1600 || w < 1 || h < 1) {
        _render(c, o, size, turn, tilt, outline, line);
        return;
      }
      final rec = ui.PictureRecorder();
      final low = Canvas(rec)..scale(sharp);
      _render(low, -r.topLeft * size, size, turn, tilt, outline, line);
      final pic = rec.endRecording();
      hit = (pic.toImageSync(w, h), Rect.fromLTWH(r.left * size, r.top * size, w / sharp, h / sharp));
      pic.dispose();
    }
    _sprites[key] = hit; // the most recently used ones are last
    if (_sprites.length > 260) _sprites.remove(_sprites.keys.first)!.$1.dispose();
    final (img, at) = hit;
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()), at.shift(o),
        Paint()..filterQuality = FilterQuality.medium);
  }

  void _render(Canvas c, Offset o, double size, double turn, double tilt, Color? outline, double line) {
    final ct = cos(turn), st = sin(turn), cp = cos(tilt), sp = sin(tilt);
    V3 eye(V3 p) {
      final x = p.$1 * ct + p.$3 * st, z = p.$3 * ct - p.$1 * st;
      return (x, p.$2 * cp - z * sp, p.$2 * sp + z * cp);
    }

    final seen = <(double, Path, Color)>[];
    for (final f in faces) {
      final q = [for (final p in f.points) eye(p)];
      if (q.length < 3) continue;
      final (ax, ay, az) = q[0];
      final (bx, by, bz) = q[1];
      final (cx, cy, cz) = q[2];
      final ux = bx - ax, uy = by - ay, uz = bz - az, vx = cx - ax, vy = cy - ay, vz = cz - az;
      final nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      final len = sqrt(nx * nx + ny * ny + nz * nz);
      if (len < 1e-9 || nz <= 1e-9) continue;
      final lit = (-.52 * nx + .66 * ny + .54 * nz) / len;
      final path = Path()..addPolygon([for (final p in q) o + Offset(p.$1, -p.$2) * size], true);
      seen.add((q.fold(0.0, (n, p) => n + p.$3) / q.length, path, shade(f.color, lit)));
    }
    seen.sort((a, b) => a.$1.compareTo(b.$1));
    if (outline != null) {
      final rim = Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = size * line * 2;
      for (final (_, p, _) in seen) {
        c.drawPath(p, rim);
      }
    }
    for (final (_, p, col) in seen) {
      c.drawPath(p, Paint()..color = col);
      // Closes the hairlines between neighbours.
      c.drawPath(
          p,
          Paint()
            ..color = col
            ..style = PaintingStyle.stroke
            ..strokeWidth = .7);
    }
  }

  static Color shade(Color c, double lit) => lit > .55
      ? Color.lerp(c, const Color(0xFFFFF3D2), (lit - .55) * .75)!
      : Color.lerp(c, const Color(0xFF211A33), (.55 - lit).clamp(0, 1.1) * .62)!;
}

// ---- Models ----

final Map<Object, Mesh> _shop = {};
Mesh _model(Object key, Mesh Function() make) => _shop[key] ??= make();

const List<(double, double)> _foot = [(.37, 0), (.37, .1), (.29, .17), (.27, .24)];

/// [kind] is 1 to 6: pawn, knight, bishop, rook, queen, king.
Mesh chessMesh(int kind, Color col, Color trim) => _model((kind, col), () {
      switch (kind) {
        case 1:
          return Mesh.lathe(const [
            (.33, 0), (.33, .09), (.25, .16), (.13, .3), (.11, .48), (.2, .54), (.11, .6), (.2, .72),
            (.2, .82),
            (.11, .94), (0, .97), //
          ], col);
        case 2:
          return Mesh.lathe(_foot, col) +
              Mesh.cut(
                  const [
                    (-.24, .2), (.25, .2), (.27, .5), (.2, .86), (.06, 1.1), (.02, 1.24), (-.08, 1.08),
                    (-.34, .84),
                    (-.4, .68), (-.3, .6), (-.12, .72), (-.06, .64), (-.2, .42), //
                  ],
                  .1,
                  .2,
                  (.05, .74),
                  col) +
              Mesh.box(-.13, .9, -.18, -.07, .96, .18, trim);
        case 3:
          return Mesh.lathe(const [
                ..._foot, (.13, .42), (.1, .72), (.2, .78), (.12, .84), (.2, 1), (.15, 1.14), (.05, 1.27), //
              ], col) +
              Mesh.lathe(const [(0, 1.24), (.07, 1.31), (0, 1.38)], trim, n: 6);
        case 4:
          final wall = [
            for (var i = 0; i < 4; i++) Mesh.box(-.08, .92, .15, .08, 1.06, .29, col).spin(i * pi / 2 + .4)
          ];
          return wall.fold(
              Mesh.lathe(
                  const [(.38, 0), (.38, .12), (.29, .2), (.21, .34), (.19, .68), (.3, .78), (.3, .92)], col),
              (a, b) => a + b);
        case 5:
          final points = [
            for (var i = 0; i < 6; i++)
              Mesh.lathe(const [(.08, 0), (0, .2)], trim, n: 4)
                  .move(cos(i * pi / 3) * .19, 1.12, sin(i * pi / 3) * .19),
          ];
          return points.fold(
              Mesh.lathe(const [
                    ..._foot, (.14, .44), (.11, .76), (.22, .83), (.13, .9), (.26, 1.14), //
                  ], col) +
                  Mesh.lathe(const [(0, 1.14), (.1, 1.22), (.08, 1.32), (0, 1.38)], trim, n: 6),
              (a, b) => a + b);
        default:
          return Mesh.lathe(const [
                ..._foot, (.15, .44), (.12, .8), (.23, .87), (.14, .94), (.24, 1.16), (.1, 1.24), //
              ], col) +
              Mesh.box(-.045, 1.2, -.045, .045, 1.54, .045, trim) +
              Mesh.box(-.14, 1.33, -.045, .14, 1.42, .045, trim);
      }
    });

Mesh stoneMesh(Color col, Color ring, bool king) => _model(('stone', col, king), () {
      final disc = Mesh.lathe(const [(.92, 0), (1, .08), (1, .26), (.92, .34), (.74, .34)], col, n: 12) +
          Mesh.lathe(const [(.7, .29), (.5, .29)], ring, n: 12);
      if (!king) return disc;
      const gold = Color(0xFFE0A63A);
      final spikes = [
        for (var i = 0; i < 6; i++)
          Mesh.lathe(const [(.2, 0), (0, .5)], gold, n: 4)
              .move(cos(i * pi / 3) * .42, .62, sin(i * pi / 3) * .42),
      ];
      return spikes.fold(
          disc + Mesh.lathe(const [(.5, .32), (.6, .66), (.4, .66)], gold, n: 6), (a, b) => a + b);
    });

Mesh houseMesh(Color col) => _model(('house', col), () {
      final roof = Color.lerp(col, const Color(0xFF2A1C28), .42)!;
      return Mesh.house(.5, .4, .5, 1, col, roof);
    });

Mesh cityMesh(Color col) => _model(('city', col), () {
      final roof = Color.lerp(col, const Color(0xFF2A1C28), .42)!;
      return Mesh.house(.42, .36, .46, .82, col, roof).move(.38, 0, 0) +
          Mesh.box(-.72, 0, -.34, -.08, 1, .34, col) +
          Mesh.lathe(const [(.5, 1), (0, 1.55)], roof, n: 4, turn: .5).move(-.4, 0, 0) +
          Mesh.box(-.52, .5, .3, -.28, .76, .37, const Color(0xFFFFD77A));
    });

Mesh hotelMesh() => _model(
    'hotel',
    () =>
        Mesh.house(.9, .42, .62, 1.05, const Color(0xFFE0A63A), const Color(0xFF9C4A2B)) +
        Mesh.box(-.14, 0, .4, .14, .36, .46, const Color(0xFF4A3524)));

Mesh treeMesh(Color col) => _model(
    ('tree', col),
    () =>
        Mesh.lathe(const [(.1, 0), (.07, .3)], const Color(0xFF7A5436), n: 5) +
        Mesh.lathe(const [(.02, .24), (.42, .26), (.1, .78)], col, n: 6) +
        Mesh.lathe(const [(.02, .62), (.31, .64), (0, 1.2)], Color.lerp(col, const Color(0xFFE8E29A), .14)!,
            n: 6));

Mesh peakMesh() => _model('peak', () {
      Mesh peak(double r, double h, double turn) =>
          Mesh.lathe([(r, 0), (r * .62, h * .42), (r * .34, h * .7)], const Color(0xFF7E8093),
              n: 5, turn: turn) +
          Mesh.lathe([(r * .36, h * .69), (0, h)], const Color(0xFFF0EEE6), n: 5, turn: turn);
      return peak(.44, 1, .2).move(-.16, 0, 0) + peak(.32, .66, .6).move(.34, 0, .1);
    });

Mesh sheepMesh() => _model('sheep', () {
      const dark = Color(0xFF4A4048);
      Mesh leg(double x, double z) => Mesh.box(x - .05, 0, z - .05, x + .05, .26, z + .05, dark);
      return leg(-.2, -.12) +
          leg(.2, -.12) +
          leg(-.2, .12) +
          leg(.2, .12) +
          Mesh.lathe(const [(.2, .2), (.36, .36), (.32, .58), (.14, .7)], const Color(0xFFF4EEDC), n: 7) +
          Mesh.box(-.52, .34, -.11, -.3, .58, .11, dark);
    });

Mesh bricksMesh() => _model('bricks', () {
      Mesh b(double x, double y, double z, Color c) =>
          Mesh.box(x - .24, y, z - .13, x + .24, y + .22, z + .13, c);
      return b(-.27, 0, 0, const Color(0xFFC66A45)) +
          b(.27, 0, .02, const Color(0xFFD67A50)) +
          b(0, .23, 0, const Color(0xFFE08B5E));
    });

Mesh sheafMesh() => _model('sheaf', () {
      const straw = Color(0xFFE2B23C), band = Color(0xFF9A5A2B);
      return Mesh.lathe(const [(.26, 0), (.12, .4)], straw, n: 6) +
          Mesh.lathe(const [(.14, .38), (.14, .5)], band, n: 6) +
          Mesh.lathe(const [(.12, .5), (.34, .9), (.26, 1.06), (.08, 1.16)], const Color(0xFFF0C653), n: 7);
    });

Mesh robberMesh() => _model('robber', () {
      const cloak = Color(0xFF4A4660);
      return Mesh.lathe(const [(.42, 0), (.3, .4), (.16, .78)], cloak, n: 7) +
          Mesh.lathe(const [(.17, .74), (.25, .92), (.2, 1.12), (.02, 1.3)], const Color(0xFF5C5776), n: 7) +
          Mesh.box(-.13, .92, .16, -.04, 1, .26, const Color(0xFFFFC857)) +
          Mesh.box(.04, .92, .16, .13, 1, .26, const Color(0xFFFFC857));
    });

/// A die showing [value] on top; the sides follow from it.
Mesh dieMesh(int value, Color body, Color pip) => _model(('die', value, body), () {
      final cube = Mesh.box(-.5, -.5, -.5, .5, .5, .5, body);
      const spots = <List<(double, double)>>[
        [(0, 0)],
        [(-1, -1), (1, 1)],
        [(-1, -1), (0, 0), (1, 1)],
        [(-1, -1), (1, 1), (-1, 1), (1, -1)],
        [(-1, -1), (1, 1), (-1, 1), (1, -1), (0, 0)],
        [(-1, -1), (1, 1), (-1, 1), (1, -1), (-1, 0), (1, 0)],
      ];
      final front = value % 6 + 1 == 7 - value ? (value + 1) % 6 + 1 : value % 6 + 1;
      final side =
          [1, 2, 3, 4, 5, 6].firstWhere((v) => v != value && v != 7 - value && v != front && v != 7 - front);
      const r = .105, up = .502, g = .27;
      for (final (x, y) in spots[value - 1]) {
        cube.faces.add(Face([
          for (var i = 6; i > 0; i--) (x * g + cos(i * pi / 3) * r, up, y * g + sin(i * pi / 3) * r),
        ], pip));
      }
      for (final (x, y) in spots[front - 1]) {
        cube.faces.add(Face([
          for (var i = 0; i < 6; i++) (x * g + cos(i * pi / 3) * r, y * g + sin(i * pi / 3) * r, up),
        ], pip));
      }
      for (final (x, y) in spots[side - 1]) {
        for (final k in const [1.0, -1.0]) {
          cube.faces.add(Face([
            for (var i = 0; i < 6; i++)
              (k * up, y * g + sin(i * pi / 3) * r, -k * (x * g + cos(i * pi / 3) * r)),
          ], pip));
        }
      }
      return cube;
    });

/// Fills a flat outline as if it were cut from a solid: a rim that slopes
/// down on every side and a crown of flatter faces, each lit on its own.
void facet(Canvas c, Path p, Color col, {double step = 15}) {
  c.drawPath(p, Paint()..color = col);
  c.save();
  c.clipPath(p);
  var seed = 7;
  double wobble() => ((seed = (seed * 73 + 41) % 997) / 997 - .5);
  for (final m in p.computeMetrics()) {
    final n = (m.length / step).round().clamp(5, 16);
    final rim = <Offset>[], out = <Offset>[];
    for (var i = 0; i < n; i++) {
      final t = m.getTangentForOffset(m.length * (i + .5 + wobble() * .5) / n)!;
      rim.add(t.position);
    }
    final mid = rim.fold(Offset.zero, (a, b) => a + b) / n.toDouble();
    var area = 0.0;
    for (var i = 0; i < n; i++) {
      final a = rim[i], b = rim[(i + 1) % n];
      area += a.dx * b.dy - b.dx * a.dy;
    }
    final way = area > 0 ? 1.0 : -1.0;
    for (var i = 0; i < n; i++) {
      final a = rim[(i + n - 1) % n], b = rim[(i + 1) % n], d = b - a;
      final len = max(d.distance, 1e-6);
      out.add(Offset(d.dy, -d.dx) / len * way);
    }
    final crown = [for (final q in rim) Offset.lerp(q, mid, .42 + wobble() * .12)!];
    void face(List<Offset> q, Offset slope, double lean) {
      final k = sqrt(1 + slope.distanceSquared * lean * lean);
      final lit = (-.52 * slope.dx * lean - .66 * slope.dy * lean + .54) / k + wobble() * .16;
      final paint = Paint()..color = Mesh.shade(col, lit);
      final f = Path()..addPolygon(q, true);
      c.drawPath(f, paint);
      c.drawPath(
          f,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = .5);
    }

    for (var i = 0; i < n; i++) {
      final j = (i + 1) % n;
      final slope = (out[i] + out[j]) / 2;
      final a = rim[i] + out[i] * step, b = rim[j] + out[j] * step;
      face([a, b, crown[i]], slope, 1.15);
      face([b, crown[j], crown[i]], slope, .85);
      face([crown[i], crown[j], mid], slope, .32);
    }
  }
  c.restore();
}
