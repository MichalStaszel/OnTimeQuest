import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ontime_quest/data/local_store.dart';
import 'package:ontime_quest/logic/start_alarms.dart';
import 'package:ontime_quest/models/mission.dart';
import 'package:ontime_quest/models/run_session.dart';
import 'package:ontime_quest/notifications/mission_notice.dart';
import 'package:ontime_quest/notifications/start_alarm_scheduler.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Arrive 12:00, 60 min of blocks: starts at 11:00.
Mission mission({
  String id = 'm1',
  DateTime? day,
  int hour = 12,
  int minute = 0,
  int minutes = 60,
}) => Mission(
  id: id,
  title: 'Dentysta',
  day: day ?? DateTime(2026, 11, 25),
  arriveHour: hour,
  arriveMinute: minute,
  steps: [
    PlanStep(id: 'a', name: 'Prysznic', minutes: minutes - 20, icon: 'shower'),
    const PlanStep(id: 'b', name: 'Dojazd', minutes: 20, icon: 'bus'),
  ],
);

RunSession sessionOf(Mission m, DateTime at) => RunSession(
  missionId: m.id,
  title: m.title,
  arriveAt: m.arriveAt,
  steps: m.steps,
  index: 0,
  stepStartedAt: at,
);

void main() {
  final morning = DateTime(2026, 11, 25, 8);
  DateTime at(int h, int m) => DateTime(2026, 11, 25, h, m);

  group('plan', () {
    test('10 min before, at the start, 2 and 5 min later', () {
      final p = planStartAlarms([mission()], morning);
      expect(p.map((a) => a.at), [at(10, 50), at(11, 0), at(11, 2), at(11, 5)]);
      expect(p.map((a) => a.kind.loud), [false, true, true, true]);
      expect(p.first.title, 'Za 10 min zaczynasz: Prysznic');
      expect(p[1].title, 'Zaczynamy: Prysznic');
      expect(p[1].body, contains('będziesz ok. 12:05, 5 min po czasie'));
      expect(p.last.body, contains('będziesz ok. 12:10, 10 min po czasie'));
    });

    test('start in the past: nothing rings', () {
      expect(planStartAlarms([mission()], at(11, 6)), isEmpty);
      // The heads-up has passed, the alarm has not.
      expect(planStartAlarms([mission()], at(10, 55)).length, 3);
      // Unanswered: the repeats are still coming.
      expect(planStartAlarms([mission()], at(11, 1)).map((a) => a.at), [
        at(11, 2),
        at(11, 5),
      ]);
    });

    test('snooze moves the alarm, without another heads-up', () {
      final p = planStartAlarms(
        [mission()],
        at(11, 0),
        snoozes: {'m1': at(11, 5)},
      );
      expect(p.map((a) => a.at), [at(11, 5), at(11, 7), at(11, 10)]);
      expect(p.first.body, contains('będziesz ok. 12:10'));
      expect(
        arrivalSentence(mission(), at(11, 5)),
        'Będziesz ok. 12:05, 5 min po czasie.',
      );
      expect(
        arrivalSentence(mission(), at(10, 50)),
        'Będziesz ok. 11:50, na czas.',
      );
      // A few seconds of reaction time are not a late start.
      expect(
        arrivalSentence(mission(), DateTime(2026, 11, 25, 11, 0, 40)),
        'Będziesz ok. 12:00, na czas.',
      );
    });

    test('started early: its alarms are gone, the next mission keeps its', () {
      final a = mission(), b = mission(id: 'm2', hour: 18);
      final p = planStartAlarms(
        [a, b],
        at(10, 0),
        session: sessionOf(a, at(10, 0)),
      );
      expect(p.map((x) => x.missionId).toSet(), {'m2'});
    });

    test('a mission past midnight starts the evening before', () {
      final m = mission(day: DateTime(2026, 11, 26), hour: 0, minute: 30);
      expect(planStartAlarms([m], morning).map((a) => a.at), [
        at(23, 20),
        at(23, 30),
        at(23, 32),
        at(23, 35),
      ]);
    });

    test('two missions close together: both ring, ids never clash', () {
      final a = mission(), b = mission(id: 'm2', hour: 12, minute: 1);
      final p = planStartAlarms([a, b], morning);
      expect(p.length, 8);
      expect(p.map((x) => x.id).toSet().length, 8);
      // While the first one runs, the second says so.
      final busy = planStartAlarms(
        [a, b],
        at(10, 0),
        session: sessionOf(a, at(10, 0)),
      );
      expect(busy[1].body, startsWith('Najpierw dokończ: Dentysta.'));
    });

    test('ids stay clear of the running mission and fit 32 bits', () {
      for (final a in planStartAlarms([mission()], morning)) {
        expect(isStartAlarmId(a.id), isTrue);
        expect(a.id, lessThan(1 << 31));
        expect(promptIds.contains(a.id), isFalse);
      }
      for (final id in [1, 20, ...promptIds]) {
        expect(isStartAlarmId(id), isFalse);
      }
    });

    test('no alarms beyond the horizon, for the sample or without blocks', () {
      final far = mission(day: DateTime(2027, 1, 10));
      final sample = mission(id: sampleMissionId);
      final empty = mission(id: 'e').copyWith(steps: []);
      expect(planStartAlarms([far, sample, empty], morning), isEmpty);
    });

    test('never more alarms than phones accept, the nearest first', () {
      final many = [
        for (var i = 0; i < 100; i++) mission(id: 'x$i', minute: i % 60),
      ];
      final p = planStartAlarms(many, morning);
      expect(p.length, maxStartAlarms);
      expect(p.first.at, at(10, 50));
    });

    test('clock change: the plan follows the wall clock', () {
      // Meaningful with TZ=Europe/Warsaw: clocks go forward on 28.03.2027
      // and back on 25.10.2026. True in every zone.
      for (final day in [DateTime(2027, 3, 28), DateTime(2026, 10, 25)]) {
        final m = mission(day: day, hour: 7, minutes: 360);
        final now = day.subtract(const Duration(days: 1));
        final ring = planStartAlarms([m], now)[1].at;
        expect(m.arriveAt.hour, 7);
        expect(m.arriveAt.difference(ring), const Duration(hours: 6));
      }
    });
  });

  group('diff', () {
    Map<int, String?> asPending(List<StartAlarm> l) => {
      for (final a in l) a.id: a.payload,
    };

    test('nothing to do when nothing changed', () {
      final p = planStartAlarms([mission()], morning);
      final d = diffStartAlarms(asPending(p), p);
      expect(d.cancel, isEmpty);
      expect(d.schedule, isEmpty);
    });

    test('edited, deleted, longer block, moved by a time zone', () {
      final old = asPending(planStartAlarms([mission()], morning));
      // Deleted.
      expect(diffStartAlarms(old, const []).cancel.length, 4);
      // A block takes longer now: same ids, new times.
      final longer = planStartAlarms([mission(minutes: 67)], morning);
      final d = diffStartAlarms(old, longer);
      expect(d.schedule.length, 4);
      expect(d.schedule[1].at, at(10, 53));
      // A new zone gives other instants for the same wall clock.
      final moved = {
        for (final e in old.entries)
          e.key: e.value!.replaceFirst(RegExp(r'\|\d+\|'), '|123|'),
      };
      final again = planStartAlarms([mission()], morning);
      expect(diffStartAlarms(moved, again).schedule.length, 4);
    });

    test('other notifications are left alone', () {
      expect(diffStartAlarms({1: null, 10: 'm#0'}, const []).cancel, isEmpty);
    });
  });

  test('which notifications may stay on screen', () {
    final m = mission();
    final ring = startAlarmId('m1', StartAlarmKind.ring);
    expect(liveStartNoticeIds([m], at(11, 1)), contains(ring));
    expect(liveStartNoticeIds([m], at(10, 0)), isEmpty);
    expect(
      liveStartNoticeIds([m], at(11, 1), session: sessionOf(m, at(11, 1))),
      isEmpty,
    );
    expect(liveStartNoticeIds([m], at(11, 1), snoozes: {'m1': at(11, 6)}), {
      snoozeNoticeId('m1'),
    });
    expect(
      liveStartNoticeIds([m.copyWith(arriveHour: 15)], at(11, 1)),
      isEmpty,
    );
  });

  test('payload round trip', () {
    final p = planStartAlarms([mission()], morning);
    expect(parseStartPayload(p[1].payload), (missionId: 'm1', loud: true));
    expect(parseStartPayload(p[0].payload), (missionId: 'm1', loud: false));
    // MainActivity.kt checks this prefix.
    expect(p[1].payload, startsWith('start|ring'));
    expect(p[3].payload, startsWith('start|ring'));
    expect(parseStartPayload('m1#0'), isNull);
    expect(parseStartPayload(null), isNull);
  });

  group('handing over to Android', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    // The plugin refuses dates in the past of the real clock.
    Mission ahead() => mission(day: DateTime(2099, 11, 25));
    final early = DateTime(2099, 11, 25, 8);
    DateTime at(int h, int m) => DateTime(2099, 11, 25, h, m);
    late Map<int, String?> pending;
    late Set<int> active;
    late List<MethodCall> calls;

    setUp(() {
      pending = {};
      active = {};
      calls = [];
      AndroidFlutterLocalNotificationsPlugin.registerWith();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (c) async {
            calls.add(c);
            final a = c.arguments;
            switch (c.method) {
              case 'pendingNotificationRequests':
                return [
                  for (final e in pending.entries)
                    {'id': e.key, 'title': '', 'body': '', 'payload': e.value},
                ];
              case 'getActiveNotifications':
                return [
                  for (final id in active) {'id': id},
                ];
              case 'cancel':
                pending.remove((a as Map)['id']);
                active.remove(a['id']);
              case 'zonedSchedule':
                pending[(a as Map)['id'] as int] = a['payload'] as String?;
              case 'show':
                active.add((a as Map)['id'] as int);
              case 'canScheduleExactNotifications':
                return true;
            }
            return null;
          });
    });

    Future<void> arm(
      List<Mission> missions,
      DateTime now, {
      RunSession? session,
      bool force = false,
      bool exact = true,
    }) => armStartAlarms(
      FlutterLocalNotificationsPlugin(),
      missions: missions,
      snoozes: const {},
      session: session,
      now: now,
      exact: exact,
      force: force,
    );
    Iterable<MethodCall> scheduled() =>
        calls.where((c) => c.method == 'zonedSchedule');

    test(
      'loud alarm: alarm clock, alarm stream, full screen, looping',
      () async {
        await arm([ahead()], early);
        expect(pending.length, 4);
        final soon = scheduled().first.arguments['platformSpecifics'] as Map;
        final ring =
            scheduled().elementAt(1).arguments['platformSpecifics'] as Map;
        expect(soon['scheduleMode'], 'exactAllowWhileIdle');
        expect(soon['fullScreenIntent'], isFalse);
        expect(ring['scheduleMode'], 'alarmClock');
        expect(ring['fullScreenIntent'], isTrue);
        expect(ring['audioAttributesUsage'], AudioAttributesUsage.alarm.value);
        expect(ring['additionalFlags'], [4]);
        expect(ring['timeoutAfter'], 60000);
        expect((ring['actions'] as List).map((a) => a['title']), [
          'Zaczynam',
          'Za 5 min',
        ]);
      },
    );

    test('a second pass does nothing; force schedules all again', () async {
      await arm([ahead()], early);
      calls.clear();
      await arm([ahead()], early);
      expect(scheduled(), isEmpty);
      await arm([ahead()], early, force: true);
      expect(scheduled().length, 4);
      expect(pending.length, 4);
    });

    test('starting the mission silences the ring and its repeats', () async {
      final m = ahead();
      await arm([m], early);
      final ring = startAlarmId('m1', StartAlarmKind.ring);
      pending.remove(ring);
      active.add(ring);
      await arm([m], at(11, 1)); // still ringing, left alone
      expect(active, {ring});
      await arm([m], at(11, 1), session: sessionOf(m, at(11, 1)));
      expect(active, isEmpty);
      expect(pending, isEmpty);
    });

    test('without the exact alarm permission it still schedules', () async {
      await arm([ahead()], early, exact: false);
      expect(
        scheduled().map(
          (c) => c.arguments['platformSpecifics']['scheduleMode'],
        ),
        everyElement('inexactAllowWhileIdle'),
      );
    });

    test(
      '"Za 5 min" with the app closed: rings later, says how late',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = await LocalStore.open();
        await store.saveMissions([ahead()]);
        await snoozeFromNotification('m1', at(11, 0));
        expect(store.loadSnoozes(), {'m1': at(11, 5)});
        expect(pending.length, 3);
        final shown = calls.singleWhere((c) => c.method == 'show').arguments;
        expect(shown['title'], 'Jeszcze 5 min, do 11:05');
        expect(shown['body'], 'Będziesz ok. 12:05, 5 min po czasie.');
        // A mission deleted in the meantime: nothing happens.
        await snoozeFromNotification('gone', at(11, 0));
        expect(store.loadSnoozes().keys, ['m1']);
      },
    );
  });
}
