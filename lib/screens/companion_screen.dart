import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../art/block_icon.dart';
import '../art/companion_art.dart';
import '../models/companion.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/ui.dart';
import 'today_screen.dart';

/// Screen 07: the companion's room, feeding, evolution path and shop.
class CompanionScreen extends StatelessWidget {
  const CompanionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final c = app.companion;
    final stage = app.stage;
    final sp = app.species;
    final next = nextUnlock(sp, app.onTimeCount);
    final apples = c.food['apple'] ?? 0, cookies = c.food['cookie'] ?? 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.screen, Gap.m, Gap.screen, Gap.xl),
      children: [
        ScreenTitle(
          sp.stages[stage].name == sp.name
              ? sp.name
              : '${sp.name} · ${sp.stages[stage].name}',
          over: 'Etap ${stage + 1} z ${sp.stages.length}',
          trailing: Pill(text: '${pts(c.coins)} pkt'),
        ),
        const SizedBox(height: 12),
        const CompanionRoom(),
        if (next != null) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Następna nagroda: ${next.name}',
                  style: AppText.label(),
                ),
              ),
              Text(
                '${app.onTimeCount} / ${next.needed} na czas',
                style: AppText.label(),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ProgressBar(app.unlockProgress, color: Palette.lilac),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Meter(
                label: 'Najedzony',
                value: app.fullness,
                color: Palette.apricot,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Meter(
                label: 'Humor',
                value: app.mood,
                color: Palette.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
          child: Row(
            children: [
              const ItemIcon('apple', size: 20),
              Text(' $apples', style: AppText.numberM()),
              const SizedBox(width: 12),
              const ItemIcon('cookie', size: 20),
              Text(' $cookies', style: AppText.numberM()),
              const Spacer(),
              TextButton(
                onPressed: apples + cookies == 0 ? null : () => app.feed(),
                child: Text(
                  'Nakarm',
                  style: AppText.strong(
                    apples + cookies == 0 ? Palette.muted : Palette.accent,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (apples + cookies == 0)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Jedzenie dostajesz za etapy skończone w czasie i za dotarcie na czas.',
              style: AppText.label(),
            ),
          ),
        const SectionLabel('Ewolucja'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < stages.length; i++) ...[
              if (i > 0) const SizedBox(width: Gap.s),
              Expanded(
                child: _EvoSlot(index: i, current: stage, species: sp),
              ),
            ],
          ],
        ),
        const SectionLabel('Nagrody za punktualność'),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < perks.length; i++) ...[
              if (i > 0) const SizedBox(width: Gap.s),
              Expanded(
                child: _PerkSlot(
                  index: i,
                  species: sp,
                  unlocked: app.onTimeCount >= perks[i].onTimeNeeded,
                ),
              ),
            ],
          ],
        ),
        SectionLabel(
          'Sklep',
          trailing: Text('punkty: ${pts(c.coins)}', style: AppText.label()),
        ),
        Row(
          children: [
            for (var i = 0; i < shopItems.length; i++) ...[
              if (i > 0) const SizedBox(width: Gap.s),
              Expanded(child: _ShopTile(item: shopItems[i])),
            ],
          ],
        ),
        if (c.owned.contains('hat'))
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: c.wearingHat,
              onChanged: (_) => app.toggleHat(),
              title: Text(
                '${sp.name} nosi czapkę',
                style: AppText.label(Palette.text),
              ),
            ),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => app.setSpecies(sp.id == 'car' ? 'tiko' : 'car'),
          icon: Icon(
            sp.id == 'car'
                ? Icons.pets_outlined
                : Icons.directions_car_outlined,
            size: 18,
          ),
          label: Text(
            sp.id == 'car'
                ? 'Zamień na Tiko (postęp zostaje)'
                : 'Zamień na auto Kaszlak (postęp zostaje)',
            style: AppText.label(Palette.text),
          ),
        ),
      ],
    );
  }
}

/// A square with a picture and a short name under it.
class _Slot extends StatelessWidget {
  const _Slot({
    required this.child,
    required this.label,
    this.marked = false,
    this.dim = false,
  });

  final Widget child;
  final String label;
  final bool marked;
  final bool dim;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      AspectRatio(
        aspectRatio: 1,
        child: Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: dim ? Palette.bar : Palette.card,
            borderRadius: BorderRadius.circular(Radii.s),
            border: Border.all(
              color: marked ? Palette.accent : Palette.line,
              width: marked ? 2 : 1,
            ),
          ),
          child: child,
        ),
      ),
      const SizedBox(height: Gap.xs),
      // A long single word shrinks instead of breaking in the middle.
      if (label.contains(' '))
        Text(label, style: AppText.caption(), textAlign: TextAlign.center)
      else
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(label, style: AppText.caption()),
        ),
    ],
  );
}

/// One perk: how it looks when unlocked, a flat shape when not.
class _PerkSlot extends StatelessWidget {
  const _PerkSlot({
    required this.index,
    required this.species,
    required this.unlocked,
  });

  final int index;
  final Species species;
  final bool unlocked;

  @override
  Widget build(BuildContext context) {
    final perk = perks[index];
    return _Slot(
      dim: !unlocked,
      label: unlocked
          ? species.perkNames[index]
          : '${perk.onTimeNeeded}× na czas',
      child: CustomPaint(
        size: Size.infinite,
        painter: CompanionPainter(
          CompanionLook(species: species.id, stage: 2, perks: {perk.id}),
          silhouette: !unlocked,
        ),
      ),
    );
  }
}

class _EvoSlot extends StatelessWidget {
  const _EvoSlot({
    required this.index,
    required this.current,
    required this.species,
  });

  final int index;
  final int current;
  final Species species;

  @override
  Widget build(BuildContext context) {
    final stages = species.stages;
    final s = stages[index];
    final unlocked = index <= current;
    return Tooltip(
      message: '${s.name}: ${s.description}',
      child: _Slot(
        marked: index == current,
        dim: !unlocked,
        label: unlocked
            ? s.name
            : (index == stages.length - 1 ? '?' : '${s.onTimeNeeded}×'),
        child: CustomPaint(
          size: Size.infinite,
          painter: CompanionPainter(
            CompanionLook(species: species.id, stage: index),
            silhouette: !unlocked,
          ),
        ),
      ),
    );
  }
}

class _ShopTile extends StatelessWidget {
  const _ShopTile({required this.item});

  final ShopItem item;

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final owned =
        item.kind != ItemKind.food && app.companion.owned.contains(item.id);
    final affordable = app.companion.coins >= item.price;
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
      onTap: owned
          ? null
          : () {
              final ok = app.buy(item);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    ok
                        ? (item.kind == ItemKind.food
                              ? 'Kupione: ${item.name} ×${item.amount}'
                              : 'Kupione: ${item.name}')
                        : 'Brakuje ${item.price - app.companion.coins} punktów',
                  ),
                ),
              );
            },
      child: Column(
        children: [
          ItemIcon(item.id, size: 28),
          const SizedBox(height: 3),
          Text(
            item.name,
            style: AppText.caption(),
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            owned
                ? 'masz'
                : (item.kind == ItemKind.food
                      ? '${item.price} · ×${item.amount}'
                      : '${item.price}'),
            style: AppText.numberS(
              owned
                  ? Palette.accent
                  : (affordable ? Palette.accent : Palette.muted),
            ),
          ),
        ],
      ),
    );
  }
}
