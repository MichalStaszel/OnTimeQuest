import 'dart:convert';
import 'dart:ui' show PictureRecorder;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ontime_quest/art/companion_art.dart';
import 'package:ontime_quest/models/companion.dart';
import 'package:ontime_quest/screens/home_shell.dart';

import 'helpers.dart';

void main() {
  test('something new to see every few on-time arrivals', () {
    expect(nextUnlock(tikoSpecies, 0)!.name, 'Pisklak');
    expect(nextUnlock(tikoSpecies, 1)!.name, 'Szalik');
    expect(nextUnlock(carSpecies, 3)!.name, 'Po myjni');
    expect(nextUnlock(tikoSpecies, 10)!.name, 'Tiko');
    expect(unlockedBetween(carSpecies, 0, 2), ['Na chodzie', 'Paski rajdowe']);
    expect(perksFor(7), {'outfit', 'sparkles', 'badge'});
  });

  testWidgets('every look, mood and perk is drawn, and looks different', (
    t,
  ) async {
    Future<String> draw(CompanionLook look, [CompanionMood? mood]) async {
      final rec = PictureRecorder();
      CompanionPainter(
        look,
        mood: mood ?? CompanionMood.calm,
      ).paint(Canvas(rec), const Size(64, 64));
      final image = await rec.endRecording().toImage(64, 64);
      final bytes = await image.toByteData();
      return base64Encode(bytes!.buffer.asUint8List());
    }

    await t.runAsync(() async {
      for (final sp in ['tiko', 'car']) {
        final seen = <String>{};
        for (var st = 0; st < 5; st++) {
          final bare = await draw(CompanionLook(species: sp, stage: st));
          seen.add(bare);
          expect(
            await draw(CompanionLook(species: sp, stage: st, hat: true)),
            isNot(bare),
            reason: 'hat, $sp $st',
          );
          if (st == 0) continue;
          for (final p in perks) {
            // The wanderer (stage 3) always wears a scarf.
            if (sp == 'tiko' && st == 3 && p.id == 'outfit') continue;
            expect(
              await draw(CompanionLook(species: sp, stage: st, perks: {p.id})),
              isNot(bare),
              reason: '${p.id}, $sp $st',
            );
          }
        }
        expect(seen.length, 5, reason: sp);
      }
      final moods = {
        for (final m in CompanionMood.values)
          await draw(const CompanionLook(stage: 2), m),
      };
      expect(moods.length, CompanionMood.values.length);
    });
  });

  testWidgets('car and minimal mode from settings', (t) async {
    final clock = TestClock();
    final app = await bootApp(t, clock);
    await t.tap(find.byIcon(Icons.settings_outlined));
    await t.pumpAndSettle();
    await tapText(t, 'Kaszlak (auto)');
    expect(app.species.id, 'car');
    expect(find.text('Kaszlak'), findsWidgets); // tab label

    await t.scrollUntilVisible(
      find.text('Tryb minimalny'),
      -300,
      scrollable: find.byType(Scrollable).last,
    );
    await t.tap(find.text('Tryb minimalny'));
    await t.pumpAndSettle();
    expect(app.minimal, isTrue);
    Navigator.of(t.element(find.text('Tryb minimalny'))).pop();
    await t.pumpAndSettle();
    expect(find.text('Kaszlak'), findsNothing);
    expect(find.text('Najedzony'), findsNothing);

    // Countdown and reward without the game parts.
    await tapText(t, 'Zacznij teraz');
    expect(find.textContaining('jabłko'), findsNothing);
    for (var i = 0; i < 5; i++) {
      clock.now = clock.now.add(const Duration(minutes: 10));
      await tapText(t, 'Gotowe');
    }
    expect(find.text('Zdobyte punkty'), findsNothing);
    await tapText(t, 'Gotowe');
    expect(app.arrivals.length, 1);
    expect(HomeShell.tab.value, HomeShell.today);
  });
}
