import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ontime_quest/data/local_store.dart';
import 'package:ontime_quest/logic/recurrence.dart';
import 'package:ontime_quest/logic/start_alarms.dart';
import 'package:ontime_quest/models/mission.dart';
import 'package:ontime_quest/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers.dart';

Mission work({
  Set<int> days = workdays,
  int hour = 9,
  int minute = 0,
  Set<String> skipped = const {},
}) => Mission(
  id: 'w',
  title: 'Praca',
  day: DateTime(2026, 11, 23), // a Monday
  arriveHour: hour,
  arriveMinute: minute,
  steps: const [
    PlanStep(
      id: 'a',
      name: 'Prysznic',
      minutes: 25,
      icon: 'shower',
      blockId: 'b-shower',
    ),
    PlanStep(id: 'b', name: 'Dojazd', minutes: 35, icon: 'bus'),
  ],
  repeatDays: days,
  skippedDays: skipped,
);

void main() {
  // Thursday.
  final now = DateTime(2026, 11, 26, 6);

  test('workdays only, from the first day on, without skipped days', () {
    final l = expandMissions(
      [
        work(skipped: {'2026-11-27'}),
      ],
      DateTime(2026, 11, 16),
      DateTime(2026, 12, 1),
    );
    expect(l.map((m) => dayKey(m.day)), [
      '2026-11-23',
      '2026-11-24',
      '2026-11-25',
      '2026-11-26',
      '2026-11-30',
      '2026-12-01',
    ]);
    expect(l.first.id, 'w@2026-11-23');
    expect(l.first.seriesId, 'w');
    expect(l.first.repeats, isFalse);
  });

  test('alarms cover more than 7 days without opening the app', () {
    final alarms = planStartAlarms(upcomingMissions([work()], now), now);
    final rings = alarms.where((a) => a.kind == StartAlarmKind.ring);
    // 26, 27, 30 Nov, 1-4 and 7-10 Dec (the 10th at 8:00 is past 14 days
    // only for later hours).
    expect(rings.first.at, DateTime(2026, 11, 26, 8));
    expect(rings.last.at.isAfter(now.add(const Duration(days: 11))), isTrue);
    for (final r in rings) {
      expect(r.at.hour, 8);
      expect(r.at.weekday, lessThan(6));
    }
    expect(alarms.map((a) => a.id).toSet().length, alarms.length);
  });

  test('clock change does not move the hour of a series', () {
    // With TZ=Europe/Warsaw the clocks change on 28.03.2027.
    final from = DateTime(2027, 3, 25, 6);
    final l = expandMissions(
      [
        work(days: {1, 2, 3, 4, 5, 6, 7}),
      ],
      from,
      DateTime(2027, 3, 31),
    );
    expect(l.length, 7);
    for (final m in l) {
      expect([m.arriveAt.hour, m.startAt.hour], [9, 8]);
    }
  });

  test('past midnight: Tuesday 00:30 starts on Monday evening', () {
    final l = upcomingMissions([
      work(days: {2}, hour: 0, minute: 30),
    ], now);
    expect(l.first.startAt, DateTime(2026, 11, 30, 23, 30));
    expect(l.first.arriveAt.weekday, DateTime.tuesday);
  });

  test('labels', () {
    expect(repeatLabel(workdays), 'dni robocze');
    expect(repeatLabel({7, 1, 3}), 'pn, śr, nd');
    expect(repeatLabel({1, 2, 3, 4, 5, 6, 7}), 'codziennie');
  });

  test('old skipped days are forgotten', () {
    final s = withoutDay(
      work(skipped: {'2026-10-01', '2026-11-25'}),
      DateTime(2026, 11, 27),
      now,
    );
    expect(s.skippedDays, {'2026-11-25', '2026-11-27'});
  });

  group('app', () {
    late DateTime clock;
    late AppState app;
    setUp(() async {
      clock = now;
      SharedPreferences.setMockInitialValues({'missions.v1': '[]'});
      app = AppState(await LocalStore.open(), clock: () => clock);
      app.saveMission(work());
    });
    List<String> days() => app.missions
        .where((m) => !m.arriveAt.isBefore(clock))
        .take(3)
        .map((m) => dayKey(m.day))
        .toList();

    test('skip today, and undo', () {
      final undo = app.skipOccurrence(app.nextMission!);
      expect(days(), ['2026-11-27', '2026-11-30', '2026-12-01']);
      undo();
      expect(days().first, '2026-11-26');
    });

    test('"only this" changes one day, "all" changes the rest', () {
      final today = app.nextMission!;
      app.saveMission(today.copyWith(arriveHour: 10));
      expect(app.missions.where((m) => m.id == today.id).length, 1);
      expect(app.nextMission!.arriveHour, 10);
      expect(app.series.single.arriveHour, 9);

      final tomorrow = app.missionById('w@2026-11-27')!;
      app.saveSeries(tomorrow.copyWith(arriveHour: 8), {1, 5});
      expect(app.series.single.arriveHour, 8);
      expect(days(), ['2026-11-26', '2026-11-27', '2026-11-30']);
      expect(app.nextMission!.arriveHour, 10); // changed day stays

      // Editing that changed day for all: it joins the series again.
      app.saveSeries(app.nextMission!.copyWith(arriveHour: 11), workdays);
      expect(app.singleMissions, isEmpty);
      expect(app.nextMission!.id, today.id);
      expect(app.nextMission!.arriveHour, 11);
    });

    test('no days left: the series becomes one mission', () {
      app.saveSeries(app.nextMission!, {});
      expect(app.series, isEmpty);
      expect(app.missions.single.day, DateTime(2026, 11, 26));
    });

    test('delete one day, then the whole series with changed days', () {
      app.saveMission(app.nextMission!.copyWith(arriveHour: 10));
      app.deleteMission('w@2026-11-27');
      expect(app.missionById('w@2026-11-27'), isNull);
      app.deleteSeries(app.nextMission!);
      expect(app.missions, isEmpty);
    });

    test('arriving finishes only that day', () async {
      final m = app.nextMission!;
      clock = m.startAt;
      app.startSession(m);
      while (!app.session!.finished) {
        app.completeStep();
      }
      app.reportArrival(onTime: true);
      expect(app.missionById(m.id), isNull);
      expect(app.nextMission!.day, DateTime(2026, 11, 27));
      // Also after a restart of the app.
      final again = AppState(await LocalStore.open(), clock: () => clock);
      expect(again.nextMission!.day, DateTime(2026, 11, 27));
    });

    test('a learned time reaches future days and moves their alarms', () {
      app.applySuggestion('b-shower', 32);
      for (final m in app.missions) {
        expect(m.steps.first.minutes, 32);
      }
      final ring = planStartAlarms(
        app.missions,
        clock,
      ).firstWhere((a) => a.kind == StartAlarmKind.ring);
      expect(ring.at, DateTime(2026, 11, 26, 7, 53));
    });
  });

  test('data saved by the previous version still opens', () async {
    // Exactly what version 1.0.0+1 wrote.
    const step =
        '{"id":"p-1","name":"Prysznic","minutes":25,"icon":"shower",'
        '"blockId":"b-shower","allowPlusFive":true}';
    SharedPreferences.setMockInitialValues({
      'missions.v1':
          '[{"id":"m-7","title":"Dentysta","day":"2026-11-27T00:00:00.000",'
          '"arriveHour":12,"arriveMinute":0,"steps":[$step],"setName":null}]',
      'history.arrivals.v1':
          '[{"title":"Praca","arriveAt":"2026-11-25T09:00:00.000",'
          '"arrivedAt":"2026-11-25T08:58:00.000","onTime":true,'
          '"usedPlusFive":false,"points":120,"lateMinutes":0}]',
      'history.steps.v1':
          '[{"blockId":"b-shower","name":"Prysznic","plannedMinutes":25,'
          '"actualSeconds":1920,"finishedAt":"2026-11-25T08:00:00.000"}]',
      'session.v1':
          '{"missionId":"m-6","title":"Praca",'
          '"arriveAt":"2026-11-26T09:00:00.000","steps":[$step],"index":0,'
          '"stepStartedAt":"2026-11-26T05:50:00.000","extraMinutes":5,'
          '"usedPlusFive":true,"startedEarly":false,"earlyBlocks":[],'
          '"blocksInTime":0,"finishedAt":null}',
    });
    final app = AppState(await LocalStore.open(), clock: () => now);
    final m = app.missions.single;
    expect(
      [m.id, m.title, m.repeats, m.seriesId],
      ['m-7', 'Dentysta', false, null],
    );
    expect(m.startAt, DateTime(2026, 11, 27, 11, 35));
    expect(app.arrivals.single.points, 120);
    expect(app.streak, 1);
    expect(app.session!.extraMinutes, 5);
    expect(app.sampleCount('b-shower'), 1);
    // It gets its alarm right after the update.
    expect(planStartAlarms(app.missions, now).length, 4);
  });

  test('a series survives saving; one-off missions keep the old format', () {
    final s = work(skipped: {'2026-11-27'});
    final back = Mission.fromJson(
      jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
    );
    expect(back.repeatDays, workdays);
    expect(back.skippedDays, {'2026-11-27'});
    expect(work(days: {}).toJson().keys, isNot(contains('repeatDays')));
  });

  testWidgets('editor: workdays, skip today, change one, change all', (
    t,
  ) async {
    final clock = TestClock()..now = DateTime(2026, 11, 26, 5); // Thursday
    final app = await bootApp(t, clock);
    app.deleteMission(sampleMissionId);
    await t.pumpAndSettle();
    await tapText(t, 'Plan');
    await tapText(t, 'Nowa misja');
    await t.enterText(find.byType(TextField), 'Praca');
    await tapText(t, 'wybrane dni');
    await tapText(t, 'Użyj zestawu');
    await tapText(t, 'Poranek do pracy');
    await tapText(t, 'Zapisz');
    expect(find.text('Wybierz przynajmniej jeden dzień'), findsOneWidget);
    await t.drag(find.byType(Scrollable).first, const Offset(0, 600));
    await t.pumpAndSettle();
    await tapText(t, 'dni robocze');
    expect(find.text('Pierwszy raz'), findsOneWidget);
    await tapText(t, 'Zapisz');
    expect(app.series.single.repeatDays, workdays);
    expect(find.textContaining('dni robocze'), findsOneWidget);

    await tapText(t, 'Dziś');
    await tapText(t, 'Pomiń dziś');
    expect(app.nextMission!.day, DateTime(2026, 11, 27));
    await tapText(t, 'Cofnij');
    expect(app.nextMission!.day, DateTime(2026, 11, 26));

    await tapText(t, 'Praca · bądź o 09:00');
    await t.enterText(find.byType(TextField), 'Biuro');
    await tapText(t, 'Zapisz');
    await tapText(t, 'Tylko tę (dziś)');
    expect(app.nextMission!.title, 'Biuro');
    expect(app.series.single.title, 'Praca');

    await tapText(t, 'Biuro · bądź o 09:00');
    await tapText(t, 'Zapisz');
    await tapText(t, 'Wszystkie');
    expect(app.series.single.title, 'Biuro');

    await tapText(t, 'Biuro · bądź o 09:00');
    await t.tap(find.byTooltip('Usuń misję'));
    await t.pumpAndSettle();
    await tapText(t, 'Wszystkie');
    expect(app.missions, isEmpty);
  });
}
