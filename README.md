# OnTime Quest

A real-life game for people who are always late. You say when you must
**arrive**, the app plans your blocks backwards and tells you when to start.
Each block becomes a countdown stage with **Gotowe** (Done) and **+5 min**.
Arriving on time feeds and grows your companion, **Tiko**.

Android first, iOS later. Flutter, local storage only, no backend.
UI copy is in Polish for the first friend test.

| Today | Mission | Countdown | Reward | Tiko | Progress |
|---|---|---|---|---|---|
| ![](docs/screenshots/03_today.png) | ![](docs/screenshots/04_mission.png) | ![](docs/screenshots/06_countdown.png) | ![](docs/screenshots/07_reward.png) | ![](docs/screenshots/08_tiko.png) | ![](docs/screenshots/09_progress.png) |

## Run it

Requires Flutter stable **3.50+** (Dart 3.14). Check with `flutter doctor`.

```bash
flutter pub get
flutter run            # pick an Android emulator or a phone with USB debugging
flutter test           # unit + widget tests
flutter analyze
flutter build apk      # debug-signed APK in build/app/outputs/flutter-apk/
```

> Since Flutter 3.4x the Material widgets come from the `material_ui`
> package (`import 'package:material_ui/material_ui.dart';`).

## What works

- **Onboarding:** your name, then pick a companion: Tiko, the car
  (Kaszlak, from a wreck to a rally car) or none (minimal mode). Rudi (fox)
  is shown as "coming soon". Companion and minimal mode can be changed
  later in settings (gear on Dziś); progress is shared.
- **Visible progress:** besides the 5 stages, perks unlock at 2/4/7/10
  on-time arrivals (scarf or racing stripes, sparkles, gold ears or rims,
  glow or neon). The reward screen announces what is new and shows the
  next reward. The hat shows from the first stage. The companion is drawn
  large so all this is visible.
- **Minimal mode:** no companion tab, room, points or apples; plain
  countdown and a short summary after arrival. Points still count in the
  background, so switching back loses nothing.
- **Dziś (Today):** one big card with the next mission and the time to start
  it, "start now" (+20 if early), then later today, and a small Tiko with the
  streak, points and meters.
- **Plan:** missions grouped by day. **New mission:** goal, arrival time,
  today/tomorrow/date, "use a set", a time line from the start to the goal (drag,
  swipe to delete, tap for minutes; longer blocks are taller), the most
  frequent blocks to add with one tap, and a "zwykle 32 min" hint from
  history.
- **Repeating missions:** once, on workdays or on chosen weekdays.
  "Pomiń dziś" skips one day with one tap (with undo). Editing or deleting
  asks "tylko ta" or "wszystkie".
- **Start alarm:** rings when it is time to start, also with the screen
  locked, the phone asleep or the app closed. See "Start alarm" below.
- **Blocks & sets:** a library with a bottom sheet for icon, minutes, the
  history hint ("Ustaw 32", +15), and toggles (sound, allow +5).
- **Countdown:** the stage, a ring with the time left ("11 min 20 s", never
  like a time of day) and one line: "Zdążysz" or "Spóźnisz się o 4 min". The
  whole screen is green when calm, yellow when the stage is ending or the
  plan is behind, coral when it is over. Gotowe / +5 min. Survives app
  restarts.
- **Sound:** chiptune jingles (block start, 2 min left, 3-2-1, time up,
  Gotowe, finish) synthesised in code, plus a Polish narrator: "Pan Zegarek"
  (male) or "Pani Minutka" (female), or none. Speaker icon on Dziś and on the
  countdown. See "Voice" below.
- **Reward:** on time is decided by the clock (the last block is the trip).
  Points are itemised: +100 on time, +2/min per block finished early (max 10),
  +20 early start, +20 without +5, +5/day streak (max 50). An honest
  "Spóźniłem się" gives +10. Food: an apple per block finished in time and a
  cookie for arriving on time.
- **Tiko:** feed, 5 evolution stages by on-time count (egg, chick at 1, Tiko
  at 15, Wanderer at 40, ??? at 100), and a shop (apples, hat, plant, lamp).
  Bought items show up in the room. No punishments: Tiko never dies or gets
  sick, and fullness never drops below 20%.
- **Streak:** days in a row on time. Only being late ends it; days without a
  mission (weekends, holidays, skipped or never started) are neutral.
- **Postęp (Progress):** on-time % and average lateness (last 30 days vs your
  first 5 missions), minutes late per week, the last 2 weeks, and the blocks
  whose times were learned.

## Not done yet

- In-app sounds and the narrator only play while the countdown screen is
  open; in the background you get the notification reminders instead.
- Location-based arrival (it is a button for now).
- Rudi the fox, more scenes and items.
- Public holidays: workdays mean Monday to Friday, skip the day by hand.

## Start alarm (Android)

1. 10 min before the start: an ordinary "Za 10 min zaczynasz: …".
2. At the start: a loud alarm (own channel "Alarm startu", alarm volume,
   vibration, looping for a minute). On a locked phone it opens
   full screen with **Zaczynam** and **Za 5 min**; the snooze says what it
   costs ("Będziesz ok. 12:05, 5 min po czasie").
3. No reaction: again after 2 and 5 min, then it stops.

How it is built:

- `lib/logic/start_alarms.dart` is pure: missions + time → the exact list of
  alarms, their stable ids (from 2^30 up, away from the ids of a running
  mission) and the difference to what is already scheduled.
- `lib/notifications/start_alarm_scheduler.dart` applies that difference with
  flutter_local_notifications (`alarmClock` mode, which wakes the phone from
  Doze). It runs after every change in the app and when the app opens.
- `RearmReceiver.kt` runs the same Dart code without a screen after a
  restart, an app update, or a time or time zone change. It replaces the
  plugin's boot receiver, which would ring everything missed while the phone
  was off and does not react to time zones.
- Alarms are scheduled 14 days ahead, repeating missions included, so they
  ring even if the app is not opened for a week. Opening it moves the 14
  days forward.
- `MainActivity` may show over the lock screen. When the display goes off
  and no mission is running, the app steps back so it does not cover the
  lock screen.

Limits set by Android: after a restart alarms come back once the phone has
been unlocked for the first time; "Force stop" in system settings removes
them until the app is opened again. Google Play will need a declaration for
`USE_FULL_SCREEN_INTENT` and `USE_EXACT_ALARM` (alarm app).

Permissions are asked for when the first mission is saved. If something is
missing, Dziś shows a red card with a button to the settings.

## Repeating missions

A series is an ordinary `Mission` with `repeatDays` (weekdays of the arrival)
and `skippedDays`. `lib/logic/recurrence.dart` turns it into missions on
concrete days with stable ids (`<series>@2026-12-28`); screens, alarms and the
countdown only see those. A day changed with "tylko ta" is stored as its own
mission. Learned block times go into the series, so every later day has them.
The saved format only gained optional fields; data from older versions opens
unchanged (`test/recurrence_test.dart`).

## Notifications (Android)

While a mission runs (`lib/notifications/`):

- **Ongoing notification:** block name, a live countdown to the end of the
  block, a progress bar, what comes next and the projected arrival, with
  **Gotowe** and **+5 min** buttons. A foreground service (type
  `specialUse`) keeps it updating every 10 s while the app is minimised; it
  stops when the mission ends or is aborted.
- **Reminders:** heads-up "Za 2 min koniec: …" and "Czas minął: …",
  scheduled as exact alarms for the current block. They are armed only when
  the app is in the background, so they never double up with the in-app
  sounds, and are re-planned after Gotowe or +5.
- **Buttons when the app is not running:** a background handler queues the
  press with its time; the app applies it on the next tick or start. A
  press on an old notification (for a block that is already done) is
  ignored.

Permissions: notifications,
`USE_EXACT_ALARM`, `FOREGROUND_SERVICE_SPECIAL_USE`. Both the special-use
service and exact alarms need a short justification on Google Play later.

## Voice

The lines live in `lib/audio/voice_lines.dart`, each with an id such as
`m_warn_1`. For now they are read by the phone's own Polish text-to-speech
(`flutter_tts`), with pitch and speed tuned per narrator; if Google's male
or female Polish voice is installed it is picked automatically.

To use recorded voices instead, drop files at
`assets/voice/male/<id>.mp3` or `assets/voice/female/<id>.mp3` and list
`assets/voice/male/` and `assets/voice/female/` under `assets:` in
`pubspec.yaml`. A clip is used when it exists; otherwise TTS reads the line.
Lines with `{name}` or `{min}` stay on TTS.

Tone rules for new lines: funny and warm, never shaming. Late means
"we can still make it".

## Design rules

The app is used half asleep and in a hurry, so each screen has one main
thing. Colours, spacing and text styles live in `lib/theme`, never in a
screen. Text contrast is at least 4.5:1, buttons are at least 48 dp, and every
screen works at 360 x 640 dp with 160% system font. `test/theme_test.dart` and
`test/design_test.dart` check this. Animations stop when the system reduces
motion. Before and after pictures: [docs/design-refresh](docs/design-refresh).

## Code map

```
lib/
  main.dart, app.dart     entry, provider wiring, theme
  theme/                  colours, spacing, text styles, time states (TimeTone)
  art/                    companions, room and block icons, drawn in code
  models/                 Block/BlockSet, Mission/PlanStep, RunSession,
                          CompanionState + stages + shop, history
  logic/                  planner (backwards, learning, streak), start alarms,
                          recurrence, rewards, format
  audio/                  cue tracker, jingles, voice lines, sound player
  notifications/          start alarm, ongoing progress notification,
                          reminders, buttons
  data/                   LocalStore (shared_preferences JSON) + starter data
  state/app_state.dart    the one ChangeNotifier screens talk to
  screens/                onboarding, today, start alarm, missions, mission editor, blocks,
                          set editor, countdown, reward, companion, progress
test/                     planner + rewards, app state, full-flow widget tests
assets/fonts/             Manrope (SIL OFL)
```
