import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../art/companion_art.dart';
import '../models/companion.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/ui.dart';

/// Screen 01: name, then pick a companion (Tiko or the car), or none at
/// all for minimal mode. The fox is shown as "wkrótce".
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _name = TextEditingController();
  int _step = 0;

  /// 'tiko', 'car' or 'minimal' (no companion).
  String _pick = 'tiko';

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: _step == 0 ? _nameStep() : _companionStep(),
        ),
      ),
    );
  }

  Widget _nameStep() {
    return _Step(
      body: [
        Text('Krok 1 z 2', style: AppText.label()),
        const SizedBox(height: 6),
        Text('Cześć! Jak masz na imię?', style: AppText.title()),
        const SizedBox(height: 8),
        Text(
          'OnTime Quest liczy plan od godziny, na którą musisz gdzieś być, '
          'a twój towarzysz rośnie za każde dotarcie na czas.',
          style: AppText.body(Palette.muted),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _name,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          style: AppText.body(),
          decoration: const InputDecoration(labelText: 'Imię'),
          onSubmitted: (_) => setState(() => _step = 1),
        ),
      ],
      actions: [
        AppButton(
          'Dalej',
          big: true,
          onPressed: () => setState(() => _step = 1),
        ),
      ],
    );
  }

  Widget _companionStep() {
    return _Step(
      body: [
        Text('Krok 2 z 2', style: AppText.label()),
        const SizedBox(height: 6),
        Text('Kto będzie pilnował czasu razem z tobą?', style: AppText.title()),
        const SizedBox(height: 8),
        Text(
          'Rośnie i zmienia się, gdy docierasz na czas. Nigdy nie choruje i nie znika.',
          style: AppText.body(Palette.muted),
        ),
        const SizedBox(height: 18),
        _Pick(
          selected: _pick == 'tiko',
          onTap: () => setState(() => _pick = 'tiko'),
          picture: const CompanionPicture(CompanionLook()),
          name: 'Tiko',
          text: tikoSpecies.pickText,
        ),
        const SizedBox(height: 10),
        _Pick(
          selected: _pick == 'car',
          onTap: () => setState(() => _pick = 'car'),
          picture: const CompanionPicture(
            CompanionLook(species: 'car', stage: 0),
          ),
          name: 'Garaż',
          text: carSpecies.pickText,
        ),
        const SizedBox(height: 10),
        const _Pick(
          picture: Icon(Icons.pets, size: 32, color: Palette.apricot),
          name: 'Rudi',
          text: 'Lisek, którego karmisz i ubierasz.',
          soon: true,
        ),
        const SizedBox(height: 10),
        _Pick(
          selected: _pick == 'minimal',
          onTap: () => setState(() => _pick = 'minimal'),
          picture: const Icon(
            Icons.timer_outlined,
            size: 32,
            color: Palette.accent,
          ),
          name: 'Bez towarzysza',
          text: 'Tryb minimalny: same bloki i odliczanie. Zmienisz w ustawieniach.',
        ),
      ],
      actions: [
        AppButton(
          big: true,
          switch (_pick) {
            'car' => 'Wybieram Kaszlaka',
            'minimal' => 'Zaczynamy',
            _ => 'Wybieram Tiko',
          },
          onPressed: () => context.read<AppState>().completeOnboarding(
            name: _name.text,
            companionId: _pick == 'minimal' ? 'tiko' : _pick,
            minimal: _pick == 'minimal',
          ),
        ),
        TextButton(
          onPressed: () => setState(() => _step = 0),
          child: const Text('Wstecz'),
        ),
      ],
    );
  }
}

/// Text and choices scroll; the buttons stay at the bottom.
class _Step extends StatelessWidget {
  const _Step({required this.body, required this.actions});

  final List<Widget> body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: ListView(children: body)),
      const SizedBox(height: Gap.m),
      ...actions,
    ],
  );
}

class _Pick extends StatelessWidget {
  const _Pick({
    required this.picture,
    required this.name,
    required this.text,
    this.selected = false,
    this.soon = false,
    this.onTap,
  });

  final VoidCallback? onTap;

  final Widget picture;
  final String name;
  final String text;
  final bool selected;
  final bool soon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: selected,
      child: AppCard(
        onTap: soon ? null : onTap,
        color: soon ? Palette.bar : Palette.card,
        borderColor: selected ? Palette.accent : null,
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            Container(
              width: 64,
              height: 64,
              padding: const EdgeInsets.all(Gap.xs),
              decoration: BoxDecoration(
                color: Palette.page,
                borderRadius: BorderRadius.circular(Radii.s),
              ),
              child: Center(child: picture),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(child: Text(name, style: AppText.strong())),
                      if (soon) ...[
                        const SizedBox(width: 8),
                        const Pill(text: 'wkrótce'),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(text, style: AppText.label()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A still companion that fills its box.
class CompanionPicture extends StatelessWidget {
  const CompanionPicture(this.look, {super.key});

  final CompanionLook look;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.infinite,
    painter: CompanionPainter(look, mood: CompanionMood.happy),
  );
}
