import 'package:material_ui/material_ui.dart';

import '../theme/palette.dart';
import 'companion_art.dart';
import 'companion_view.dart';

/// What stands in the companion's room.
class RoomItems {
  const RoomItems({
    this.plant = false,
    this.lamp = false,
    this.food = false,
    this.feast = false,
  });

  final bool plant;
  final bool lamp;
  final bool food;

  /// Confetti after arriving on time.
  final bool feast;
}

/// A calm room: a window, a rug and the things bought in the shop.
class RoomView extends StatelessWidget {
  const RoomView({
    super.key,
    required this.look,
    required this.items,
    this.mood = CompanionMood.calm,
    this.label,
  });

  final CompanionLook look;
  final RoomItems items;
  final CompanionMood mood;
  final String? label;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Radii.l),
    child: AspectRatio(
      aspectRatio: 175 / 100,
      child: LayoutBuilder(
        builder: (context, box) {
          final u = box.maxHeight / 100;
          final size = 60 * u;
          return Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _RoomPainter(
                    items,
                    night: mood == CompanionMood.sleep,
                  ),
                ),
              ),
              Positioned(
                left: (box.maxWidth - size) / 2,
                bottom: 12 * u,
                child: CompanionView(
                  look: look,
                  mood: mood,
                  size: size,
                  label: label,
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}

/// 175 x 100 units.
class _RoomPainter extends CustomPainter {
  const _RoomPainter(this.items, {required this.night});

  final RoomItems items;
  final bool night;

  @override
  void paint(Canvas canvas, Size size) {
    final c = canvas..scale(size.width / 175, size.height / 100);
    Paint f(int v) => Paint()..color = Color(v);
    RRect r(double l, double t, double w, double h, double rad) =>
        RRect.fromRectAndRadius(
          Rect.fromLTWH(l, t, w, h),
          Radius.circular(rad),
        );

    c.drawRect(
      const Rect.fromLTWH(0, 0, 175, 100),
      f(night ? 0xFFDDE3E8 : 0xFFF3EBE2),
    );
    c.drawRect(
      const Rect.fromLTWH(0, 76, 175, 24),
      f(night ? 0xFFCBD3D6 : 0xFFE6D7C6),
    );
    // Window
    c.drawRRect(r(118, 12, 40, 44, 20), f(0xFFFFFFFF));
    c.save();
    c.clipRRect(r(121, 15, 34, 38, 17));
    c.drawRect(
      const Rect.fromLTWH(121, 15, 34, 38),
      f(night ? 0xFF5B7288 : 0xFFCFE3EC),
    );
    c.drawCircle(const Offset(144, 27), 5, f(night ? 0xFFF6F1DC : 0xFFF4D27A));
    c.drawOval(
      const Rect.fromLTWH(108, 42, 40, 26),
      f(night ? 0xFF3F5A52 : 0xFF9CBFA9),
    );
    c.drawOval(
      const Rect.fromLTWH(134, 45, 36, 24),
      f(night ? 0xFF35504A : 0xFF7FAA90),
    );
    c.restore();
    // Rug
    c.drawOval(const Rect.fromLTWH(38, 80, 99, 16), f(0xFFD9E6DC));
    c.drawOval(const Rect.fromLTWH(48, 82.5, 79, 11), f(0xFFC5D9CB));

    if (items.lamp) {
      c.drawRRect(r(27.8, 34, 2.4, 46, 1), f(0xFF55665D));
      c.drawRRect(r(20, 78, 18, 3, 1.5), f(0xFF55665D));
      c.drawCircle(const Offset(29, 30), 20, f(0x40F4D27A));
      c.drawPath(
        Path()
          ..moveTo(23, 20)
          ..lineTo(35, 20)
          ..lineTo(41, 36)
          ..lineTo(17, 36)
          ..close(),
        f(0xFFE3B23C),
      );
    }
    if (items.plant) {
      final leaf = f(0xFF2F6B4F), leaf2 = f(0xFF5E9478);
      for (final (x, y, a, p) in [
        (144.0, 62.0, -0.7, leaf),
        (152.0, 57.0, 0.0, leaf2),
        (160.0, 62.0, 0.7, leaf),
      ]) {
        c.save();
        c.translate(x, y);
        c.rotate(a);
        c.drawOval(const Rect.fromLTWH(-5, -10, 10, 22), p);
        c.restore();
      }
      c.drawPath(
        Path()
          ..moveTo(143, 70)
          ..lineTo(161, 70)
          ..lineTo(158, 85)
          ..lineTo(146, 85)
          ..close(),
        f(0xFFE8935A),
      );
    }
    if (items.food) {
      c.drawCircle(const Offset(119, 82), 4, f(0xFFCC5F47));
      c.drawCircle(const Offset(125, 82), 4, f(0xFFCC5F47));
      c.drawPath(
        Path()
          ..moveTo(111, 83)
          ..lineTo(133, 83)
          ..quadraticBezierTo(131, 91, 122, 91)
          ..quadraticBezierTo(113, 91, 111, 83),
        f(0xFF7FA8C9),
      );
    }
    if (items.feast) {
      for (final (i, (x, y)) in [
        (50.0, 16.0),
        (64.0, 26.0),
        (78.0, 10.0),
        (98.0, 14.0),
        (110.0, 28.0),
        (56.0, 42.0),
        (88.0, 20.0),
        (112.0, 48.0),
      ].indexed) {
        c.save();
        c.translate(x, y);
        c.rotate(i * 0.8);
        c.drawRRect(
          r(-2.2, -1.2, 4.4, 2.4, 1),
          f([0xFF2F6B4F, 0xFFE8935A, 0xFFE3B23C, 0xFF8A74C4][i % 4]),
        );
        c.restore();
      }
    }
  }

  @override
  bool shouldRepaint(_RoomPainter o) =>
      o.night != night ||
      o.items.plant != items.plant ||
      o.items.lamp != items.lamp ||
      o.items.food != items.food ||
      o.items.feast != items.feast;
}
