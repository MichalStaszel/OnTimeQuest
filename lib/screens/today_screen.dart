import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../art/companion_art.dart';
import '../art/companion_view.dart';
import '../art/room_view.dart';
import '../logic/format.dart';
import '../models/mission.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../theme/time_tone.dart';
import '../widgets/alert_check.dart';
import '../widgets/sound_sheet.dart';
import '../widgets/ui.dart';
import 'countdown_screen.dart';
import 'home_shell.dart';
import 'mission_edit_screen.dart';

/// Screen 02: one thing first, the next mission and when to start it.
/// The rest of the day and the companion are below.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final next = app.nextMission;
    final running = app.session;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        Gap.screen,
        Gap.xs,
        Gap.screen,
        Gap.xl,
      ),
      children: [
        Row(
          children: [
            const SizedBox(width: Gap.xs),
            Expanded(
              child: Text(
                [_greeting(app), longDate(app.now())].join('\n'),
                style: AppText.label(),
              ),
            ),
            IconButton(
              tooltip: 'Ustawienia',
              onPressed: () => showSettingsSheet(context),
              icon: const Icon(Icons.settings_outlined, color: Palette.muted),
            ),
          ],
        ),
        const AlarmBanner(),
        if (running != null)
          _RunningCard(
            title: running.title,
            onOpen: () => CountdownScreen.open(context),
          )
        else if (next != null)
          _NextCard(mission: next)
        else
          _MainCard(
            children: [
              Text('Brak zaplanowanych misji', style: AppText.heading()),
              const SizedBox(height: Gap.s),
              Text(
                'Podaj, gdzie i na kiedy musisz być, a policzę, kiedy zacząć.',
                style: AppText.body(Palette.muted),
              ),
              const SizedBox(height: Gap.l),
              AppButton(
                'Nowa misja',
                big: true,
                onPressed: () => MissionEditScreen.open(context),
              ),
            ],
          ),
        if (app.laterToday.isNotEmpty) ...[
          const SectionLabel('Później dziś'),
          for (final m in app.laterToday) ...[
            MissionTile(
              mission: m,
              onTap: () => MissionEditScreen.open(context, mission: m),
              onSkip: m.seriesId == null
                  ? null
                  : () => skipWithUndo(context, m),
            ),
            const SizedBox(height: Gap.s),
          ],
        ],
        const SizedBox(height: Gap.xl),
        if (app.minimal)
          Text(
            'Seria: ${daysWord(app.streak)}',
            textAlign: TextAlign.center,
            style: AppText.label(),
          )
        else
          const _CompanionStrip(),
      ],
    );
  }
}

String _greeting(AppState app) {
  final h = app.now().hour;
  final hello = h < 5 || h >= 18 ? 'Dobry wieczór' : 'Dzień dobry';
  final name = app.companion.userName;
  return name.isEmpty ? hello : '$hello, $name';
}

/// The companion on Today: small, with its meters beside it.
class _CompanionStrip extends StatelessWidget {
  const _CompanionStrip();

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    return InkWell(
      onTap: showCompanionTab,
      borderRadius: BorderRadius.circular(Radii.m),
      child: Padding(
        padding: const EdgeInsets.all(Gap.xs),
        child: Row(
          children: [
            CompanionView(
              look: app.look,
              mood: restingMood(app),
              label: app.species.name,
            ),
            const SizedBox(width: Gap.m),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    spacing: Gap.m,
                    children: [
                      Text(
                        'Seria: ${daysWord(app.streak)}',
                        style: AppText.label(Palette.text),
                      ),
                      Text(
                        '${pts(app.companion.coins)} punktów',
                        style: AppText.label(Palette.text),
                      ),
                    ],
                  ),
                  const SizedBox(height: Gap.s),
                  Row(
                    children: [
                      Expanded(
                        child: Meter(
                          label: 'Najedzony',
                          value: app.fullness,
                          color: Palette.apricot,
                        ),
                      ),
                      const SizedBox(width: Gap.m),
                      Expanded(
                        child: Meter(
                          label: 'Humor',
                          value: app.mood,
                          color: Palette.accent,
                        ),
                      ),
                      const SizedBox(width: Gap.m),
                      Expanded(
                        child: Meter(
                          label: 'Do nagrody',
                          value: app.unlockProgress,
                          color: Palette.lilac,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asleep at night, otherwise content.
CompanionMood restingMood(AppState app) {
  final h = app.now().hour;
  return h >= 22 || h < 6 ? CompanionMood.sleep : CompanionMood.calm;
}

/// The room with the companion as it is now (stage, hat, bought items).
class CompanionRoom extends StatelessWidget {
  const CompanionRoom({super.key, this.feast = false, this.look, this.mood});

  final bool feast;

  /// Defaults to the companion as it is now.
  final CompanionLook? look;
  final CompanionMood? mood;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.companion;
    return RoomView(
      look: look ?? app.look,
      mood: mood ?? restingMood(app),
      label: app.species.name,
      items: RoomItems(
        plant: c.owned.contains('plant'),
        lamp: c.owned.contains('lamp'),
        food: c.foodCount > 0,
        feast: feast,
      ),
    );
  }
}

/// The one white card that Today is about.
class _MainCard extends StatelessWidget {
  const _MainCard({required this.children, this.onTap});

  final List<Widget> children;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      borderRadius: BorderRadius.all(Radius.circular(Radii.l)),
      boxShadow: [
        BoxShadow(color: Palette.shadow, blurRadius: 24, offset: Offset(0, 6)),
      ],
    ),
    child: AppCard(
      radius: Radii.l,
      padding: const EdgeInsets.all(Gap.xl),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    ),
  );
}

class _NextCard extends StatelessWidget {
  const _NextCard({required this.mission});

  final Mission mission;

  @override
  Widget build(BuildContext context) {
    final app = context.read<AppState>();
    final now = app.now();
    final early = now.isBefore(
      mission.startAt.subtract(const Duration(minutes: 1)),
    );
    final snoozed = app.snoozedUntil(mission);
    final ahead = mission.startAt.isAfter(now);
    final day = dayLabel(mission.startAt, now);
    return _MainCard(
      onTap: () => MissionEditScreen.open(context, mission: mission),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.s,
          runSpacing: Gap.xs,
          children: [
            Text('Następna misja', style: AppText.label()),
            if (snoozed != null)
              Pill(text: 'Drzemka do ${hhmm(snoozed)}')
            else if (ahead)
              Pill(
                text: day == 'dziś'
                    ? relative(mission.startAt, now)
                    : '$day, ${relative(mission.startAt, now)}',
              )
            else
              Pill(
                text: 'Pora ruszać!',
                color: TimeTone.over.accent,
                background: TimeTone.over.track,
              ),
          ],
        ),
        const SizedBox(height: Gap.s),
        Text(mission.title, style: AppText.title()),
        const SizedBox(height: Gap.l),
        Text('zacznij o', style: AppText.strong(Palette.accent)),
        BigTime(hhmm(mission.startAt)),
        Text(
          'żeby być na miejscu o ${hhmm(mission.arriveAt)}',
          style: AppText.body(),
        ),
        const SizedBox(height: Gap.screen),
        AppButton(
          'Zacznij teraz',
          big: true,
          onPressed: mission.steps.isEmpty
              ? null
              : () {
                  app.startSession(mission);
                  CountdownScreen.open(context);
                },
        ),
        if (early && !app.minimal)
          Padding(
            padding: const EdgeInsets.only(top: Gap.s),
            child: Text(
              '+20 punktów za wcześniejszy start',
              textAlign: TextAlign.center,
              style: AppText.label(),
            ),
          ),
        if (mission.seriesId != null)
          TextButton(
            onPressed: () => skipWithUndo(context, mission),
            child: Text('Pomiń $day', style: AppText.strong(Palette.muted)),
          ),
      ],
    );
  }
}

/// "Pomiń dziś": one tap, with a way back.
void skipWithUndo(BuildContext context, Mission m) {
  final app = context.read<AppState>();
  final undo = app.skipOccurrence(m);
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(
          'Pominięte: ${m.title}, ${dayLabel(m.startAt, app.now())}',
        ),
        action: SnackBarAction(label: 'Cofnij', onPressed: undo),
        // With an action it would otherwise stay until dismissed.
        persist: false,
      ),
    );
}

class _RunningCard extends StatelessWidget {
  const _RunningCard({required this.title, required this.onOpen});

  final String title;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => _MainCard(
    children: [
      Text('Misja w toku', style: AppText.strong(Palette.accent)),
      const SizedBox(height: Gap.xs),
      Text(title, style: AppText.title()),
      const SizedBox(height: Gap.l),
      AppButton('Wróć do odliczania', big: true, onPressed: onOpen),
    ],
  );
}

/// A mission row: start time, title, details.
class MissionTile extends StatelessWidget {
  const MissionTile({
    super.key,
    required this.mission,
    this.onTap,
    this.onSkip,
    this.details,
  });

  final Mission mission;
  final VoidCallback? onTap;

  /// Shows "Pomiń" for one day of a repeating mission.
  final VoidCallback? onSkip;

  /// Replaces the usual second line.
  final String? details;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Text(hhmm(mission.startAt), style: AppText.numberM()),
          const SizedBox(width: Gap.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  mission.title.isEmpty ? 'Bez nazwy' : mission.title,
                  style: AppText.strong(),
                ),
                Text(
                  details ??
                      [
                        'bądź o ${hhmm(mission.arriveAt)}',
                        if (mission.setName != null)
                          'zestaw „${mission.setName}”'
                        else
                          blocksWord(mission.steps.length),
                      ].join(' · '),
                  style: AppText.label(),
                ),
              ],
            ),
          ),
          if (onSkip != null)
            IconButton(
              tooltip: 'Pomiń dziś',
              onPressed: onSkip,
              icon: const Icon(Icons.event_busy, color: Palette.muted),
            ),
        ],
      ),
    );
  }
}

/// Used by the reward screen's "Nakarm" button.
void showCompanionTab() => HomeShell.tab.value = HomeShell.companion;
