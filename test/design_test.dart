import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ontime_quest/art/companion_art.dart';
import 'package:ontime_quest/art/companion_view.dart';
import 'package:ontime_quest/screens/home_shell.dart';
import 'package:ontime_quest/screens/mission_edit_screen.dart';
import 'package:ontime_quest/state/app_state.dart';

import 'helpers.dart';

/// Real fonts: the test font is much wider than Manrope.
Future<void> loadFonts(WidgetTester t) => t.runAsync(() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final f in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(f['family'] as String);
    for (final a in (f['fonts'] as List).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(a['asset'] as String));
    }
    await loader.load();
  }
});

/// Two weeks of arrivals and a learned block, so that every list has rows.
final history = <String, Object>{
  'history.arrivals.v1': jsonEncode([
    for (var i = 14; i > 0; i--)
      {
        'title': 'Praca',
        'arriveAt': DateTime(2026, 11, 25 - i, 9).toIso8601String(),
        'arrivedAt': DateTime(2026, 11, 25 - i, 8, 57).toIso8601String(),
        'onTime': i <= 11,
        'usedPlusFive': false,
        'points': 120,
        'lateMinutes': i <= 11 ? 0 : 14,
      },
  ]),
  'history.learned.v1': jsonEncode([
    {
      'blockId': 'b-shower',
      'name': 'Prysznic',
      'icon': 'shower',
      'from': 25,
      'to': 32,
    },
  ]),
};

/// 360 x 640 dp with the given system font scale.
void smallScreen(WidgetTester t, double textScale) {
  t.view.physicalSize = const Size(720, 1280);
  t.view.devicePixelRatio = 2;
  t.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
}

/// Opens every screen and calls [check] on it; an overflow fails by itself.
Future<void> visitAll(
  WidgetTester t,
  TestClock clock,
  AppState app,
  Future<void> Function(String screen) check,
) async {
  // The list on top; text fields are scrollable too, but small.
  Finder list() => find
      .byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical)
      .hitTestable(at: const Alignment(0, 0.9))
      .last;
  Future<void> down(String screen) async {
    await check(screen);
    for (var i = 0; i < 3; i++) {
      await t.drag(list(), const Offset(0, -350));
      await t.pumpAndSettle();
    }
    await check('$screen, bottom');
  }

  Future<void> back() async {
    t.state<NavigatorState>(find.byType(Navigator).first).pop();
    await t.pumpAndSettle();
  }

  await down('today');
  for (final tab in [1, 2, 3]) {
    HomeShell.tab.value = tab;
    await t.pumpAndSettle();
    await down('tab $tab');
  }
  HomeShell.tab.value = 0;
  await t.pumpAndSettle();
  await t.drag(find.byType(Scrollable).first, const Offset(0, 2000));
  await t.pumpAndSettle();
  await t.tap(find.byTooltip('Ustawienia'));
  await t.pumpAndSettle();
  await down('settings');
  await back();

  MissionEditScreen.open(
    t.element(find.byType(HomeShell)),
    mission: app.nextMission,
  );
  await t.pumpAndSettle();
  await down('mission editor');
  await tapText(t, 'dodaj blok');
  await down('block picker');
  await back();
  await back();

  HomeShell.tab.value = 1;
  await t.pumpAndSettle();
  await tapText(t, 'Bloki');
  await down('blocks');
  await tapText(t, 'Poranek do pracy');
  await down('set');
  await back();
  await back();

  final m = app.nextMission!;
  clock.now = m.startAt;
  app.showStartAlarm(m.id);
  await t.pumpAndSettle();
  await check('start alarm');
  await tapText(t, 'Zaczynam');
  await check('countdown, calm');
  clock.now = clock.now.add(const Duration(minutes: 27));
  await t.pump(const Duration(seconds: 1));
  await check('countdown, ending');
  clock.now = clock.now.add(const Duration(minutes: 200));
  await t.pump(const Duration(seconds: 1));
  await check('countdown, over');
  await t.tap(find.byTooltip('Dźwięki'));
  await t.pumpAndSettle();
  await down('sounds');
  await back();
  for (var i = 0; i < 5; i++) {
    await tapText(t, 'Gotowe');
  }
  await down('reward');
}

void main() {
  for (final minimal in [false, true]) {
    testWidgets('small screen, large text, ${minimal ? 'minimal' : 'full'}', (
      t,
    ) async {
      await loadFonts(t);
      final clock = TestClock();
      final app = await bootApp(t, clock, stored: history);
      app.setMinimal(minimal);
      smallScreen(t, 1.6);
      await t.pumpAndSettle();
      await visitAll(t, clock, app, (screen) async {
        expect(t.takeException(), isNull, reason: screen);
      });
    });
  }

  testWidgets('buttons are at least 48 dp and have labels', (t) async {
    await loadFonts(t);
    final semantics = t.ensureSemantics();
    final clock = TestClock();
    final app = await bootApp(t, clock, stored: history);
    final problems = <String>[];
    await visitAll(t, clock, app, (screen) async {
      for (final g in [androidTapTargetGuideline, labeledTapTargetGuideline]) {
        final r = await g.evaluate(t);
        if (!r.passed) problems.add('$screen: ${r.reason}');
      }
    });
    semantics.dispose();
    expect(problems, isEmpty);
  });

  testWidgets('+5 min and Gotowe stay on a small screen without scrolling', (
    t,
  ) async {
    await loadFonts(t);
    final clock = TestClock();
    final app = await bootApp(t, clock);
    smallScreen(t, 1.6);
    app.startSession(app.nextMission!);
    app.countdownRequest.value++;
    await t.pumpAndSettle();
    for (final label in ['+5 min', 'Gotowe']) {
      final r = t.getRect(find.text(label));
      expect(r.bottom, lessThan(640), reason: label);
    }
  });

  testWidgets('the companion moves, unless the system reduces motion', (
    t,
  ) async {
    Future<bool> moves() async {
      await t.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                disableAnimations: t
                    .platformDispatcher
                    .accessibilityFeatures
                    .disableAnimations,
              ),
              child: const CompanionView(look: CompanionLook()),
            ),
          ),
        ),
      );
      var moved = false;
      for (var i = 0; i < 100; i++) {
        await t.pump(const Duration(milliseconds: 100));
        moved |= t.binding.hasScheduledFrame;
      }
      await t.pumpWidget(const SizedBox());
      return moved;
    }

    expect(await moves(), isTrue);
    t.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    expect(await moves(), isFalse);
  });

  testWidgets('one tap adds a frequent block before the trip', (t) async {
    final clock = TestClock();
    final app = await bootApp(t, clock);
    MissionEditScreen.open(
      t.element(find.byType(HomeShell)),
      mission: app.nextMission,
    );
    await t.pumpAndSettle();
    await tapText(t, 'Pakowanie 5 min');
    await tapText(t, 'Zapisz');
    final names = app.nextMission!.steps.map((s) => s.name).toList();
    expect(names[names.length - 2], 'Pakowanie');
    expect(names.last, 'Dojazd');
  });
}
