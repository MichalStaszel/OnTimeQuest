import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ontime_quest/theme/palette.dart';
import 'package:ontime_quest/theme/time_tone.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  void readable(String what, Color text, Color ground) =>
      expect(contrast(text, ground), greaterThanOrEqualTo(4.5), reason: what);

  test('text is readable on every surface', () {
    const grounds = {
      'page': Palette.page,
      'card': Palette.card,
      'soft': Palette.soft,
      'bar': Palette.bar,
    };
    grounds.forEach((name, ground) {
      readable('text on $name', Palette.text, ground);
      readable('muted on $name', Palette.muted, ground);
      readable('accent on $name', Palette.accent, ground);
      readable('late on $name', Palette.late, ground);
    });
    readable('disabled button', Palette.muted, Palette.track);
    readable('button', Palette.onAccent, Palette.accent);
    readable('delete', Palette.onAccent, Palette.late);
  });

  test('text is readable in every time state', () {
    for (final t in TimeTone.values) {
      readable('$t text', Palette.text, t.background);
      readable('$t accent', t.accent, t.background);
      readable('$t soft', t.soft, t.background);
      readable('$t accent on card', t.accent, Palette.card);
      readable('$t soft on card', t.soft, Palette.card);
      readable('$t button', Palette.onAccent, t.accent);
    }
    readable('"Pora ruszać!"', TimeTone.over.accent, TimeTone.over.track);
  });

  test('the state follows the time left', () {
    TimeTone at(int seconds, int minutes) =>
        TimeTone.of(Duration(seconds: seconds), minutes);
    expect(at(6 * 60, 25), TimeTone.calm);
    expect(at(5 * 60, 25), TimeTone.ending); // the last fifth
    expect(at(5 * 60 + 1, 60), TimeTone.calm); // at most 5 min
    expect(at(60, 2), TimeTone.ending); // at least 1 min
    expect(at(-1, 25), TimeTone.over);
  });
}
