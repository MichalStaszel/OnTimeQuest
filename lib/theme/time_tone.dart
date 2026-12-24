import 'dart:ui' show Color;

/// How the current stage is doing. Colours the whole countdown screen;
/// the same thing is always said in words too ([TimeTone.line]).
enum TimeTone {
  calm(
    background: Color(0xFFDCEBE0),
    accent: Color(0xFF2F6B4F),
    track: Color(0xFFD5E2D8),
    soft: Color(0xFF44564C),
    line: 'Spokojnie, masz czas',
  ),
  ending(
    background: Color(0xFFFFDD9B),
    accent: Color(0xFF7A4700),
    track: Color(0xFFF3E3C3),
    soft: Color(0xFF5A4319),
    line: 'Czas się kończy',
  ),
  over(
    background: Color(0xFFF9BFB0),
    accent: Color(0xFF96291A),
    track: Color(0xFFF3D9D2),
    soft: Color(0xFF5E2F25),
    line: 'Czas na ten etap minął',
  );

  const TimeTone({
    required this.background,
    required this.accent,
    required this.track,
    required this.soft,
    required this.line,
  });

  final Color background;

  /// Ring, buttons and status on [background] and on white.
  final Color accent;

  /// Empty part of the ring.
  final Color track;

  /// Secondary text.
  final Color soft;
  final String line;

  /// "Ending" is the last fifth of a stage, at least 1 and at most 5 min.
  static TimeTone of(Duration remaining, int allowedMinutes) {
    if (remaining.isNegative) return over;
    final last = (allowedMinutes * 60 / 5).clamp(60, 300);
    return remaining.inSeconds <= last ? ending : calm;
  }
}
