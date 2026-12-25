import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/local_store.dart';
import '../logic/format.dart';
import '../logic/recurrence.dart';
import '../logic/start_alarms.dart';
import '../models/mission.dart';
import '../models/run_session.dart';
import '../theme/palette.dart';
import 'mission_notice.dart';
import 'session_notifications.dart';

/// Puts the plan from logic/start_alarms.dart into the Android alarm
/// system. Used by the app, by the notification button handler and by
/// RearmReceiver.kt (restart, time zone change, app update).

const actionStart = 'start';
const actionSnooze = 'snooze';
const _icon = '@mipmap/ic_launcher';

/// Android's Notification.FLAG_INSISTENT: repeat the sound until the
/// notification is answered, closed or times out.
const _flagInsistent = 4;

/// One ring lasts this long; then it is quiet until the next repeat.
const ringLength = Duration(minutes: 1);

final startAlarmChannel = AndroidNotificationChannel(
  'start_alarm_v1',
  'Alarm startu',
  description: 'Głośny alarm, gdy pora zacząć się szykować.',
  importance: Importance.max,
  playSound: true,
  sound: const RawResourceAndroidNotificationSound('start_alarm'),
  audioAttributesUsage: AudioAttributesUsage.alarm,
  enableVibration: true,
  vibrationPattern: Int64List.fromList([0, 600, 300, 600, 300, 900, 600]),
);

const startSoonChannel = AndroidNotificationChannel(
  'start_soon_v1',
  'Zaraz start',
  description: 'Przypomnienie 10 min przed startem i potwierdzenie drzemki.',
  importance: Importance.defaultImportance,
);

AndroidNotificationDetails _details(StartAlarmKind kind) => kind.loud
    ? AndroidNotificationDetails(
        startAlarmChannel.id,
        startAlarmChannel.name,
        channelDescription: startAlarmChannel.description,
        icon: _icon,
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        sound: startAlarmChannel.sound,
        audioAttributesUsage: AudioAttributesUsage.alarm,
        enableVibration: true,
        vibrationPattern: startAlarmChannel.vibrationPattern,
        category: AndroidNotificationCategory.alarm,
        visibility: NotificationVisibility.public,
        fullScreenIntent: true,
        additionalFlags: Int32List.fromList([_flagInsistent]),
        timeoutAfter: ringLength.inMilliseconds,
        color: Palette.accent,
        styleInformation: const BigTextStyleInformation(''),
        actions: const [
          AndroidNotificationAction(
            actionStart,
            'Zaczynam',
            showsUserInterface: true,
          ),
          AndroidNotificationAction(actionSnooze, 'Za 5 min'),
        ],
      )
    : _quietDetails(timeout: soonBefore);

AndroidNotificationDetails _quietDetails({
  required Duration timeout,
  bool silent = false,
}) => AndroidNotificationDetails(
  startSoonChannel.id,
  startSoonChannel.name,
  channelDescription: startSoonChannel.description,
  icon: _icon,
  importance: Importance.defaultImportance,
  visibility: NotificationVisibility.public,
  color: Palette.accent,
  silent: silent,
  timeoutAfter: timeout.inMilliseconds,
);

/// Makes the system's alarms match the missions. Only differences are
/// touched, so a ringing alarm that is still valid keeps ringing.
///
/// [force] schedules everything anew even if the plugin believes it is
/// already scheduled: after a restart or a force stop Android has dropped
/// the alarms, but the plugin's own list still names them.
Future<void> armStartAlarms(
  FlutterLocalNotificationsPlugin plugin, {
  required List<Mission> missions,
  required Map<String, DateTime> snoozes,
  required RunSession? session,
  required DateTime now,
  required bool exact,
  bool force = false,
  DateTime Function() clock = DateTime.now,
}) async {
  final wanted = planStartAlarms(
    missions,
    now,
    snoozes: snoozes,
    session: session,
  );
  final pending = {
    for (final p in await plugin.pendingNotificationRequests())
      if (isStartAlarmId(p.id)) p.id: p.payload,
  };
  final diff = diffStartAlarms(pending, wanted);
  for (final id in diff.cancel) {
    await plugin.cancel(id: id);
  }

  final live = liveStartNoticeIds(
    missions,
    now,
    snoozes: snoozes,
    session: session,
  );
  for (final n in await plugin.getActiveNotifications()) {
    final id = n.id;
    if (id != null && isStartAlarmId(id) && !live.contains(id)) {
      await plugin.cancel(id: id);
    }
  }

  for (final a in force ? wanted : diff.schedule) {
    // Its moment came while this loop was running: the plugin would throw.
    if (!a.at.isAfter(clock())) continue;
    await plugin.zonedSchedule(
      id: a.id,
      title: a.title,
      body: a.body,
      payload: a.payload,
      scheduledDate: tz.TZDateTime.from(a.at.toUtc(), tz.UTC),
      androidScheduleMode: !exact
          ? AndroidScheduleMode.inexactAllowWhileIdle
          : a.kind.loud
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle,
      notificationDetails: NotificationDetails(android: _details(a.kind)),
    );
  }
}

Future<bool> _canBeExact(FlutterLocalNotificationsPlugin plugin) async =>
    await plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.canScheduleExactNotifications() ??
    false;

/// [armStartAlarms] from what is saved on the device, without the app.
Future<void> armStartAlarmsFromStore(
  FlutterLocalNotificationsPlugin plugin,
  LocalStore store,
  DateTime now, {
  bool force = false,
}) async => armStartAlarms(
  plugin,
  missions: upcomingMissions(store.loadMissions() ?? const [], now),
  snoozes: store.loadSnoozes(),
  session: store.loadSession(),
  now: now,
  exact: await _canBeExact(plugin),
  force: force,
);

/// "Za 5 min" on the notification, with the app closed or in the
/// background: rings again in 5 minutes and says what that means.
Future<void> snoozeFromNotification(String missionId, DateTime now) async {
  final store = await LocalStore.open();
  await store.reload();
  final m = upcomingMissions(
    store.loadMissions() ?? const [],
    now,
  ).where((m) => m.id == missionId).firstOrNull;
  if (m == null || store.loadSession()?.missionId == missionId) return;
  final until = now.add(snoozeFor);
  await store.saveSnoozes(store.loadSnoozes()..[missionId] = until, now);
  final plugin = FlutterLocalNotificationsPlugin();
  await armStartAlarmsFromStore(plugin, store, now);
  await plugin.show(
    id: snoozeNoticeId(missionId),
    title: 'Jeszcze 5 min, do ${hhmm(until)}',
    body: arrivalSentence(m, until),
    notificationDetails: NotificationDetails(
      android: _quietDetails(timeout: snoozeFor, silent: true),
    ),
  );
}

/// Started by RearmReceiver.kt, without any screen, when Android has
/// dropped the alarms or their moment has moved.
@pragma('vm:entry-point')
Future<void> rearmAlarmsInBackground() async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  try {
    final store = await LocalStore.open();
    await store.reload();
    final now = DateTime.now();
    final plugin = FlutterLocalNotificationsPlugin();
    await armStartAlarmsFromStore(plugin, store, now, force: true);
    final saved = store.loadSession();
    if (saved != null && !saved.finished) {
      final s = projectActions(saved, store.peekQueuedActions());
      await armBlockAlerts(
        plugin,
        s,
        now,
        warn: warnFor(store.loadBlocks(), s),
        exact: await _canBeExact(plugin),
      );
    }
    debugPrint('Alarms planned again.');
  } catch (e, st) {
    debugPrint('Re-arming alarms failed: $e\n$st');
  } finally {
    await const MethodChannel('ontimequest/rearm').invokeMethod<void>('done');
  }
}
