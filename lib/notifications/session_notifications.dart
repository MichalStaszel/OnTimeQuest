import 'dart:async';
import 'dart:ui' show DartPluginRegistrant;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/local_store.dart';
import '../logic/start_alarms.dart';
import '../models/block.dart';
import '../models/run_session.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import 'mission_notice.dart';
import 'start_alarm_scheduler.dart';

const _ongoingId = 1;
const _testId = 20;
const _actionDone = 'done';
const _actionPlus5 = 'plus5';
const _icon = '@mipmap/ic_launcher';

/// Channel settings can't be changed after Android creates a channel, so a
/// new id gives everyone the alarm sound; the old channel is deleted.
const _alertChannelId = 'block_alerts_v2';
const _oldAlertChannelIds = ['mission_prompts'];

final _alertChannel = AndroidNotificationChannel(
  _alertChannelId,
  'Koniec etapu',
  description:
      'Alarm z dźwiękiem 2 min przed końcem etapu, na końcu i chwilę po, '
      'także przy zgaszonym ekranie.',
  importance: Importance.max,
  playSound: true,
  sound: const RawResourceAndroidNotificationSound('block_end'),
  // Alarm stream: plays even when the ringer/notification volume is low.
  audioAttributesUsage: AudioAttributesUsage.alarm,
  enableVibration: true,
  vibrationPattern: Int64List.fromList([0, 400, 200, 400, 200, 700]),
);

/// Gotowe / +5 pressed while the app's own code is not listening (screen
/// off, app in the background or closed). Runs in a separate isolate.
///
/// The press is queued for the app, and the next block's alarms are armed
/// right here, so the following block also rings without opening the app.
@pragma('vm:entry-point')
Future<void> onNotificationActionInBackground(NotificationResponse r) async {
  final id = r.actionId;
  final start = parseStartPayload(r.payload);
  if (id == actionSnooze && start != null) {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    try {
      await snoozeFromNotification(start.missionId, DateTime.now());
    } catch (e, st) {
      debugPrint('Snooze failed: $e\n$st');
    }
    return;
  }
  if (id != _actionDone && id != _actionPlus5) return;
  WidgetsFlutterBinding.ensureInitialized();
  // Plugins (shared_preferences, notifications) are not registered in a
  // background isolate by default.
  DartPluginRegistrant.ensureInitialized();
  await LocalStore.queueAction(
    QueuedAction(id!, r.payload ?? '', DateTime.now()),
  );
  try {
    final store = await LocalStore.open();
    await store.reload();
    final saved = store.loadSession();
    if (saved == null || saved.finished) return;
    final s = projectActions(saved, store.peekQueuedActions());
    final plugin = FlutterLocalNotificationsPlugin();
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    final now = DateTime.now();
    await armBlockAlerts(
      plugin,
      s,
      now,
      warn: warnFor(store.loadBlocks(), s),
      exact: await android?.canScheduleExactNotifications() ?? false,
    );
    if (!s.finished) {
      final n = missionNotice(s, now);
      await plugin.show(
        id: _ongoingId,
        title: n.title,
        body: n.body,
        notificationDetails: NotificationDetails(android: ongoingDetails(n)),
        payload: n.payload,
      );
    }
  } catch (e, st) {
    debugPrint('Background notification action failed: $e\n$st');
  }
}

/// Whether the current block wants the "2 min left" alert.
bool warnFor(List<Block>? blocks, RunSession s) {
  if (s.finished) return false;
  final id = s.current.blockId;
  if (id == null) return true;
  for (final b in blocks ?? const <Block>[]) {
    if (b.id == id) return b.warnBeforeEnd;
  }
  return true;
}

List<AndroidNotificationAction> _actions(bool plusFive) => [
  const AndroidNotificationAction(
    _actionDone,
    'Gotowe',
    cancelNotification: false,
  ),
  if (plusFive)
    const AndroidNotificationAction(
      _actionPlus5,
      '+5 min',
      cancelNotification: false,
    ),
];

AndroidNotificationDetails ongoingDetails(MissionNotice n) =>
    AndroidNotificationDetails(
      'mission_progress',
      'Misja w toku',
      channelDescription: 'Pasek postępu i licznik bieżącego etapu.',
      icon: _icon,
      importance: Importance.low,
      priority: Priority.low,
      ongoing: true,
      autoCancel: false,
      onlyAlertOnce: true,
      playSound: false,
      enableVibration: false,
      showProgress: true,
      maxProgress: MissionNotice.maxProgress,
      progress: n.progress,
      usesChronometer: true,
      chronometerCountDown: true,
      when: n.endsAt.millisecondsSinceEpoch,
      showWhen: true,
      color: n.over ? Palette.rose : Palette.teal,
      category: AndroidNotificationCategory.progress,
      visibility: NotificationVisibility.public,
      styleInformation: BigTextStyleInformation(n.body),
      actions: _actions(n.allowPlusFive),
    );

AndroidNotificationDetails _alertDetails({
  required bool plusFive,
  bool buttons = true,
}) => AndroidNotificationDetails(
  _alertChannel.id,
  _alertChannel.name,
  channelDescription: _alertChannel.description,
  icon: _icon,
  importance: Importance.max,
  priority: Priority.max,
  playSound: true,
  sound: _alertChannel.sound,
  audioAttributesUsage: AudioAttributesUsage.alarm,
  enableVibration: true,
  vibrationPattern: _alertChannel.vibrationPattern,
  category: AndroidNotificationCategory.alarm,
  visibility: NotificationVisibility.public,
  color: Palette.gold,
  timeoutAfter: 10 * 60 * 1000,
  actions: buttons ? _actions(plusFive) : null,
);

/// Cancels the old block alerts and schedules the ones of [s]'s current
/// block as system alarms. They ring even if the app is closed or the
/// phone sleeps. Usable from the app and from the background isolate.
Future<void> armBlockAlerts(
  FlutterLocalNotificationsPlugin plugin,
  RunSession s,
  DateTime now, {
  required bool warn,
  required bool exact,
}) async {
  for (final id in promptIds) {
    await plugin.cancel(id: id);
  }
  if (s.finished) return;
  for (final p in promptsFor(s, now, warn: warn)) {
    await plugin.zonedSchedule(
      id: p.id,
      title: p.title,
      body: p.body,
      payload: stepPayload(s),
      scheduledDate: tz.TZDateTime.from(p.at.toUtc(), tz.UTC),
      // alarmClock: the most reliable kind, Doze and battery savers let it
      // through on time. Needs the exact alarm permission.
      androidScheduleMode: exact
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: _alertDetails(plusFive: s.current.allowPlusFive),
      ),
    );
  }
}

/// What may stop alerts from reaching the user, for the settings screen.
class AlertStatus {
  const AlertStatus({
    required this.supported,
    required this.notifications,
    required this.exactAlarms,
    this.fullScreen = true,
    this.lastError,
  });

  final bool supported;
  final bool notifications;
  final bool exactAlarms;

  /// The start alarm may open over the lock screen. Without it the alarm
  /// still rings, only as a notification.
  final bool fullScreen;
  final String? lastError;

  bool get ok => !supported || (notifications && exactAlarms && fullScreen);
}

/// Android notifications for a running mission:
///
/// * an ongoing notification with the block name, a countdown, a progress
///   bar and Gotowe / +5 buttons (a foreground service keeps it alive);
/// * alarms with sound 2 minutes before a block ends, when it ends and 3
///   minutes later. They are scheduled in the system as soon as a block
///   starts, so they ring with the screen off or the app closed, and
///   rescheduled whenever the block or its length changes.
///
/// It also keeps the alarms that start missions up to date, see
/// start_alarm_scheduler.dart.
class SessionNotifications with WidgetsBindingObserver {
  SessionNotifications(this.app, this.store);

  final AppState app;
  final LocalStore store;
  final _plugin = FlutterLocalNotificationsPlugin();
  AndroidFlutterLocalNotificationsPlugin? _android;
  Timer? _timer;
  bool _running = false;
  bool _serviceStarted = false;
  String _scheduledFor = '';
  String? _lastError;
  static const _window = MethodChannel('ontimequest/window');

  /// The start alarms as last handed to the system.
  String _startPlan = '';

  /// Alarm (re)scheduling runs one at a time, in order.
  Future<void> _chain = Future.value();

  bool get _supported => defaultTargetPlatform == TargetPlatform.android;

  Future<void> start() async {
    if (!_supported) return;
    _android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(_icon),
      ),
      onDidReceiveNotificationResponse: _onResponse,
      onDidReceiveBackgroundNotificationResponse:
          onNotificationActionInBackground,
    );
    await _guard('channel', () async {
      for (final old in _oldAlertChannelIds) {
        await _android?.deleteNotificationChannel(channelId: old);
      }
      await _android?.createNotificationChannel(_alertChannel);
      await _android?.createNotificationChannel(startAlarmChannel);
      await _android?.createNotificationChannel(startSoonChannel);
    });
    WidgetsBinding.instance.addObserver(this);
    app.addListener(_sync);
    app.addListener(syncStartAlarms);
    await _drainQueue();
    // The app was closed and a start alarm opened it.
    await _guard('launch', () async {
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final r = launch?.notificationResponse;
      if (launch?.didNotificationLaunchApp == true &&
          r != null &&
          parseStartPayload(r.payload) != null) {
        _onResponse(r);
      }
    });
    _sync();
    // Force: a force stop drops alarms without telling the app.
    syncStartAlarms(force: true);
  }

  /// Hands the current start alarms to the system. Cheap when nothing
  /// changed, so it can follow every state change.
  void syncStartAlarms({bool force = false}) {
    if (!_supported) return;
    final missions = app.missionsForAlarms;
    final snoozes = store.loadSnoozes();
    final session = app.session;
    final now = app.now();
    final plan = [
      for (final a in planStartAlarms(
        missions,
        now,
        snoozes: snoozes,
        session: session,
      ))
        a.payload,
      ...liveStartNoticeIds(missions, now, snoozes: snoozes, session: session),
    ].join('\n');
    if (!force && plan == _startPlan) return;
    _startPlan = plan;
    _chain = _chain.then(
      (_) => _guard('start alarms', () async {
        await armStartAlarms(
          _plugin,
          missions: missions,
          snoozes: snoozes,
          session: session,
          now: now,
          exact: await _android?.canScheduleExactNotifications() ?? false,
          force: force,
        );
      }),
    );
  }

  Future<void> _guard(String what, Future<void> Function() f) async {
    try {
      await f();
    } catch (e, st) {
      _lastError = '$what: $e';
      debugPrint('SessionNotifications $what failed: $e\n$st');
    }
  }

  void _onResponse(NotificationResponse r) {
    final id = r.actionId;
    final start = parseStartPayload(r.payload);
    if (start != null) {
      if (id == actionStart) {
        app.startFromAlarm(start.missionId);
      } else if (start.loud) {
        app.showStartAlarm(start.missionId);
      }
      return;
    }
    if (id == _actionDone || id == _actionPlus5) {
      app.applyNotificationAction(
        QueuedAction(id!, r.payload ?? '', DateTime.now()),
      );
    }
  }

  Future<void> _drainQueue() async {
    for (final a in await store.takeQueuedActions()) {
      app.applyNotificationAction(a);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(
        // Reads what the notification buttons saved in the meantime.
        store.reload().then((_) => _drainQueue()).then((_) {
          _sync();
          syncStartAlarms(force: true);
          app.storeReloaded();
        }),
      );
    }
  }

  /// Called on every state change and every few seconds while a mission
  /// runs.
  void _sync() {
    final s = app.session;
    if (s == null || s.finished) {
      if (_running) unawaited(_stop());
      return;
    }
    if (!_running) {
      _running = true;
      unawaited(askPermissionsOnce());
      unawaited(_missionRunning(true));
      _timer = Timer.periodic(const Duration(seconds: 10), (_) async {
        await _drainQueue();
        _sync();
      });
    }
    unawaited(_guard('ongoing', () => _showOngoing(s)));
    _schedule(s);
  }

  void _schedule(RunSession s) {
    final key = '${stepPayload(s)}:${s.allowedMinutes}:${s.stepStartedAt}';
    if (key == _scheduledFor) return;
    _scheduledFor = key;
    _chain = _chain.then(
      (_) => _guard('alarms', () async {
        await armBlockAlerts(
          _plugin,
          s,
          app.now(),
          warn: warnFor(app.blocks, s),
          exact: await _android?.canScheduleExactNotifications() ?? false,
        );
      }),
    );
  }

  /// Lets the countdown stay over the lock screen while a mission runs.
  Future<void> _missionRunning(bool v) =>
      _guard('window', () => _window.invokeMethod<void>('missionRunning', v));

  /// The first time a mission is saved (or started). Later the Today
  /// screen shows what is missing, instead of asking again and again.
  Future<void> askPermissionsOnce() async {
    if (!_supported || store.askedForAlarms) return;
    await store.setAskedForAlarms();
    await requestPermissions(openSettings: false);
  }

  /// Asks for what the alerts need: posting notifications, exact alarms
  /// and the full-screen alarm (the last two open a system screen, only if
  /// not granted). [openSettings]: if notifications stay refused, open
  /// their settings, because Android stops showing the question.
  Future<void> requestPermissions({bool openSettings = true}) async {
    if (!_supported) return;
    await _guard('permissions', () async {
      final granted = await _android?.requestNotificationsPermission();
      if (granted == false) {
        if (openSettings) await _android?.openAppNotificationSettings();
        return; // one settings screen at a time
      }
      if (await _android?.canScheduleExactNotifications() == false) {
        await _android?.requestExactAlarmsPermission();
      } else if (openSettings && !await _canShowFullScreen()) {
        await _android?.requestFullScreenIntentPermission();
      }
    });
    app.storeReloaded(); // refreshes the banner on Today
    // Alarms may have been scheduled inexact before the grant.
    _scheduledFor = '';
    final s = app.session;
    if (s != null && !s.finished) _schedule(s);
    syncStartAlarms(force: true);
  }

  Future<bool> _canShowFullScreen() async {
    try {
      return await _window.invokeMethod<bool>('canShowFullScreen') ?? true;
    } catch (_) {
      return true;
    }
  }

  /// Notifications are on, and the start alarm's own channel too.
  Future<bool> _alarmsAudible() async {
    if (await _android?.areNotificationsEnabled() != true) return false;
    final channels = await _android?.getNotificationChannels() ?? const [];
    return !channels.any(
      (c) => c.id == startAlarmChannel.id && c.importance == Importance.none,
    );
  }

  Future<AlertStatus> status() async {
    if (!_supported) {
      return const AlertStatus(
        supported: false,
        notifications: true,
        exactAlarms: true,
      );
    }
    return AlertStatus(
      supported: true,
      notifications: await _alarmsAudible(),
      exactAlarms: await _android?.canScheduleExactNotifications() ?? false,
      fullScreen: await _canShowFullScreen(),
      lastError: _lastError,
    );
  }

  /// A test alert in [after], scheduled exactly like a block's end, so it
  /// can be checked with the screen off.
  Future<void> testAlert({Duration after = const Duration(seconds: 15)}) =>
      _guard('test', () async {
        final exact = await _android?.canScheduleExactNotifications() ?? false;
        await _plugin.zonedSchedule(
          id: _testId,
          title: 'Test alarmu: działa!',
          body: 'Tak zadzwoni koniec etapu przy zgaszonym ekranie.',
          scheduledDate: tz.TZDateTime.from(
            DateTime.now().add(after).toUtc(),
            tz.UTC,
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.alarmClock
              : AndroidScheduleMode.inexactAllowWhileIdle,
          notificationDetails: NotificationDetails(
            android: _alertDetails(plusFive: false, buttons: false),
          ),
        );
      });

  Future<void> _showOngoing(RunSession s) async {
    final n = missionNotice(s, app.now());
    final details = ongoingDetails(n);
    if (_serviceStarted) {
      // Same id: updates the service's notification in place.
      await _plugin.show(
        id: _ongoingId,
        title: n.title,
        body: n.body,
        notificationDetails: NotificationDetails(android: details),
        payload: n.payload,
      );
      return;
    }
    try {
      // Started while the app is in front (mission start), so Android 12+
      // allows it; later updates only refresh the notification.
      _serviceStarted = true;
      await _android?.startForegroundService(
        id: _ongoingId,
        title: n.title,
        body: n.body,
        notificationDetails: details,
        payload: n.payload,
        foregroundServiceTypes: {
          AndroidServiceForegroundType.foregroundServiceTypeSpecialUse,
        },
      );
    } catch (e) {
      debugPrint('Foreground service not started: $e');
      // Without the service a plain ongoing notification still shows the
      // progress; the alarms don't depend on it.
      await _plugin.show(
        id: _ongoingId,
        title: n.title,
        body: n.body,
        notificationDetails: NotificationDetails(android: details),
        payload: n.payload,
      );
    }
  }

  Future<void> _stop() async {
    _running = false;
    unawaited(_missionRunning(false));
    _scheduledFor = '';
    _timer?.cancel();
    _timer = null;
    _chain = _chain.then(
      (_) => _guard('stop', () async {
        for (final id in promptIds) {
          await _plugin.cancel(id: id);
        }
      }),
    );
    _serviceStarted = false;
    await _guard('stop', () async {
      await _android?.stopForegroundService();
      await _plugin.cancel(id: _ongoingId);
    });
  }
}
