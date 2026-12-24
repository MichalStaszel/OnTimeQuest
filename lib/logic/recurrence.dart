import '../models/mission.dart';

/// Turning a repeating mission (a series) into missions on concrete days.
/// Pure functions. Weekdays always mean the day of the arrival, so a
/// mission for 00:30 on Tuesday starts on Monday evening.

const workdays = {1, 2, 3, 4, 5};

DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

DateTime addDays(DateTime day, int n) =>
    DateTime(day.year, day.month, day.day + n);

/// 2026-12-28. Also the key for skipped days in the saved data.
String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

/// The same id every time, so alarms, snoozes and a running mission can
/// refer to an occurrence that is not stored anywhere.
String occurrenceId(String seriesId, DateTime day) =>
    '$seriesId@${dayKey(day)}';

/// The mission of [series] on [day]. The caller checks the day.
Mission occurrenceOn(Mission series, DateTime day) => Mission(
  id: occurrenceId(series.id, day),
  title: series.title,
  day: dateOnly(day),
  arriveHour: series.arriveHour,
  arriveMinute: series.arriveMinute,
  steps: series.steps,
  setName: series.setName,
  seriesId: series.id,
);

/// Missions as they really happen between [from] and [to] (days, both
/// included): one-off missions unchanged, whatever their day, and series
/// spread over their weekdays without the skipped ones. Soonest first.
List<Mission> expandMissions(
  Iterable<Mission> stored,
  DateTime from,
  DateTime to,
) {
  final out = <Mission>[];
  for (final m in stored) {
    if (!m.repeats) {
      out.add(m);
      continue;
    }
    var day = dateOnly(from);
    if (day.isBefore(m.day)) day = dateOnly(m.day);
    for (; !day.isAfter(to); day = addDays(day, 1)) {
      if (m.repeatDays.contains(day.weekday) &&
          !m.skippedDays.contains(dayKey(day))) {
        out.add(occurrenceOn(m, day));
      }
    }
  }
  return out..sort((a, b) => a.arriveAt.compareTo(b.arriveAt));
}

/// Everything that matters from [now] on, far enough for the alarms.
/// Starts the day before, for a mission that is just ending after midnight.
List<Mission> upcomingMissions(Iterable<Mission> stored, DateTime now) =>
    expandMissions(
      stored,
      addDays(dateOnly(now), -1),
      addDays(dateOnly(now), 15),
    );

/// [series] without [day]: skipped, done, or changed "only this one".
/// Forgets skipped days that are long over, so the list stays short.
Mission withoutDay(Mission series, DateTime day, DateTime now) {
  final old = dayKey(addDays(dateOnly(now), -7));
  return series.copyWith(
    skippedDays: {
      for (final d in series.skippedDays)
        if (d.compareTo(old) >= 0) d,
      dayKey(day),
    },
  );
}

Mission withDay(Mission series, DateTime day) =>
    series.copyWith(skippedDays: {...series.skippedDays}..remove(dayKey(day)));

/// "codziennie" / "dni robocze" / "pn, śr, pt"
String repeatLabel(Set<int> days) {
  if (days.length == 7) return 'codziennie';
  if (days.length == 5 && days.containsAll(workdays)) return 'dni robocze';
  final sorted = days.toList()..sort();
  return sorted.map((d) => shortWeekdays[d - 1]).join(', ');
}

const shortWeekdays = ['pn', 'wt', 'śr', 'cz', 'pt', 'so', 'nd'];
