import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../art/companion_art.dart';
import '../art/companion_view.dart';
import '../audio/cues.dart';
import '../models/run_session.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../theme/time_tone.dart';
import '../widgets/dialogs.dart';
import '../widgets/sound_sheet.dart';
import '../widgets/ui.dart';
import 'reward_screen.dart';

/// Screen 05: what am I doing, how much time is left, will I make it.
/// The whole screen changes colour as the stage runs out.
class CountdownScreen extends StatefulWidget {
  const CountdownScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const CountdownScreen()));

  @override
  State<CountdownScreen> createState() => _CountdownScreenState();
}

class _CountdownScreenState extends State<CountdownScreen> {
  late final Timer _ticker;
  bool _leaving = false;
  CueTracker? _cues;
  Timer? _cheer;
  bool get _cheering => _cheer != null;

  /// Plays the sounds due since the last frame (each fires once).
  void _playCues(AppState app, RunSession s, DateTime now) {
    final cues = _cues ??= CueTracker(
      warnFor: (i) {
        final id = s.steps[i].blockId;
        return id == null || (app.blockById(id)?.warnBeforeEnd ?? true);
      },
    );
    for (final c in cues.update(s, now)) {
      app.sound.play(c, app.soundSettings);
    }
  }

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
    _cheer?.cancel();
    super.dispose();
  }

  void _leaveWhenDone(RunSession? s) {
    if (_leaving || (s != null && !s.finished)) return;
    _leaving = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (s == null) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const RewardScreen()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.session;
    final now = app.now();
    if (s != null) _playCues(app, s, now);
    _leaveWhenDone(s);
    if (s == null || s.finished) return const Scaffold();

    final remaining = s.remaining(now);
    final behind = s.minutesBehind(now);
    final time = TimeTone.of(remaining, s.allowedMinutes);
    // A calm screen must not promise time that the whole plan does not have.
    final hurry = time == TimeTone.calm && behind > 0;
    final tone = hurry ? TimeTone.ending : time;
    final next = s.next;
    final scaler = MediaQuery.textScalerOf(context);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _askAbort(app);
      },
      child: Scaffold(
        backgroundColor: tone.background,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Gap.s),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Przerwij misję',
                      onPressed: () => _askAbort(app),
                      icon: const Icon(Icons.close),
                    ),
                    Expanded(
                      child: Text(
                        'Etap ${s.index + 1} z ${s.steps.length}',
                        textAlign: TextAlign.center,
                        style: AppText.label(tone.soft),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dźwięki',
                      onPressed: () => showSoundSheet(context),
                      icon: Icon(
                        app.soundSettings.silent
                            ? Icons.volume_off
                            : Icons.volume_up,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    // The ring takes what the texts leave.
                    final ring = math
                        .min(
                          box.maxWidth - 78,
                          box.maxHeight - scaler.scale(170) - 40,
                        )
                        .clamp(150.0, 320.0);
                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: Gap.xl),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              children: [
                                Text(
                                  s.current.name,
                                  textAlign: TextAlign.center,
                                  style: AppText.hero(),
                                ),
                                Text(
                                  hurry ? 'Przyspiesz trochę' : tone.line,
                                  textAlign: TextAlign.center,
                                  style: AppText.strong(tone.accent),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: Gap.s,
                              ),
                              child: CountdownRing(
                                tone: tone,
                                remaining: remaining,
                                allowedMinutes: s.allowedMinutes,
                                size: ring,
                              ),
                            ),
                            _Status(
                              tone: tone,
                              behind: behind,
                              look: app.minimal ? null : app.look,
                              cheering: _cheering,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Gap.xl,
                  Gap.m,
                  Gap.xl,
                  Gap.m,
                ),
                child: Row(
                  children: [
                    if (s.current.allowPlusFive) ...[
                      Expanded(
                        flex: 10,
                        child: AppButton(
                          '+5 min',
                          tone: ButtonTone.outline,
                          big: true,
                          color: tone.accent,
                          onPressed: app.addFiveMinutes,
                        ),
                      ),
                      const SizedBox(width: Gap.m),
                    ],
                    Expanded(
                      flex: 18,
                      child: AppButton(
                        'Gotowe',
                        big: true,
                        color: tone.accent,
                        onPressed: () => _done(app),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(Gap.xl, 0, Gap.xl, Gap.l),
                child: Text(
                  next == null
                      ? 'To ostatni etap. Potem meta!'
                      : 'Dalej: ${next.name}, ${next.minutes} min',
                  textAlign: TextAlign.center,
                  style: AppText.label(tone.soft),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Tiko is happy for a moment when a stage is done in time.
  void _done(AppState app) {
    final inTime = !app.session!.remaining(app.now()).isNegative;
    app.completeStep();
    _cheer?.cancel();
    _cheer = inTime
        ? Timer(const Duration(seconds: 3), () => setState(() => _cheer = null))
        : null;
  }

  Future<void> _askAbort(AppState app) async {
    if (await confirm(
      context,
      'Przerwać misję? Odliczanie się skończy, punkty za nią nie wpadną.',
      yes: 'Przerwij',
    )) {
      app.abortSession();
    }
  }
}

/// What decides if we make it: one sentence about the arrival.
class _Status extends StatelessWidget {
  const _Status({
    required this.tone,
    required this.behind,
    required this.look,
    required this.cheering,
  });

  final TimeTone tone;
  final int behind;

  /// Null in minimal mode.
  final CompanionLook? look;
  final bool cheering;

  @override
  Widget build(BuildContext context) {
    final late = behind > 0;
    final mood = cheering
        ? CompanionMood.happy
        : late || tone == TimeTone.over
        ? CompanionMood.worried
        : tone == TimeTone.ending
        ? CompanionMood.hurry
        : CompanionMood.calm;
    return AppCard(
      radius: Radii.l,
      child: Row(
        children: [
          if (look != null) ...[
            CompanionView(look: look!, mood: mood),
            const SizedBox(width: Gap.m),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  late ? 'Spóźnisz się o\u00A0$behind\u00A0min' : 'Zdążysz',
                  style: AppText.heading(
                    late ? TimeTone.over.accent : tone.accent,
                  ),
                ),
                Text(
                  late
                      ? (tone == TimeTone.over
                            ? 'Skończ teraz i ruszaj dalej'
                            : 'Skończ wcześniej, a nadrobisz')
                      : (behind == 0
                            ? 'Będziesz na styk'
                            : 'Będziesz ok. ${-behind} min przed czasem'),
                  style: AppText.label(Palette.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Time left in the stage: a ring that empties and a big number with its
/// unit ("11 min 20 s"), so it never looks like a time of day.
class CountdownRing extends StatelessWidget {
  const CountdownRing({
    super.key,
    required this.tone,
    required this.remaining,
    required this.allowedMinutes,
    required this.size,
  });

  final TimeTone tone;
  final Duration remaining;
  final int allowedMinutes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final over = remaining.isNegative;
    final secs = remaining.inSeconds.abs();
    final m = secs ~/ 60, s = secs % 60;
    final label = over ? 'po czasie' : 'zostało';
    final small = MediaQuery.textScalerOf(context).scale(size * 0.055);
    return Semantics(
      label: over ? 'Po czasie o $m min $s s' : 'Zostało $m min $s s',
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: _RingPainter(
            tone,
            over ? 1 : remaining.inSeconds / (allowedMinutes * 60),
          ),
          child: Padding(
            padding: EdgeInsets.all(size * 0.14),
            // Sized by the ring: already far bigger than any system font.
            child: MediaQuery.withNoTextScaling(
              child: FittedBox(
                child: Column(
                  children: [
                    Text(
                      label,
                      style: AppText.strong(tone.soft).copyWith(
                        fontSize: small.clamp(size * 0.064, size * 0.1),
                      ),
                    ),
                    Text(
                      '${m > 0 ? m : s}',
                      style: AppText.digits(size * 0.48).copyWith(height: 1),
                    ),
                    Text.rich(
                      TextSpan(
                        text: m > 0 ? 'min' : 's',
                        children: [
                          if (m > 0)
                            TextSpan(
                              text: ' $s s',
                              style: TextStyle(color: tone.soft),
                            ),
                        ],
                      ),
                      style: AppText.digits(size * 0.1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.tone, this.left);

  final TimeTone tone;

  /// 1 = full, 0 = no time left.
  final double left;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.057;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height).deflate(w / 2);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(rect, Paint()..color = Palette.card);
    canvas.drawOval(rect, pen..color = tone.track);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * left.clamp(0.0, 1.0),
      false,
      pen..color = tone.accent,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.left != left || old.tone != tone;
}
