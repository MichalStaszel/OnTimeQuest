import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../notifications/session_notifications.dart';
import '../theme/palette.dart';
import '../theme/time_tone.dart';
import 'ui.dart';

/// Settings section: can the app ring when a block ends with the screen
/// off? Shows what is missing and sends a test alarm.
class AlertCheck extends StatefulWidget {
  const AlertCheck({super.key});

  @override
  State<AlertCheck> createState() => _AlertCheckState();
}

class _AlertCheckState extends State<AlertCheck> with WidgetsBindingObserver {
  Future<AlertStatus>? _status;
  bool _testSent = false;

  SessionNotifications? get _n => context.read<SessionNotifications?>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _status ??= _n?.status();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the system settings: check again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  void _refresh() => setState(() => _status = _n?.status());

  @override
  Widget build(BuildContext context) {
    final n = _n;
    if (n == null) return const SizedBox.shrink();
    return FutureBuilder<AlertStatus>(
      future: _status,
      builder: (context, snap) {
        final st = snap.data;
        if (st == null || !st.supported) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionLabel('Alarmy przy zgaszonym ekranie'),
            _line('Powiadomienia', st.notifications),
            _line('Dokładne alarmy', st.exactAlarms),
            _line('Alarm na zablokowanym ekranie', st.fullScreen),
            if (st.lastError != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Ostatni błąd: ${st.lastError}',
                  style: AppText.caption(Palette.late),
                ),
              ),
            const SizedBox(height: 8),
            if (!st.ok) ...[
              AppButton(
                'Włącz uprawnienia',
                onPressed: () async {
                  await n.requestPermissions();
                  if (mounted) _refresh();
                },
              ),
              const SizedBox(height: 8),
            ],
            AppButton(
              _testSent
                  ? 'Wysłano. Zgaś ekran i czekaj 15 s'
                  : 'Test: alarm za 15 s',
              tone: ButtonTone.outline,
              onPressed: () async {
                await n.testAlert();
                if (mounted) setState(() => _testSent = true);
              },
            ),
            const SizedBox(height: 14),
          ],
        );
      },
    );
  }

  Widget _line(String label, bool ok) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        Icon(
          ok ? Icons.check_circle : Icons.error,
          size: 18,
          color: ok ? Palette.accent : Palette.late,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            ok ? '$label: włączone' : '$label: wyłączone',
            style: AppText.body(),
          ),
        ),
      ],
    ),
  );
}

/// On Today: says clearly when the start alarm cannot ring, with a button
/// to fix it. Nothing when all is well.
class AlarmBanner extends StatefulWidget {
  const AlarmBanner({super.key});

  @override
  State<AlarmBanner> createState() => _AlarmBannerState();
}

class _AlarmBannerState extends State<AlarmBanner> with WidgetsBindingObserver {
  AlertStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // Back from the system settings: check again.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final st = await context.read<SessionNotifications?>()?.status();
    if (mounted && st != null) setState(() => _status = st);
  }

  @override
  Widget build(BuildContext context) {
    final st = _status;
    if (st == null || st.ok) return const SizedBox.shrink();
    return AlarmBannerCard(
      status: st,
      onFix: () async {
        await context.read<SessionNotifications?>()?.requestPermissions();
        await _refresh();
      },
    );
  }
}

/// The look of [AlarmBanner] for a given [status].
class AlarmBannerCard extends StatelessWidget {
  const AlarmBannerCard({super.key, required this.status, required this.onFix});

  final AlertStatus status;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final (title, text) = !status.notifications
        ? (
            'Alarm nie zadzwoni',
            'Powiadomienia są wyłączone, więc nie mam jak cię obudzić.',
          )
        : !status.exactAlarms
        ? (
            'Alarm może się spóźnić',
            'Włącz dokładne alarmy, żeby zadzwonił co do minuty.',
          )
        : (
            'Alarm nie pokaże się na blokadzie',
            'Zadzwoni, ale bez dużego ekranu. Możesz to włączyć.',
          );
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.m),
      child: AppCard(
        color: TimeTone.over.track,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.alarm_off, color: Palette.late, size: 22),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: AppText.strong())),
              ],
            ),
            const SizedBox(height: 4),
            Text(text, style: AppText.label(Palette.text)),
            const SizedBox(height: 10),
            AppButton('Włącz w ustawieniach', onPressed: onFix),
          ],
        ),
      ),
    );
  }
}
