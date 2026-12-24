import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../audio/sound_settings.dart';
import '../models/companion.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import 'alert_check.dart';
import 'ui.dart';

/// Bottom sheet: beeps on/off and which narrator (or none).
Future<void> showSoundSheet(BuildContext context) => _show(context, false);

/// The same sheet with the look settings on top: companion and minimal
/// mode.
Future<void> showSettingsSheet(BuildContext context) => _show(context, true);

Future<void> _show(BuildContext context, bool full) => showModalBottomSheet(
  context: context,
  backgroundColor: Palette.page,
  isScrollControlled: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.l)),
  ),
  builder: (_) => DraggableScrollableSheet(
    expand: false,
    initialChildSize: full ? 0.85 : 0.7,
    maxChildSize: 0.95,
    builder: (_, scroll) => SoundSheet(full: full, scroll: scroll),
  ),
);

class SoundSheet extends StatelessWidget {
  const SoundSheet({super.key, this.full = false, this.scroll});

  /// Also show the companion and minimal mode settings.
  final bool full;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.soundSettings;
    return SafeArea(
      child: ListView(
        controller: scroll,
        padding: const EdgeInsets.all(Gap.screen),
        children: [
          if (full) ...[
            Text('Ustawienia', style: AppText.heading()),
            const SizedBox(height: 4),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: app.minimal,
              title: Text('Tryb minimalny', style: AppText.body()),
              subtitle: Text(
                'Same bloki i odliczanie, bez towarzysza, sklepu i punktów.',
                style: AppText.label(),
              ),
              onChanged: app.setMinimal,
            ),
            if (!app.minimal) ...[
              const SectionLabel('Towarzysz'),
              for (final sp in allSpecies)
                _Choice(
                  title: sp.id == 'car' ? 'Kaszlak (auto)' : sp.name,
                  text: sp.pickText,
                  selected: app.species.id == sp.id,
                  onTap: () => app.setSpecies(sp.id),
                ),
            ],
            const SizedBox(height: 14),
            const AlertCheck(),
          ],
          Text('Dźwięki', style: AppText.heading()),
          const SizedBox(height: 4),
          Text(
            'Krótkie sygnały i lektor podpowiadają, ile zostało, '
            'żeby nie trzeba było patrzeć na ekran.',
            style: AppText.label(),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: s.beeps,
            title: Text('Sygnały dźwiękowe', style: AppText.body()),
            subtitle: Text(
              'start etapu, 2 min do końca, koniec, Gotowe',
              style: AppText.label(),
            ),
            onChanged: (v) => app.setSoundSettings(s.copyWith(beeps: v)),
          ),
          const SizedBox(height: 4),
          const SectionLabel('Lektor'),
          for (final n in Narrator.values)
            _Choice(
              title: n.label,
              text: n.blurb,
              selected: s.narrator == n,
              onTap: () => app.setSoundSettings(s.copyWith(narrator: n)),
            ),
          const SizedBox(height: 10),
          AppButton(
            'Posłuchaj',
            tone: ButtonTone.outline,
            onPressed: s.silent ? null : () => app.sound.preview(s),
          ),
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.title,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: selected ? Palette.soft : Palette.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.s),
          side: BorderSide(color: selected ? Palette.accent : Palette.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(Radii.s),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: selected ? Palette.accent : Palette.muted,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppText.strong()),
                      Text(text, style: AppText.label()),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
