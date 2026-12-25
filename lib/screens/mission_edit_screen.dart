import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../art/block_icon.dart';
import '../logic/format.dart';
import '../logic/planner.dart';
import '../logic/recurrence.dart';
import '../logic/start_alarms.dart';
import '../models/block.dart';
import '../models/mission.dart';
import '../notifications/session_notifications.dart';
import '../state/app_state.dart';
import '../theme/palette.dart';
import '../widgets/dialogs.dart';
import '../widgets/ui.dart';
import 'blocks_screen.dart';

/// Screen 03: a mission planned backwards from the arrival time.
class MissionEditScreen extends StatefulWidget {
  const MissionEditScreen({super.key, this.mission});

  final Mission? mission;

  static Future<void> open(BuildContext context, {Mission? mission}) =>
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MissionEditScreen(mission: mission)),
      );

  @override
  State<MissionEditScreen> createState() => _MissionEditScreenState();
}

class _MissionEditScreenState extends State<MissionEditScreen> {
  late Mission _m = widget.mission ?? context.read<AppState>().draftMission();
  late final _title = TextEditingController(text: _m.title);

  bool get _isNew => widget.mission == null;

  /// The series this mission is one day of, if it repeats.
  late final Mission? _series = context.read<AppState>().seriesOf(_m);

  late Set<int> _days = {...?_series?.repeatDays};
  late bool _pickDays =
      _days.isNotEmpty && repeatLabel(_days) != repeatLabel(workdays);

  bool get _repeats => _days.isNotEmpty || _pickDays;

  /// The first day a new series happens: today if its start is still
  /// ahead, else the next matching weekday.
  DateTime _firstDay(DateTime now) {
    final today = dateOnly(now);
    final from = _m.copyWith(day: today).startAt.isAfter(now)
        ? today
        : addDays(today, 1);
    for (var i = 0; i < 7; i++) {
      final d = addDays(from, i);
      if (_days.isEmpty || _days.contains(d.weekday)) return d;
    }
    return from;
  }

  /// The mission as shown and saved, on a concrete day.
  Mission _onDay(DateTime now) =>
      _repeats && _series == null ? _m.copyWith(day: _firstDay(now)) : _m;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _update(Mission m) => setState(() => _m = m);

  Future<void> _save() async {
    final app = context.read<AppState>();
    final notifications = context.read<SessionNotifications?>();
    final title = _title.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Podaj cel misji, np. Dentysta')),
      );
      return;
    }
    if (_m.steps.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Dodaj przynajmniej jeden blok')),
      );
      return;
    }
    if (_repeats && _days.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Wybierz przynajmniej jeden dzień')),
      );
      return;
    }
    final m = _onDay(app.now()).copyWith(title: title);
    final series = _series;
    if (series == null) {
      app.saveMission(m.copyWith(repeatDays: _days));
    } else if (!setEquals(_days, series.repeatDays)) {
      app.saveSeries(m, _days); // other weekdays only make sense for all
    } else {
      final scope = await askSeriesScope(
        context,
        question: 'Co zmienić?',
        one: 'Tylko tę (${dayLabel(m.day, app.now())})',
        all: 'Wszystkie',
      );
      if (scope == null) return;
      scope == SeriesScope.one ? app.saveMission(m) : app.saveSeries(m, _days);
    }
    // Without the permissions the start alarm would stay silent.
    unawaited(notifications?.askPermissionsOnce());
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete(AppState app) async {
    if (_series == null) {
      if (!await confirm(context, 'Usunąć misję „${_m.title}”?', yes: 'Usuń')) {
        return;
      }
      app.deleteMission(_m.id);
    } else {
      final scope = await askSeriesScope(
        context,
        question: 'Co usunąć?',
        one: 'Tylko tę (${dayLabel(_m.day, app.now())})',
        all: 'Wszystkie',
      );
      if (scope == null) return;
      scope == SeriesScope.one
          ? app.deleteMission(_m.id)
          : app.deleteSeries(_m);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final now = app.now();
    final schedule = planBackwards(
      arriveAt: _onDay(now).arriveAt,
      steps: _m.steps,
    );
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final startPassed = schedule.startAt.isBefore(now);

    return Scaffold(
      appBar: AppBar(
        leadingWidth: 90,
        leading: TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('Anuluj', style: AppText.body(Palette.muted)),
        ),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Usuń misję',
              icon: const Icon(Icons.delete_outline, color: Palette.muted),
              onPressed: () => _delete(app),
            ),
          TextButton(onPressed: _save, child: const Text('Zapisz')),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ReorderableListView.builder(
          padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, Gap.xl),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          buildDefaultDragHandles: false,
          itemCount: schedule.steps.length,
          onReorderItem: (o, n) {
            final steps = List.of(_m.steps);
            steps.insert(n, steps.removeAt(o));
            _update(_m.copyWith(steps: steps));
          },
          proxyDecorator: (child, _, _) =>
              Material(color: Colors.transparent, child: child),
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_isNew ? 'Nowa misja' : 'Misja', style: AppText.title()),
              const SizedBox(height: 12),
              TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                style: AppText.strong(),
                decoration: const InputDecoration(
                  labelText: 'Cel',
                  hintText: 'np. Dentysta, Praca, Siłownia',
                ),
              ),
              const SizedBox(height: 10),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: _Field(
                        label: 'Muszę być',
                        value: Text(
                          hhmm(_m.arriveAt),
                          style: AppText.numberL(Palette.accent),
                        ),
                        onTap: () async {
                          final t = await showTimePicker(
                            context: context,
                            initialTime: TimeOfDay(
                              hour: _m.arriveHour,
                              minute: _m.arriveMinute,
                            ),
                            helpText: 'MUSZĘ BYĆ O',
                            builder: (ctx, child) => MediaQuery(
                              data: MediaQuery.of(ctx)
                                  .copyWith(alwaysUse24HourFormat: true),
                              child: child!,
                            ),
                          );
                          if (t != null) {
                            _update(
                              _m.copyWith(
                                arriveHour: t.hour,
                                arriveMinute: t.minute,
                              ),
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    if (_repeats)
                      Expanded(
                        child: _Field(
                          label: _series == null ? 'Pierwszy raz' : 'Ta misja',
                          value: Text(
                            dayLabel(_onDay(now).day, now),
                            style: AppText.strong(),
                          ),
                          onTap: null,
                        ),
                      )
                    else
                      Expanded(
                        child: _Field(
                          label: 'Kiedy',
                          value: Text(
                            dayLabel(_m.day, now),
                            style: AppText.strong(),
                          ),
                          onTap: () async {
                            final d = await showDatePicker(
                              context: context,
                              initialDate: _m.day.isBefore(today)
                                  ? today
                                  : _m.day,
                              firstDate: today,
                              lastDate: today.add(const Duration(days: 365)),
                            );
                            if (d != null) {
                              _update(
                                _m.copyWith(
                                  day: DateTime(d.year, d.month, d.day),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (!_repeats)
                Wrap(
                  spacing: 6,
                  children: [
                    ChoicePill(
                      'dziś',
                      selected: _sameDay(_m.day, today),
                      onTap: () => _update(_m.copyWith(day: today)),
                    ),
                    ChoicePill(
                      'jutro',
                      selected: _sameDay(_m.day, tomorrow),
                      onTap: () => _update(_m.copyWith(day: tomorrow)),
                    ),
                  ],
                ),
              const SectionLabel('Powtarzanie'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoicePill(
                    'jednorazowo',
                    selected: !_repeats,
                    onTap: () => setState(() {
                      _days = {};
                      _pickDays = false;
                    }),
                  ),
                  ChoicePill(
                    'dni robocze',
                    selected: _repeats && !_pickDays,
                    onTap: () => setState(() {
                      _days = {...workdays};
                      _pickDays = false;
                    }),
                  ),
                  ChoicePill(
                    'wybrane dni',
                    selected: _pickDays,
                    onTap: () => setState(() => _pickDays = true),
                  ),
                ],
              ),
              if (_pickDays) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var d = 1; d <= 7; d++) ...[
                      if (d > 1) const SizedBox(width: 4),
                      Expanded(
                        child: ChoicePill(
                          shortWeekdays[d - 1],
                          tight: true,
                          selected: _days.contains(d),
                          onTap: () => setState(
                            () => _days = _days.contains(d)
                                ? ({..._days}..remove(d))
                                : {..._days, d},
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
              SectionLabel(
                'Liczę od końca',
                trailing: TextButton(
                  onPressed: () => _pickSet(app),
                  child: Text(
                    'Użyj zestawu',
                    style: AppText.strong(Palette.accent),
                  ),
                ),
              ),
              if (_quickBlocks(app).isNotEmpty) ...[
                Text('Dodaj jednym dotknięciem', style: AppText.label()),
                const SizedBox(height: Gap.s),
                Wrap(
                  spacing: Gap.s,
                  runSpacing: Gap.s,
                  children: [
                    for (final b in _quickBlocks(app))
                      ChoicePill(
                        '${b.name} ${b.minutes} min',
                        icon: Icons.add,
                        onTap: () => _update(
                          _m.copyWith(steps: _withQuick(_m.steps, b, app)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: Gap.l),
              ],
              if (_m.steps.isEmpty)
                Text('Dodaj bloki albo użyj zestawu.', style: AppText.label())
              else
                _Node(
                  time: schedule.startAt,
                  icon: Icons.play_arrow,
                  label: startPassed ? 'Start (już minął)' : 'Start',
                  color: startPassed ? Palette.late : Palette.accent,
                ),
            ],
          ),
          itemBuilder: (context, i) {
            final s = schedule.steps[i];
            return _StepRow(
              key: ValueKey(s.step.id),
              index: i,
              step: s.step,
              start: s.start,
              suggestion: app.suggestionFor(s.step.blockId, s.step.minutes),
              onMinutes: (m) => _update(
                _m.copyWith(
                  steps: [
                    for (final x in _m.steps)
                      x.id == s.step.id ? x.copyWith(minutes: m) : x,
                  ],
                ),
              ),
              onRemove: () => _update(
                _m.copyWith(
                  steps: _m.steps.where((x) => x.id != s.step.id).toList(),
                ),
              ),
              onAcceptSuggestion: (m) {
                app.applySuggestion(s.step.blockId!, m);
                _update(
                  _m.copyWith(
                    steps: [
                      for (final x in _m.steps)
                        x.blockId == s.step.blockId
                            ? x.copyWith(minutes: m)
                            : x,
                    ],
                  ),
                );
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${s.step.name}: $m min. +15 punktów za uczciwy czas',
                    ),
                  ),
                );
              },
            );
          },
          footer: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_m.steps.isNotEmpty)
                _Node(
                  time: schedule.arriveAt,
                  icon: Icons.flag,
                  label: 'Cel',
                  color: Palette.accent,
                ),
              TextButton.icon(
                onPressed: () => _addBlock(app),
                icon: const Icon(Icons.add, color: Palette.accent),
                label: Text(
                  'dodaj blok',
                  style: AppText.strong(Palette.accent),
                ),
              ),
              const SizedBox(height: Gap.s),
              Text(
                [
                  'Całość ${durationLabel(schedule.totalMinutes)}.',
                  'Przypomnienie o ${hhmm(schedule.startAt.subtract(soonBefore))}.',
                  startPassed
                      ? 'Start już minął, więc alarm nie zadzwoni.'
                      : 'O ${hhmm(schedule.startAt)} zadzwoni alarm. Jeśli go nie usłyszysz, wróci po 2 i 5 min.',
                ].join(' '),
                style: AppText.label(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The blocks done most often that this mission does not have yet.
  List<Block> _quickBlocks(AppState app) {
    final used = {for (final x in _m.steps) x.blockId};
    final free = app.blocks.where((b) => !used.contains(b.id)).toList();
    final order = {for (final (i, b) in free.indexed) b.id: i};
    free.sort((a, b) {
      final c = app.sampleCount(b.id).compareTo(app.sampleCount(a.id));
      return c != 0 ? c : order[a.id]!.compareTo(order[b.id]!);
    });
    return free.take(4).toList();
  }

  Future<void> _pickSet(AppState app) async {
    _closeKeyboard();
    final set = await showModalBottomSheet<BlockSet>(
      context: context,
      builder: (ctx) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, Gap.xl),
        children: [
          Text('Użyj zestawu', style: AppText.heading()),
          Text('Zastąpi bloki tej misji.', style: AppText.label()),
          const SizedBox(height: 10),
          for (final s in app.sets) ...[
            AppCard(
              onTap: () => Navigator.pop(ctx, s),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(s.name, style: AppText.strong()),
                        Text(
                          app
                              .blocksOf(s)
                              .map((b) => '${b.name} ${b.minutes}')
                              .join(' · '),
                          style: AppText.label(),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    durationLabel(
                      app.blocksOf(s).fold(0, (a, b) => a + b.minutes),
                    ),
                    style: AppText.numberM(Palette.accent),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
          ],
          if (app.sets.isEmpty) Text('Brak zestawów.', style: AppText.label()),
        ],
      ),
    );
    if (set != null) {
      _update(_m.copyWith(steps: app.stepsFromSet(set), setName: set.name));
    }
  }

  Future<void> _addBlock(AppState app) async {
    _closeKeyboard();
    final b = await pickBlock(context);
    if (b != null) {
      _update(
        _m.copyWith(
          steps: [..._m.steps, PlanStep.fromBlock(b, app.newId('p'))],
        ),
      );
    }
  }
}

/// Otherwise the focused title pulls the list back up after a dialog.
void _closeKeyboard() => FocusManager.instance.primaryFocus?.unfocus();

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.value, required this.onTap});

  final String label;
  final Widget value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: AppText.caption()),
          value,
        ],
      ),
    );
  }
}

/// [b] goes to the end, but before a closing trip ("Dojazd"): you do not
/// shower after the bus.
List<PlanStep> _withQuick(List<PlanStep> steps, Block b, AppState app) {
  final at = steps.isNotEmpty && steps.last.icon == 'bus' && b.icon != 'bus'
      ? steps.length - 1
      : steps.length;
  return List.of(steps)..insert(at, PlanStep.fromBlock(b, app.newId('p')));
}

const _timeWidth = 56.0;
const _railWidth = 44.0;

/// Start or goal on the time line.
class _Node extends StatelessWidget {
  const _Node({
    required this.time,
    required this.icon,
    required this.label,
    required this.color,
  });

  final DateTime time;
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: _timeWidth,
        child: BigTime(hhmm(time), style: AppText.numberM(color)),
      ),
      SizedBox(
        width: _railWidth,
        child: Center(
          child: CircleAvatar(
            radius: 16,
            backgroundColor: color,
            child: Icon(icon, size: 20, color: Palette.onAccent),
          ),
        ),
      ),
      const SizedBox(width: Gap.xs),
      Expanded(child: Text(label, style: AppText.heading(color))),
    ],
  );
}

/// One block on the time line; a longer block is taller.
class _StepRow extends StatelessWidget {
  const _StepRow({
    super.key,
    required this.index,
    required this.step,
    required this.start,
    required this.suggestion,
    required this.onMinutes,
    required this.onRemove,
    required this.onAcceptSuggestion,
  });

  final int index;
  final PlanStep step;
  final DateTime start;
  final int? suggestion;
  final ValueChanged<int> onMinutes;
  final VoidCallback onRemove;
  final ValueChanged<int> onAcceptSuggestion;

  @override
  Widget build(BuildContext context) {
    return Dismissible(
      key: ValueKey('d-${step.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        decoration: BoxDecoration(
          color: Palette.late,
          borderRadius: BorderRadius.circular(Radii.m),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Gap.l),
        child: const Icon(Icons.delete_outline, color: Palette.onAccent),
      ),
      onDismissed: (_) => onRemove(),
      child: Stack(
        children: [
          Positioned(
            left: _timeWidth + _railWidth / 2 - 3,
            top: 0,
            bottom: 0,
            width: 6,
            child: ColoredBox(color: blockColor(step.icon)),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: 60 + step.minutes.clamp(0, 60) * 0.9,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: _timeWidth,
                  // The first block starts at "Start", right above.
                  child: index == 0
                      ? null
                      : BigTime(
                          hhmm(start),
                          style: AppText.numberS(Palette.muted),
                        ),
                ),
                SizedBox(
                  width: _railWidth,
                  child: Center(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Palette.page,
                        borderRadius: BorderRadius.circular(Radii.s),
                      ),
                      child: BlockIcon(step.icon, size: 36),
                    ),
                  ),
                ),
                const SizedBox(width: Gap.xs),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                    child: AppCard(
                      padding: const EdgeInsets.only(left: Gap.m),
                      onTap: () async {
                        _closeKeyboard();
                        final m = await askMinutes(
                          context,
                          title: step.name,
                          initial: step.minutes,
                        );
                        if (m != null) onMinutes(m);
                      },
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const SizedBox(height: Gap.xs),
                                Text(step.name, style: AppText.strong()),
                                Text(
                                  '${step.minutes} min',
                                  style: AppText.label(),
                                ),
                                if (suggestion != null)
                                  TextButton(
                                    onPressed: () =>
                                        onAcceptSuggestion(suggestion!),
                                    style: TextButton.styleFrom(
                                      padding: EdgeInsets.zero,
                                      minimumSize: const Size(minTap, minTap),
                                      alignment: Alignment.centerLeft,
                                    ),
                                    child: Text(
                                      'zwykle $suggestion min, ustaw',
                                      style: AppText.label(Palette.accent),
                                    ),
                                  )
                                else
                                  const SizedBox(height: Gap.xs),
                              ],
                            ),
                          ),
                          ReorderableDragStartListener(
                            index: index,
                            child: const SizedBox.square(
                              dimension: minTap,
                              child: Icon(
                                Icons.drag_indicator,
                                color: Palette.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Bottom sheet listing the block library, with "Nowy blok" at the end.
Future<Block?> pickBlock(BuildContext context) async {
  final app = context.read<AppState>();
  final picked = await showModalBottomSheet<Object>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.6,
      builder: (ctx, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(Gap.screen, 0, Gap.screen, Gap.xl),
        children: [
          Text('Dodaj blok', style: AppText.heading()),
          const SizedBox(height: 10),
          for (final b in app.blocks) ...[
            BlockTile(block: b, onTap: () => Navigator.pop(ctx, b)),
            const SizedBox(height: 6),
          ],
          TextButton.icon(
            onPressed: () => Navigator.pop(ctx, 'new'),
            icon: const Icon(Icons.add),
            label: const Text('Nowy blok'),
          ),
        ],
      ),
    ),
  );
  if (picked is Block) return picked;
  if (picked == 'new' && context.mounted) return showBlockEditor(context);
  return null;
}
