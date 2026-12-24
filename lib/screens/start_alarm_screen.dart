import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/format.dart';
import '../logic/start_alarms.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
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
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight - 48),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      const SizedBox(height: 24),
                      FittedBox(
                        child: Text(
                          hhmm(now),
                          style: numStyle(130, color: Palette.gold),
                        ),
                      ),
                      Text(
                        snoozed == null
                            ? 'Zaczynamy: ${m.steps.first.name}'
                            : 'Drzemka do ${hhmm(snoozed)}',
                        textAlign: TextAlign.center,
                        style: ts(size: 26, weight: 600),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        '${m.title} o ${hhmm(m.arriveAt)}',
                        textAlign: TextAlign.center,
                        style: ts(size: 17, color: Palette.muted),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        snoozed == null
                            ? 'Jeśli zaczniesz teraz: ${lowerFirst(arrivalSentence(m, now))}'
                            : arrivalSentence(m, snoozed),
                        textAlign: TextAlign.center,
                        style: ts(size: 15, color: Palette.muted),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 32),
                    child: Column(
                      children: [
                        if (running != null) ...[
                          Text(
                            'Najpierw dokończ: ${running.title}.',
                            style: ts(size: 14, color: Palette.muted),
                          ),
                          const SizedBox(height: 10),
                        ],
                        AppButton(
                          running == null ? 'Zaczynam' : 'Wróć do odliczania',
                          size: 20,
                          onPressed: () => app.startFromAlarm(m.id),
                        ),
                        const SizedBox(height: 12),
                        if (snoozed == null) ...[
                          AppButton(
                            'Za 5 min',
                            tone: ButtonTone.outline,
                            size: 18,
                            onPressed: () => app.snoozeStart(m),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            arrivalSentence(m, now.add(snoozeFor)),
                            textAlign: TextAlign.center,
                            style: ts(size: 14, color: Palette.muted),
                          ),
                        ] else
                          AppButton(
                            'Dobrze',
                            tone: ButtonTone.outline,
                            size: 18,
                            onPressed: () => Navigator.of(context).maybePop(),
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
    );
  }
}
