import 'dart:math' as math;
import 'dart:ui';

import '../physics/flipper.dart';
import 'camera_projection.dart';

/// HD drawings of the parts whose original sprites are too small to
/// upscale well: the ball, the flippers and the plunger. They are drawn
/// as shapes, so they stay sharp at any zoom, and follow the physics
/// continuously instead of stepping through the original's frames.
abstract final class HdParts {
  /// A steel ball of [radius] screen pixels at [c], as the original's
  /// sprite: grey, with a large black reflection in the upper right, a white
  /// glint left of it, a light crescent along the lower right (the lit
  /// table) and a dark rim.
  static void ball(Canvas canvas, Offset c, double radius) {
    final r = radius;
    final rect = Rect.fromCircle(center: c, radius: r);
    Offset at(double x, double y) => c + Offset(x * r, y * r);
    canvas
      ..save()
      ..clipPath(Path()..addOval(rect))
      // Grey body, lighter left of centre.
      ..drawRect(
        rect,
        Paint()
          ..shader = Gradient.radial(
            at(-.25, -.05),
            r * 1.15,
            const [Color(0xFF9C9CA0), Color(0xFF86868A), Color(0xFF5E5E62)],
            const [0, .55, 1],
          ),
      )
      // The light crescent along the lower right.
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()
            ..addOval(Rect.fromCircle(center: at(.06, .1), radius: r * .98)),
          Path()
            ..addOval(Rect.fromCircle(center: at(-.12, -.17), radius: r * .84)),
        ),
        Paint()
          ..shader = Gradient.linear(
            at(-.5, .3),
            at(.6, .7),
            const [Color(0x00CFCFD4), Color(0xFFD2D2D8), Color(0xFFE2E2E8)],
            const [0, .5, 1],
          )
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .07),
      )
      // The black reflection, upper right of centre, leaning right at the
      // top.
      ..save()
      ..translate(at(.27, -.28).dx, at(.27, -.28).dy)
      ..rotate(.3)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * .76, height: r * 1.16),
        Paint()
          ..color = const Color(0xFF444448)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .08),
      )
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * .56, height: r * 1.0),
        Paint()
          ..color = const Color(0xFF0E0E10)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .04),
      )
      ..restore()
      // The glint: a white spot with a soft edge, upper left.
      ..drawCircle(
        at(-.28, -.25),
        r * .38,
        Paint()
          ..shader = Gradient.radial(
            at(-.28, -.25),
            r * .38,
            const [
              Color(0xFFFFFFFF),
              Color(0xFFF4F4F8),
              Color(0x70C8C8CC),
              Color(0x00B4B4B8),
            ],
            const [0, .42, .72, 1],
          ),
      )
      // Darker towards the rim: the sphere curving away.
      ..drawRect(
        rect,
        Paint()
          ..shader = Gradient.radial(
            c,
            r,
            const [Color(0x00000000), Color(0x00000000), Color(0x8C1C1C20)],
            const [0, .78, 1],
          ),
      )
      ..restore()
      ..drawCircle(
        c,
        r - .2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .4
          ..color = const Color(0xB0303034),
      );
  }

  /// A flipper: grey top with a red rubber rim, standing [height] table
  /// units above the playfield, at its current angle and length.
  static void flipper(
    Canvas canvas,
    CameraProjection projection,
    Flipper f, {
    required double height,
    required double rim,
  }) {
    Path project(List<(double, double)> pts, double z) {
      final path = Path();
      for (var i = 0; i < pts.length; i++) {
        final p = projection.toScreen3(pts[i].$1, pts[i].$2, z);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      return path..close();
    }

    final outline = _outline(f, 0);
    final inner = _outline(f, rim);

    // Screen direction across the flipper, for the shading: light from
    // the upper left, as on the rest of the table.
    final pivot = projection.toScreen3(f.spec.originX, f.spec.originY, height);
    final tipPt = outline[outline.length ~/ 4];
    final tip = projection.toScreen3(tipPt.$1, tipPt.$2, height);
    var along = tip - pivot;
    along = along / along.distance;
    var across = Offset(-along.dy, along.dx);
    if (across.dy > 0) across = -across; // pointing up
    final halfWidth =
        (projection.toScreen3(
                  f.spec.originX + f.spec.baseRadius * f.length,
                  f.spec.originY,
                  height,
                ) -
                pivot)
            .distance;
    Shader acrossShader(
      Offset centre,
      List<Color> colors,
      List<double> stops,
    ) => Gradient.linear(
      centre + across * halfWidth,
      centre - across * halfWidth,
      colors,
      stops,
    );
    final mid = (pivot + tip) / 2;

    // Shadow on the playfield.
    canvas.drawPath(
      project(outline, 0).shift(const Offset(1.6, 2.1)),
      Paint()
        ..color = const Color(0xA6000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.4),
    );

    // The side: everything between the floor outline and the top.
    final side = <Offset>[
      for (final (x, y) in outline) projection.toScreen3(x, y, 0),
      for (final (x, y) in outline) projection.toScreen3(x, y, height),
    ];
    canvas.drawPath(
      Path()..addPolygon(_hull(side), true),
      Paint()
        ..shader = acrossShader(
          mid,
          const [Color(0xFF9A1410), Color(0xFF5A0807), Color(0xFF2E0403)],
          const [0, .6, 1],
        ),
    );

    // Red rubber rim, lit on its upper edge.
    canvas.drawPath(
      project(outline, height),
      Paint()
        ..shader = acrossShader(
          mid,
          const [Color(0xFFFF7A66), Color(0xFFE2281E), Color(0xFF8A0E0B)],
          const [0, .45, 1],
        ),
    );

    // Grey top, rounded: bright along the upper side, darker below.
    final face = project(inner, height);
    canvas
      ..drawPath(
        face,
        Paint()
          ..shader = acrossShader(
            mid,
            const [
              Color(0xFFB8B8C0),
              Color(0xFFF2F2F6),
              Color(0xFFC6C6CE),
              Color(0xFF8A8A94),
              Color(0xFF6A6A74),
            ],
            const [0, .22, .45, .8, 1],
          ),
      )
      ..drawPath(
        face,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .35
          ..color = const Color(0x70300404),
      );
  }

  /// [Flipper.outline] with both radii reduced by [inset].
  static List<(double, double)> _outline(Flipper f, double inset) {
    const arcPoints = 14;
    final a = f.angle, k = f.length;
    final c = math.cos(a), s = math.sin(a);
    final tx = f.tipX, ty = f.tipY;
    final base = math.atan2(ty, tx);
    final pts = <(double, double)>[];
    void arc(double cx, double cy, double r, double from) {
      for (var i = 0; i <= arcPoints; i++) {
        final t = from + math.pi * i / arcPoints;
        pts.add((cx + r * math.cos(t), cy + r * math.sin(t)));
      }
    }

    arc(tx, ty, f.spec.tipRadius * k - inset, base - math.pi / 2);
    arc(0, 0, f.spec.baseRadius * k - inset, base + math.pi / 2);
    return [
      for (final (x, y) in pts)
        (f.spec.originX + x * c - y * s, f.spec.originY + x * s + y * c),
    ];
  }

  /// Convex hull (monotone chain).
  static List<Offset> _hull(List<Offset> points) {
    final p = [...points]
      ..sort(
        (a, b) => a.dx != b.dx ? a.dx.compareTo(b.dx) : a.dy.compareTo(b.dy),
      );
    double cross(Offset o, Offset a, Offset b) =>
        (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    final lower = <Offset>[], upper = <Offset>[];
    for (final q in p) {
      while (lower.length >= 2 &&
          cross(lower[lower.length - 2], lower.last, q) <= 0) {
        lower.removeLast();
      }
      lower.add(q);
    }
    for (final q in p.reversed) {
      while (upper.length >= 2 &&
          cross(upper[upper.length - 2], upper.last, q) <= 0) {
        upper.removeLast();
      }
      upper.add(q);
    }
    return [...lower..removeLast(), ...upper..removeLast()];
  }

  /// The window in the playfield art the plunger rod shows through, in
  /// screen pixels (the brown slot below the plunger lane), and how far
  /// the rod drops out of it at full pull, as the original's last frame.
  static const slotTopLeft = Offset(325.6, 385.6);
  static const slotTopRight = Offset(332.3, 385.6);
  static const slotBottomRight = Offset(334.5, 407.6);
  static const slotBottomLeft = Offset(328.6, 407.6);
  static const plungerTravel = 21.0;

  /// The plunger in its slot, pulled back by [pull] (0 to 1): a rod with
  /// a rubber tip and a coil spring around it, squeezed against the bottom
  /// of the slot as the tip comes down.
  static void plunger(Canvas canvas, double pull) {
    final window = Path()
      ..addPolygon(const [
        slotTopLeft,
        slotTopRight,
        slotBottomRight,
        slotBottomLeft,
      ], true);
    final down = slotBottomLeft - slotTopLeft;
    final axis = down / down.distance;
    final width = (slotTopRight - slotTopLeft).distance - .5;
    final angle = math.atan2(axis.dy, axis.dx) - math.pi / 2;
    final length = down.distance;
    final top = plungerTravel * pull;

    canvas
      ..save()
      ..clipPath(window)
      // The slot is a dark hole; the table art shows through faintly.
      ..drawPath(window, Paint()..color = const Color(0x99000000))
      ..translate(
        (slotTopLeft.dx + slotTopRight.dx) / 2,
        (slotTopLeft.dy + slotTopRight.dy) / 2,
      )
      ..rotate(angle);
    // In slot space: x across, y down the slot from its top.
    final w = width, hw = width / 2;
    Shader metal(double half, List<Color> colors) => Gradient.linear(
      Offset(-half, 0),
      Offset(half, 0),
      colors,
      const [0, .3, .5, .8, 1],
    );
    const steel = [
      Color(0xFF34343C),
      Color(0xFFD8D8E0),
      Color(0xFF9A9AA4),
      Color(0xFF4A4A54),
      Color(0xFF26262C),
    ];

    // The spring, from under the tip to past the bottom of the slot.
    const coils = 7;
    final springTop = top + 3.2, springBottom = length + 2.5;
    final pitch = (springBottom - springTop) / coils;
    final wire = (pitch * .55).clamp(.7, 1.3);
    // Back halves of the coils, behind the rod: darker.
    for (var i = 0; i <= coils; i++) {
      final y = springTop + i * pitch;
      canvas.drawLine(
        Offset(hw - .4, y + pitch * .5),
        Offset(-hw + .4, y),
        Paint()
          ..strokeWidth = wire * .8
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFF3C3C44),
      );
    }
    // The rod.
    final rodHalf = w * .17;
    canvas.drawRect(
      Rect.fromLTRB(-rodHalf, top, rodHalf, length + 3),
      Paint()..shader = metal(rodHalf, steel),
    );
    // Front halves of the coils, curving towards the viewer.
    for (var i = 0; i <= coils; i++) {
      final y = springTop + i * pitch;
      final path = Path()
        ..moveTo(-hw + .4, y)
        ..quadraticBezierTo(0, y + pitch * .62, hw - .4, y + pitch * .5);
      canvas
        ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = wire + .3
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFF1C1C22),
        )
        ..drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = wire
            ..strokeCap = StrokeCap.round
            ..shader = metal(hw, steel),
        );
    }
    // The tip: a red rubber cap on a steel collar.
    final cap = RRect.fromLTRBR(
      -hw,
      top,
      hw,
      top + 2.4,
      const Radius.circular(1),
    );
    canvas
      ..drawRRect(
        cap,
        Paint()
          ..shader = metal(hw, const [
            Color(0xFF5A0A08),
            Color(0xFFE8463A),
            Color(0xFFB0201A),
            Color(0xFF6A0C0A),
            Color(0xFF3A0605),
          ]),
      )
      ..drawRect(
        Rect.fromLTRB(-hw + .3, top + 2.4, hw - .3, top + 3.3),
        Paint()..shader = metal(hw, steel),
      )
      ..restore();
  }
}
