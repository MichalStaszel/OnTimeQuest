import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'companion_art.dart';

/// The companion, moving a little every few seconds. Each move is short
/// with rests between them, so a long countdown does not redraw all the
/// time. Stands still when the system asks for less motion.
class CompanionView extends StatefulWidget {
  const CompanionView({
    super.key,
    required this.look,
    this.mood = CompanionMood.calm,
    this.size = 56,
    this.label,
  });

  final CompanionLook look;
  final CompanionMood mood;
  final double size;

  /// Read by screen readers; null hides the picture from them.
  final String? label;

  @override
  State<CompanionView> createState() => _CompanionViewState();
}

class _CompanionViewState extends State<CompanionView>
    with SingleTickerProviderStateMixin {
  late final _move = AnimationController(vsync: this);
  Timer? _timer;
  bool _still = false;

  static (int move, int rest) _timing(CompanionMood m) => switch (m) {
    CompanionMood.happy => (900, 2200),
    CompanionMood.hurry => (900, 1800),
    CompanionMood.calm => (1600, 5000),
    CompanionMood.worried => (1600, 4000),
    CompanionMood.sleep => (2600, 1200),
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    _restart();
  }

  @override
  void didUpdateWidget(CompanionView old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) _restart();
  }

  void _restart() {
    _timer?.cancel();
    _move.value = 0;
    if (_still) return;
    final (move, rest) = _timing(widget.mood);
    _move.duration = Duration(milliseconds: move);
    _move.forward(from: 0);
    _timer = Timer.periodic(
      Duration(milliseconds: move + rest),
      (_) => _move.forward(from: 0),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    image: widget.label != null,
    label: widget.label,
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _move,
        builder: (_, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: CompanionPainter(
            widget.look,
            mood: widget.mood,
            t: _move.value,
          ),
        ),
      ),
    ),
  );
}
