import '../models/mission.dart';
import '../models/run_session.dart';
import 'format.dart';

/// Pure planning of the "time to start" alarms: which ones should exist in
/// the system right now. No Android here, so everything can be tested.

/// The four notifications of one mission start.
enum StartAlarmKind {
  /// Ordinary heads-up [soonBefore] the start.
  soon,

  /// The loud alarm at the start (or when a snooze ends), and its repeats.
  ring,
  ringAgain,
  ringLast;

  bool get loud => this != soon;
}

const soonBefore = Duration(minutes: 10);
const snoozeFor = Duration(minutes: 5);

/// How long after the first ring the repeats come if nobody reacts.
const repeatAfter = {
  StartAlarmKind.ring: Duration.zero,
  StartAlarmKind.ringAgain: Duration(minutes: 2),
  StartAlarmKind.ringLast: Duration(minutes: 5),
};

/// Alarms are handed to the system this far ahead, so they work without
/// opening the app in between.
const alarmHorizon = Duration(days: 14);

/// Some phones (Samsung) refuse more than 500 alarms per app.
const maxStartAlarms = 200;

/// The example mission from the first launch must not wake anyone up.
const sampleMissionId = 'm-sample';

class StartAlarm {
  const StartAlarm({
    required this.id,
    required this.kind,
    required this.missionId,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;
  final StartAlarmKind kind;
  final String missionId;
  final DateTime at;
  final String title;
  final String body;

  /// Identifies the alarm and everything that matters about it: if any of
  /// it changes, the payload changes and the alarm is scheduled again.
  /// MainActivity.kt recognises loud alarms by the "start|ring" prefix.
  String get payload =>
      'start|${kind.name}|$missionId|${at.millisecondsSinceEpoch}|'
      '${_fnv('$title\n$body')}';
}

/// The mission id inside a start alarm's payload, or null for other
/// notifications.
({String missionId, bool loud})? parseStartPayload(String? payload) {
  final p = payload?.split('|');
  if (p == null || p.length < 3 || p.first != 'start') return null;
  return (missionId: p[2], loud: p[1].startsWith('ring'));
}

/// FNV-1a, because String.hashCode may differ between app runs.
int _fnv(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h;
}

/// Start alarms use ids from 2^30 up, far from the small fixed ids of the
/// running mission's notifications.
const _idBase = 0x40000000;
bool isStartAlarmId(int id) => id >= _idBase;
int startAlarmId(String missionId, StartAlarmKind kind) =>
    _idBase | (_fnv('$missionId|${kind.name}') & 0x3fffffff);

/// The quiet "snoozed until" confirmation.
int snoozeNoticeId(String missionId) =>
    _idBase | (_fnv('$missionId|snoozed') & 0x3fffffff);

/// Arrival if the mission starts at [start], and how late that is.
({DateTime arrival, int late}) arrivalWhenStarting(Mission m, DateTime start) {
  final arrival = start.add(Duration(minutes: m.totalMinutes));
  // Whole minutes, like the clock shows them: a few seconds are not "late".
  final late = arrival.difference(m.arriveAt).inMinutes;
  return (arrival: arrival, late: late < 0 ? 0 : late);
}

/// "Będziesz ok. 12:05, 5 min po czasie."
String arrivalSentence(Mission m, DateTime start) {
  final a = arrivalWhenStarting(m, start);
  return a.late == 0
      ? 'Będziesz ok. ${hhmm(a.arrival)}, na czas.'
      : 'Będziesz ok. ${hhmm(a.arrival)}, ${durationLabel(a.late)} po czasie.';
}

/// When the alarm of [m] first rings: its start, or the end of the snooze.
DateTime ringTime(Mission m, Map<String, DateTime> snoozes) =>
    snoozes[m.id] ?? m.startAt;

bool _wantsAlarms(Mission m, RunSession? session) =>
    m.id != sampleMissionId && m.steps.isNotEmpty && session?.missionId != m.id;

/// All alarms that should be waiting in the system at [now]: only future
/// ones, soonest first. A start that has already passed rings no more,
/// apart from repeats still ahead.
List<StartAlarm> planStartAlarms(
  Iterable<Mission> missions,
  DateTime now, {
  Map<String, DateTime> snoozes = const {},
  RunSession? session,
}) {
  final until = now.add(alarmHorizon);
  final out = <StartAlarm>[];
  for (final m in missions) {
    if (!_wantsAlarms(m, session)) continue;
    final base = ringTime(m, snoozes);
    final first = m.steps.first;
    void add(StartAlarmKind kind, DateTime at, String title, String body) {
      if (!at.isAfter(now) || at.isAfter(until)) return;
      out.add(
        StartAlarm(
          id: startAlarmId(m.id, kind),
          kind: kind,
          missionId: m.id,
          at: at,
          title: title,
          body: body,
        ),
      );
    }

    if (!snoozes.containsKey(m.id)) {
      add(
        StartAlarmKind.soon,
        base.subtract(soonBefore),
        'Za ${soonBefore.inMinutes} min zaczynasz: ${first.name}',
        '${m.title} o ${hhmm(m.arriveAt)}. Start o ${hhmm(base)}.',
      );
    }
    for (final MapEntry(key: kind, value: delay) in repeatAfter.entries) {
      final at = base.add(delay);
      add(
        kind,
        at,
        'Zaczynamy: ${first.name}',
        [
          if (_busyAt(session, at)) 'Najpierw dokończ: ${session!.title}.',
          '${m.title} o ${hhmm(m.arriveAt)}.',
          'Za 5 min: ${lowerFirst(arrivalSentence(m, at.add(snoozeFor)))}',
        ].join(' '),
      );
    }
  }
  out.sort((a, b) => a.at.compareTo(b.at));
  return out.length > maxStartAlarms ? out.sublist(0, maxStartAlarms) : out;
}

/// Whether another mission will probably still be running at [at].
bool _busyAt(RunSession? s, DateTime at) =>
    s != null &&
    !s.finished &&
    at.isBefore(s.arriveAt.add(const Duration(hours: 1)));

String lowerFirst(String s) => s[0].toLowerCase() + s.substring(1);

/// Ids of notifications that may stay on screen at [now]. Anything else in
/// the start alarm range belongs to a mission that was started, snoozed,
/// moved or deleted, and should be taken down.
Set<int> liveStartNoticeIds(
  Iterable<Mission> missions,
  DateTime now, {
  Map<String, DateTime> snoozes = const {},
  RunSession? session,
}) {
  final live = <int>{};
  for (final m in missions) {
    if (!_wantsAlarms(m, session)) continue;
    final base = ringTime(m, snoozes);
    if (base.isAfter(now)) {
      if (snoozes.containsKey(m.id)) {
        live.add(snoozeNoticeId(m.id));
      } else if (!base.subtract(soonBefore).isAfter(now)) {
        live.add(startAlarmId(m.id, StartAlarmKind.soon));
      }
    } else {
      for (final kind in repeatAfter.keys) {
        live.add(startAlarmId(m.id, kind));
      }
    }
  }
  return live;
}

/// What to change in the system so that exactly [wanted] is scheduled.
/// [pending] maps scheduled ids to their payloads.
({List<int> cancel, List<StartAlarm> schedule}) diffStartAlarms(
  Map<int, String?> pending,
  List<StartAlarm> wanted,
) {
  final byId = {for (final a in wanted) a.id: a};
  return (
    cancel: [
      for (final e in pending.entries)
        if (isStartAlarmId(e.key) && byId[e.key]?.payload != e.value) e.key,
    ],
    schedule: [
      for (final a in byId.values)
        if (pending[a.id] != a.payload) a,
    ],
  );
}
