import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ontime_quest/logic/start_alarms.dart';
import 'package:ontime_quest/notifications/session_notifications.dart';
import 'package:ontime_quest/screens/countdown_screen.dart';
import 'package:ontime_quest/screens/start_alarm_screen.dart';
import 'package:ontime_quest/widgets/alert_check.dart';

import 'helpers.dart';

void main() {
  testWidgets('alarm opens the app: snooze shows the price, then start', (
    t,
  ) async {
    final clock = TestClock();
    final app = await bootApp(t, clock);
    final m = app.nextMission!; // starts at 09:55, arrives 12:00
    clock.now = m.startAt;
    app.showStartAlarm(m.id);
    await t.pumpAndSettle();
    expect(find.byType(StartAlarmScreen), findsOneWidget);
    expect(find.text('Zaczynamy: Śniadanie'), findsOneWidget);
    expect(find.text('Będziesz ok. 12:05, 5 min po czasie.'), findsOneWidget);

    await tapText(t, 'Za 5 min');
    expect(find.text('Drzemka do 10:00'), findsOneWidget);
    expect(app.snoozedUntil(m), DateTime(2026, 11, 25, 10));
    await tapText(t, 'Dobrze');
    expect(find.textContaining('Drzemka do 10:00'), findsOneWidget);

    clock.now = DateTime(2026, 11, 25, 10);
    app.showStartAlarm(m.id);
    await t.pumpAndSettle();
    await tapText(t, 'Zaczynam');
    expect(find.byType(CountdownScreen), findsOneWidget);
    expect(find.byType(StartAlarmScreen), findsNothing);
    expect(app.session!.missionId, m.id);
    expect(app.session!.startedEarly, isFalse);
  });

  testWidgets('another alarm never replaces a running mission', (t) async {
    final clock = TestClock();
    final app = await bootApp(t, clock);
    final first = app.nextMission!;
    app.saveMission(
      app.draftMission().copyWith(
        title: 'Siłownia',
        day: first.day,
        arriveHour: 12,
        arriveMinute: 5,
        steps: app.stepsFromSet(app.sets.last),
      ),
    );
    final gym = app.missions.firstWhere((m) => m.title == 'Siłownia');
    app.startSession(first);
    app.showStartAlarm(gym.id);
    await t.pumpAndSettle();
    expect(find.text('Najpierw dokończ: Dentysta.'), findsOneWidget);
    await tapText(t, 'Wróć do odliczania');
    expect(app.session!.missionId, first.id);
    expect(find.byType(CountdownScreen), findsOneWidget);
  });

  testWidgets('fits a small screen with large text', (t) async {
    final clock = TestClock();
    final app = await bootApp(t, clock);
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    app.showStartAlarm(app.nextMission!.id);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    await tapText(t, 'Za 5 min');
  });

  testWidgets('the sample is silent until edited; an edit ends the snooze', (
    t,
  ) async {
    final clock = TestClock();
    final app = await bootApp(t, clock);
    final sample = app.nextMission!;
    expect(sample.id, sampleMissionId);
    expect(planStartAlarms(app.missionsForAlarms, clock.now), isEmpty);
    app.saveMission(sample.copyWith(title: 'Praca'));
    final m = app.missions.single;
    expect(m.id, isNot(sampleMissionId));
    expect(planStartAlarms(app.missionsForAlarms, clock.now).length, 4);
    app.snoozeStart(m);
    app.saveMission(m.copyWith(arriveHour: 13));
    expect(app.snoozedUntil(m), isNull);
  });

  testWidgets('banner says what is missing', (t) async {
    Future<void> show(AlertStatus s) => t.pumpWidget(
      MaterialApp(
        home: Material(
          child: AlarmBannerCard(status: s, onFix: () {}),
        ),
      ),
    );
    await show(
      const AlertStatus(
        supported: true,
        notifications: false,
        exactAlarms: true,
      ),
    );
    expect(find.text('Alarm nie zadzwoni'), findsOneWidget);
    await show(
      const AlertStatus(
        supported: true,
        notifications: true,
        exactAlarms: false,
      ),
    );
    expect(find.text('Alarm może się spóźnić'), findsOneWidget);
    expect(find.text('Włącz w ustawieniach'), findsOneWidget);
  });
}
