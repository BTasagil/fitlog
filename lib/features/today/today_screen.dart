import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../core/time.dart';
import '../../data/db/daos/meals_dao.dart';
import '../../data/db/daos/routines_dao.dart';
import '../../data/db/daos/settings_dao.dart';
import '../../data/db/enums.dart';
import '../../data/providers.dart';
import '../../domain/fasting.dart';
import '../nutrition/meal_editor_screen.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ref.watch(todayProvider).when(
          data: (date) => _TodayBody(date: date),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Hata: $e')),
        );
  }
}

double? _target(WidgetRef ref, String key) {
  final v = ref.watch(settingProvider(key)).value;
  return v == null ? null : parseNum(v);
}

class _TodayBody extends ConsumerWidget {
  const _TodayBody({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(dayTotalsProvider(date)).value;
    final routines = ref.watch(routineStatusProvider(date)).value ?? const [];
    final complete = ref.watch(dayCompleteProvider(date)).value ?? false;
    final eatTimes = ref.watch(eatTimesProvider).value ?? const <DateTime>[];
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final text = Theme.of(context).textTheme;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Öğün ekle'),
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const MealEditorScreen()),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          Text(prettyDate(date), style: text.headlineSmall),
          const SizedBox(height: 12),
          if (totals != null)
            _TotalsCard(
              t: totals,
              kcalTarget: _target(ref, SettingKeys.targetKcal),
              proteinTarget: _target(ref, SettingKeys.targetProtein),
            ),
          _FastingCard(eatTimes: eatTimes, now: now, date: date),
          const SizedBox(height: 16),
          Text('Rutinler', style: text.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in routines) _RoutineChip(status: r, date: date),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Gün tamamlandı'),
            subtitle: const Text(
              'Bugünkü tüm yediklerini girdiysen işaretle. '
              'Analizlerde sadece tamamlanan günler ortalamaya girer.',
            ),
            value: complete,
            onChanged: (v) =>
                ref.read(dbProvider).settingsDao.setDayComplete(date, v),
          ),
        ],
      ),
    );
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard({
    required this.t,
    required this.kcalTarget,
    required this.proteinTarget,
  });

  final DayTotals t;
  final double? kcalTarget;
  final double? proteinTarget;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    Widget bar(String label, double v, double? target, String unit) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                target == null
                    ? '$label: ${fmtNum(v)} $unit'
                    : '$label: ${fmtNum(v)} / ${fmtNum(target)} $unit',
                style: text.titleMedium,
              ),
              if (target != null && target > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: LinearProgressIndicator(
                    value: (v / target).clamp(0.0, 1.0),
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            bar('Kalori', t.kcal, kcalTarget, 'kcal'),
            bar('Protein', t.protein, proteinTarget, 'g'),
            Text(
              'Karb ${fmtNum(t.carbs)} g · Yağ ${fmtNum(t.fat)} g',
              style: text.bodyMedium,
            ),
            if (kcalTarget == null || proteinTarget == null)
              Text(
                'Hedefleri Ayarlar sekmesinden girebilirsin.',
                style: text.bodySmall,
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _FastingCard extends StatelessWidget {
  const _FastingCard({
    required this.eatTimes,
    required this.now,
    required this.date,
  });

  final List<DateTime> eatTimes;
  final DateTime now;
  final String date;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final tz = currentTzOffsetMin();
    final s = summarizeFasting(eatTimes, now);
    final window = eatingWindow(
      eatTimes.where((t) => logicalDate(t, tz) == date).toList(),
    );

    final lines = <String>[
      if (s.lastEat == null)
        'Son günlerde kalorili kayıt yok.'
      else
        'Son yemek ${hhmm(s.lastEat!, tz)}',
      if (s.longestRecent != null)
        'Son uzun açlık: ${fmtDuration(s.longestRecent!.duration)} '
            '(${hhmm(s.longestRecent!.start, tz)} → '
            '${hhmm(s.longestRecent!.end, tz)})',
      if (window != null)
        'Bugünkü yeme penceresi: ${hhmm(window.start, tz)}–'
            '${hhmm(window.end, tz)} (${fmtDuration(window.duration)})',
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.timer_outlined),
                const SizedBox(width: 8),
                Text(
                  s.currentFast == null
                      ? 'Açlık'
                      : 'Açlık: ${fmtDuration(s.currentFast!)}',
                  style: text.titleLarge,
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final l in lines) Text(l, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _RoutineChip extends ConsumerWidget {
  const _RoutineChip({required this.status, required this.date});

  final RoutineStatus status;
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dao = ref.read(dbProvider).routinesDao;
    final s = status;

    Future<void> add() =>
        dao.tap(s.id, at: DateTime.now(), tzOffsetMin: currentTzOffsetMin());
    Future<void> undo() => dao.undoLast(s.id, date);

    if (s.kind == RoutineKind.check) {
      return FilterChip(
        label: Text('${s.name} · ${s.unit}'),
        selected: s.done > 0,
        onSelected: (_) => s.done > 0 ? undo() : add(),
      );
    }

    // Counter: dokun = +1, uzun bas = geri al.
    return GestureDetector(
      onLongPress: undo,
      child: ActionChip(
        avatar: Icon(s.isDone ? Icons.check_circle : Icons.water_drop),
        label: Text(
          '${s.name} ${fmtNum(s.done)}/${fmtNum(s.target)} ${s.unit}',
        ),
        onPressed: add,
      ),
    );
  }
}
