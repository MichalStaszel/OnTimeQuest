import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../art/block_icon.dart';
import '../art/companion_art.dart';
import '../art/companion_view.dart';
import '../logic/format.dart';
import '../logic/start_alarms.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../theme/time_tone.dart';
import '../widgets/ui.dart';

/// Opens with the start alarm, also over the lock screen: the time, the
/// first block and two buttons.
class StartAlarmScreen extends StatefulWidget {
  const StartAlarmScreen({super.key, required this.missionId});

  final String missionId;

  static Future<void> open(BuildContext context, String missionId) =>
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StartAlarmScreen(missionId: missionId),
        ),
      );

  @override
  State<StartAlarmScreen> createState() => _StartAlarmScreenState();
}

class _StartAlarmScreenState extends State<StartAlarmScreen> {
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final now = app.now();
    final m = app.missionById(widget.missionId);
    if (m == null || m.steps.isEmpty) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AppButton(
              'Wróć',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      );
    }
    final running = app.session;
    final snoozed = app.snoozedUntil(m);
    final first = m.steps.first;
    return Scaffold(
      backgroundColor: TimeTone.calm.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Gap.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) => SingleChildScrollView(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          Column(
                            children: [
                              if (!app.minimal)
                                CompanionView(
                                  look: app.look,
                                  mood: snoozed == null
                                      ? CompanionMood.hurry
                                      : CompanionMood.sleep,
                                  size: 88,
                                ),
                              // The time fills the width of the screen.
                              SizedBox(
                                width: double.infinity,
                                child: MediaQuery.withNoTextScaling(
                                  child: FittedBox(
                                    child: Text(
                                      hhmm(now),
                                      style: AppText.clock(),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          AppCard(
                            radius: Radii.l,
                            padding: const EdgeInsets.all(Gap.l),
                            child: Row(
                              children: [
                                BlockIcon(first.icon, size: 52),
                                const SizedBox(width: Gap.l),
                                Expanded(
                                  child: Text(
                                    snoozed == null
                                        ? 'Zaczynamy: ${first.name}'
                                        : 'Drzemka do ${hhmm(snoozed)}',
                                    style: AppText.heading(),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Gap.m,
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${m.title} o ${hhmm(m.arriveAt)}',
                                  textAlign: TextAlign.center,
                                  style: AppText.strong(),
                                ),
                                Text(
                                  snoozed == null
                                      ? 'Jeśli zaczniesz teraz: ${lowerFirst(arrivalSentence(m, now))}'
                                      : arrivalSentence(m, snoozed),
                                  textAlign: TextAlign.center,
                                  style: AppText.label(TimeTone.calm.soft),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (running != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: Gap.s),
                  child: Text(
                    'Najpierw dokończ: ${running.title}.',
                    textAlign: TextAlign.center,
                    style: AppText.label(TimeTone.calm.soft),
                  ),
                ),
              AppButton(
                running == null ? 'Zaczynam' : 'Wróć do odliczania',
                big: true,
                onPressed: () => app.startFromAlarm(m.id),
              ),
              const SizedBox(height: Gap.m),
              if (snoozed == null) ...[
                AppButton(
                  'Za 5 min',
                  tone: ButtonTone.outline,
                  big: true,
                  onPressed: () => app.snoozeStart(m),
                ),
                const SizedBox(height: Gap.s),
                Text(
                  arrivalSentence(m, now.add(snoozeFor)),
                  textAlign: TextAlign.center,
                  style: AppText.label(TimeTone.calm.soft),
                ),
              ] else
                AppButton(
                  'Dobrze',
                  tone: ButtonTone.outline,
                  big: true,
                  onPressed: () => Navigator.of(context).maybePop(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
