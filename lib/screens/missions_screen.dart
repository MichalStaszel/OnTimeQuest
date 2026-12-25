import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../logic/format.dart';
import '../logic/recurrence.dart';
import '../models/mission.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/ui.dart';
import 'blocks_screen.dart';
import 'mission_edit_screen.dart';
import 'today_screen.dart';

/// Plan tab: upcoming missions by day, plus the block and set library.
class MissionsScreen extends StatelessWidget {
  const MissionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final now = app.now();
    final missions = app.singleMissions;
    final series = app.series;
    String? lastDay;
    return ListView(
      padding: const EdgeInsets.fromLTRB(Gap.screen, Gap.m, Gap.screen, Gap.xl),
      children: [
        ScreenTitle(
          'Plan',
          trailing: FilledButton.icon(
            onPressed: () => MissionEditScreen.open(context),
            style: FilledButton.styleFrom(
              backgroundColor: Palette.accent,
              foregroundColor: Palette.onAccent,
              minimumSize: const Size(minTap, minTap),
              textStyle: AppText.strong(),
            ),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('Nowa misja'),
          ),
        ),
        if (missions.isEmpty && series.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              'Brak misji. Dodaj pierwszą: cel, godzina, na którą musisz być, i bloki, które cię tam doprowadzą.',
              style: AppText.body(Palette.muted),
            ),
          ),
        if (series.isNotEmpty) const SectionLabel('Powtarzalne'),
        for (final s in series) ...[
          _SeriesTile(series: s, next: app.nextOf(s)),
          const SizedBox(height: 8),
        ],
        for (final m in missions) ...[
          if (dayLabel(m.day, now) != lastDay)
            SectionLabel(lastDay = dayLabel(m.day, now)),
          MissionTile(
            mission: m,
            onTap: () => MissionEditScreen.open(context, mission: m),
          ),
          const SizedBox(height: 8),
        ],
        const SectionLabel('Biblioteka'),
        Row(
          children: [
            Expanded(
              child: _LibraryTile(
                title: 'Bloki',
                count: app.blocks.length,
                onTap: () => BlocksScreen.open(context),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _LibraryTile(
                title: 'Zestawy',
                count: app.sets.length,
                onTap: () => BlocksScreen.open(context, sets: true),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A repeating mission. Opens its next occurrence; saving asks whether to
/// change only that one or all.
class _SeriesTile extends StatelessWidget {
  const _SeriesTile({required this.series, required this.next});

  final Mission series;
  final Mission? next;

  @override
  Widget build(BuildContext context) {
    final now = context.read<AppState>().now();
    final next = this.next;
    return MissionTile(
      mission: next ?? series,
      details: [
        repeatLabel(series.repeatDays),
        'bądź o ${hhmm((next ?? series).arriveAt)}',
        if (next != null) 'następna ${dayLabel(next.day, now)}',
      ].join(' · '),
      onTap: () => MissionEditScreen.open(
        context,
        mission: next ?? occurrenceOn(series, series.day),
      ),
    );
  }
}

class _LibraryTile extends StatelessWidget {
  const _LibraryTile({
    required this.title,
    required this.count,
    required this.onTap,
  });

  final String title;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppText.strong())),
          Text('$count', style: AppText.numberM(Palette.muted)),
          const Icon(Icons.chevron_right, color: Palette.muted),
        ],
      ),
    );
  }
}
