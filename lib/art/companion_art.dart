import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';

/// Everything that decides how the companion looks right now.
class CompanionLook {
  const CompanionLook({
    this.species = 'tiko',
    this.stage = 2,
    this.hat = false,
    this.perks = const {},
  });

  final String species;
  final int stage;
  final bool hat;

  /// Unlocked perk ids: outfit, sparkles, badge, glow.
  final Set<String> perks;

  bool get isCar => species == 'car';

  /// Equal keys look the same.
  String get key =>
      '$species-$stage-${hat ? 'h' : ''}-${(perks.toList()..sort()).join('.')}';
}

/// What the companion is doing. The face shows it even without motion.
enum CompanionMood {
  /// Eyes closed, content.
  calm,

  /// Two hops.
  happy,

  /// Shakes to hurry you up.
  hurry,

  /// Late: concerned, never angry.
  worried,

  /// Breathes slowly, "z z".
  sleep,
}

abstract final class _C {
  static const fur = Color(0xFFF2B184);
  static const furDark = Palette.apricot;
  static const face = Color(0xFFFFF6EE);
  static const ink = Palette.text;
  static const gold = Palette.sun;
  static const goldLight = Color(0xFFF4D27A);
  static const green = Palette.accent;
  static const coral = Color(0xFFCC5F47);
  static const wood = Color(0xFFA9825F);
  static const rust = Color(0xFF8A6244);
  static const glass = Color(0xFFCFE3EC);
  static const tyre = Color(0xFF33413A);
}

Paint _fill(Color c) => Paint()..color = c;
Paint _line(Color c, double w) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// Draws a companion on a 64 x 64 grid, feet at the bottom.
/// [t] runs 0..1 through one move of [mood]; 0 is the still picture.
class CompanionPainter extends CustomPainter {
  const CompanionPainter(
    this.look, {
    this.mood = CompanionMood.calm,
    this.t = 0,
    this.silhouette = false,
  });

  final CompanionLook look;
  final CompanionMood mood;
  final double t;

  /// Flat shape of something not unlocked yet.
  final bool silhouette;

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.width, size.height) / 64;
    canvas.save();
    canvas.translate((size.width - 64 * u) / 2, size.height - 64 * u);
    canvas.scale(u);
    if (silhouette) {
      canvas.saveLayer(
        null,
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Palette.track,
            BlendMode.srcIn,
          ),
      );
    }
    if (look.perks.contains('glow')) {
      look.isCar
          ? canvas.drawOval(
              const Rect.fromLTWH(3, 54, 58, 9),
              _fill(const Color(0x66E3B23C)),
            )
          : canvas.drawCircle(
              const Offset(32, 34),
              31,
              _fill(const Color(0x40E3B23C)),
            );
    }
    canvas.save();
    _move(canvas);
    look.isCar ? _car(canvas) : _tiko(canvas);
    canvas.restore();
    if (mood == CompanionMood.sleep) _zzz(canvas);
    if (look.perks.contains('sparkles')) {
      final s = 1 + 0.25 * math.sin(t * math.pi * 2);
      _star4(canvas, const Offset(5, 22), 3.6 * s);
      _star4(canvas, const Offset(59, 30), 4.4 / s);
      _star4(canvas, const Offset(55, 6), 3 * s);
    }
    if (silhouette) canvas.restore();
    canvas.restore();
  }

  void _move(Canvas c) {
    if (t == 0 || t == 1) return;
    const feet = Offset(32, 62);
    c.translate(feet.dx, feet.dy);
    switch (mood) {
      case CompanionMood.happy:
        final h = math.sin(t * math.pi * 2).abs();
        c.translate(0, -6 * h);
        c.scale(1 - 0.05 * h, 1 + 0.05 * h);
      case CompanionMood.hurry:
        final fade = math.sin(t * math.pi);
        c.rotate(0.12 * fade * math.sin(t * math.pi * 10));
      case CompanionMood.sleep:
        final b = math.sin(t * math.pi);
        c.scale(1 + 0.03 * b, 1 - 0.04 * b);
      case CompanionMood.calm:
      case CompanionMood.worried:
        c.rotate(0.05 * math.sin(t * math.pi * 2));
    }
    c.translate(-feet.dx, -feet.dy);
  }

  // ------------------------------------------------------------------ Tiko

  void _tiko(Canvas c) {
    if (look.stage == 0) {
      _egg(c);
      if (look.hat) _hat(c, 10, 0.72);
      return;
    }
    if (look.stage == 1) {
      // The chick is a smaller Tiko.
      c.translate(32, 62);
      c.scale(0.82);
      c.translate(-32, -62);
    }
    final star = look.stage >= 4;
    final fur = star ? _C.goldLight : _C.fur;
    final ear = star
        ? _C.gold
        : (look.perks.contains('badge') ? _C.gold : _C.furDark);

    if (look.stage == 3) {
      // Backpack behind the Wanderer.
      c.drawRRect(
        RRect.fromLTRBR(6, 30, 58, 54, const Radius.circular(9)),
        _fill(const Color(0xFF6E8F7E)),
      );
    }
    c.drawOval(const Rect.fromLTWH(18, 56, 11, 6), _fill(ear));
    c.drawOval(const Rect.fromLTWH(35, 56, 11, 6), _fill(ear));
    c.drawCircle(const Offset(16, 16), 7, _fill(ear));
    c.drawCircle(const Offset(48, 16), 7, _fill(ear));
    c.drawCircle(const Offset(32, 37), 22, _fill(fur));
    c.drawCircle(const Offset(32, 36), 16, _fill(_C.face));
    _face(c, 32, 36);

    if (look.stage == 3 || look.perks.contains('outfit')) {
      final scarf = Path()
        ..moveTo(13, 49)
        ..quadraticBezierTo(32, 59, 51, 49)
        ..lineTo(50, 54)
        ..quadraticBezierTo(32, 64, 14, 54)
        ..close();
      c.drawPath(scarf, _fill(_C.green));
      c.drawRRect(
        RRect.fromLTRBR(41, 53, 47, 63, const Radius.circular(2)),
        _fill(_C.green),
      );
    }
    if (look.perks.contains('badge')) _star5(c, const Offset(18, 47), 5);
    if (star) _star5(c, const Offset(32, 8), 7);
    if (look.hat) _hat(c, 17, 1);
  }

  void _egg(Canvas c) {
    final egg = Path()
      ..moveTo(32, 14)
      ..cubicTo(46, 14, 52, 34, 52, 43)
      ..cubicTo(52, 55, 43, 62, 32, 62)
      ..cubicTo(21, 62, 12, 55, 12, 43)
      ..cubicTo(12, 34, 18, 14, 32, 14);
    c.drawPath(egg, _fill(const Color(0xFFFBE3CF)));
    for (final (x, y, r) in [
      (23.0, 28.0, 3.0),
      (42.0, 25.0, 2.4),
      (45.0, 52.0, 3.2),
      (19.0, 51.0, 2.6),
    ]) {
      c.drawCircle(Offset(x, y), r, _fill(_C.fur));
    }
    _face(c, 32, 41);
  }

  void _face(Canvas c, double x, double y) {
    final pen = _line(_C.ink, 2.2);
    void arc(double cx, double cy, double w, double h) => c.drawPath(
      Path()
        ..moveTo(cx - w, cy)
        ..quadraticBezierTo(cx, cy + h, cx + w, cy),
      pen,
    );
    void eyes(double r, [double dy = -2]) {
      c.drawCircle(Offset(x - 6, y + dy), r, _fill(_C.ink));
      c.drawCircle(Offset(x + 6, y + dy), r, _fill(_C.ink));
    }

    switch (mood) {
      case CompanionMood.calm:
        arc(x - 6, y - 2, 3, -3.4);
        arc(x + 6, y - 2, 3, -3.4);
        arc(x, y + 5, 5, 4);
      case CompanionMood.happy:
        eyes(2.6);
        c.drawPath(
          Path()
            ..moveTo(x - 5, y + 4)
            ..quadraticBezierTo(x, y + 13, x + 5, y + 4)
            ..close(),
          _fill(_C.ink),
        );
      case CompanionMood.hurry:
        eyes(3, -3);
        c.drawCircle(Offset(x, y + 7), 3, pen);
      case CompanionMood.worried:
        eyes(2.6, -1);
        c.drawLine(Offset(x - 9.5, y - 6), Offset(x - 4.5, y - 8), pen);
        c.drawLine(Offset(x + 9.5, y - 6), Offset(x + 4.5, y - 8), pen);
        c.drawLine(Offset(x - 4, y + 7), Offset(x + 4, y + 7), pen);
      case CompanionMood.sleep:
        arc(x - 6, y - 2, 3, 3);
        arc(x + 6, y - 2, 3, 3);
        c.drawCircle(Offset(x, y + 6), 1.8, _fill(_C.ink));
    }
  }

  // ------------------------------------------------------------------- car

  void _car(Canvas c) {
    final (body, dark) = switch (look.stage) {
      0 => (_C.wood, _C.rust),
      1 => (_C.coral, const Color(0xFFA8452F)),
      2 => (const Color(0xFF4F9A86), const Color(0xFF37766A)),
      3 => (Palette.sky, const Color(0xFF54809F)),
      _ => (_C.goldLight, _C.gold),
    };
    if (look.stage == 3) {
      c.drawRRect(
        RRect.fromLTRBR(1, 30, 12, 34, const Radius.circular(2)),
        _fill(_C.tyre),
      );
      c.drawRect(const Rect.fromLTRB(5, 33, 8, 42), _fill(_C.tyre));
    }
    final cabin = Path()
      ..moveTo(14, 40)
      ..lineTo(20, 27)
      ..quadraticBezierTo(21, 25, 24, 25)
      ..lineTo(40, 25)
      ..quadraticBezierTo(43, 25, 45, 28)
      ..lineTo(51, 40)
      ..close();
    c.drawPath(cabin, _fill(dark));
    for (final pts in [
      [18.5, 38.0, 22.5, 28.5, 31.0, 28.5, 31.0, 38.0],
      [33.5, 38.0, 33.5, 28.5, 41.0, 28.5, 46.5, 38.0],
    ]) {
      c.drawPath(
        Path()
          ..moveTo(pts[0], pts[1])
          ..lineTo(pts[2], pts[3])
          ..lineTo(pts[4], pts[5])
          ..lineTo(pts[6], pts[7])
          ..close(),
        _fill(_C.glass),
      );
    }
    c.drawRRect(
      RRect.fromLTRBAndCorners(
        3,
        38,
        61,
        55,
        topLeft: const Radius.circular(6),
        topRight: const Radius.circular(9),
        bottomLeft: const Radius.circular(4),
        bottomRight: const Radius.circular(4),
      ),
      _fill(body),
    );
    if (look.stage == 0) {
      c.drawOval(const Rect.fromLTWH(20, 42, 11, 6), _fill(dark));
      c.drawLine(
        const Offset(36, 30),
        const Offset(41, 36),
        _line(_C.face, 1.2),
      );
    }
    if (look.perks.contains('outfit')) {
      c.drawRect(const Rect.fromLTRB(3, 43, 61, 45), _fill(_C.face));
      c.drawRect(const Rect.fromLTRB(3, 46.5, 61, 47.5), _fill(_C.face));
    }
    c.drawCircle(const Offset(57, 43), 2.6, _fill(_C.goldLight));
    c.drawRect(const Rect.fromLTRB(3, 42, 5, 46), _fill(_C.coral));
    for (final x in [17.0, 47.0]) {
      c.drawCircle(Offset(x, 55), 7, _fill(_C.tyre));
      c.drawCircle(
        Offset(x, 55),
        3.4,
        _fill(look.perks.contains('badge') ? _C.gold : Palette.line),
      );
    }
    if (look.stage >= 4) _star5(c, const Offset(32, 48), 5, _C.face);
    if (look.hat) _hat(c, 26, 0.8);
  }

  // ---------------------------------------------------------------- extras

  /// A woolly hat with its brim at [y].
  void _hat(Canvas c, double y, double s) {
    c.save();
    c.translate(32, y);
    c.scale(s);
    c.drawPath(
      Path()
        ..moveTo(-12, 1)
        ..cubicTo(-12, -15, 12, -15, 12, 1)
        ..close(),
      _fill(_C.coral),
    );
    c.drawRRect(
      RRect.fromLTRBR(-14, -1, 14, 5, const Radius.circular(3)),
      _fill(_C.face),
    );
    c.drawCircle(const Offset(0, -12), 3.6, _fill(_C.face));
    c.restore();
  }

  void _star4(Canvas c, Offset o, double r) => c.drawPath(
    Path()
      ..moveTo(o.dx, o.dy - r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + r)
      ..quadraticBezierTo(o.dx, o.dy, o.dx - r, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - r),
    _fill(_C.gold),
  );

  void _star5(Canvas c, Offset o, double r, [Color color = _C.gold]) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final d = i.isEven ? r : r * 0.48;
      final q = o + Offset(math.cos(a) * d, math.sin(a) * d);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    c.drawPath(p..close(), _fill(color));
  }

  void _zzz(Canvas c) {
    void z(double x, double y, double s) => c.drawPath(
      Path()
        ..moveTo(x, y)
        ..lineTo(x + s, y)
        ..lineTo(x, y + s)
        ..lineTo(x + s, y + s),
      _line(Palette.muted, 1.8),
    );
    final up = 2 * math.sin(t * math.pi);
    z(50, 9 - up, 5);
    z(57, 2 - up / 2, 3.5);
  }

  @override
  bool shouldRepaint(CompanionPainter old) =>
      old.look.key != look.key ||
      old.mood != mood ||
      old.t != t ||
      old.silhouette != silhouette;
}
