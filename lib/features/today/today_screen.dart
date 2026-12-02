import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/time.dart';
import '../../data/db/daos/meals_dao.dart';
import '../../data/db/daos/routines_dao.dart';
import '../../data/db/enums.dart';
import '../../data/providers.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    return today.when(
      data: (date) => _TodayBody(date: date),
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Center(child: Text('Hata: $e')),
    );
  }
}

class _TodayBody extends ConsumerWidget {
  const _TodayBody({required this.date});

  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totals = ref.watch(dayTotalsProvider(date));
    final routines = ref.watch(routineStatusProvider(date));
    final text = Theme.of(context).textTheme;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTestMeal(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Test öğünü'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(date, style: text.headlineSmall),
          const SizedBox(height: 16),
          totals.when(
            data: (t) => _TotalsCard(t),
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Hata: $e'),
          ),
          const SizedBox(height: 24),
          Text('Rutinler', style: text.titleMedium),
          const SizedBox(height: 8),
          routines.when(
            data: (list) => Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final r in list) _RoutineChip(status: r, date: date),
              ],
            ),
            loading: () => const LinearProgressIndicator(),
            error: (e, _) => Text('Hata: $e'),
          ),
        ],
      ),
    );
  }

  Future<void> _addTestMeal(BuildContext context, WidgetRef ref) async {
    await ref.read(dbProvider).mealsDao.logMeal(
      eatenAt: DateTime.now(),
      tzOffsetMin: currentTzOffsetMin(),
      label: 'Test',
      items: const [
        MealItemInput(
          name: 'Yumurta',
          servings: 2,
          kcal: 78,
          protein: 6.3,
          carbs: 0.6,
          fat: 5.3,
        ),
        MealItemInput(
          name: 'Tam buğday ekmeği (dilim)',
          servings: 2,
          kcal: 70,
          protein: 3.5,
          carbs: 12,
          fat: 1,
        ),
      ],
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Test öğünü eklendi')),
      );
    }
  }
}

class _TotalsCard extends StatelessWidget {
  const _TotalsCard(this.t);

  final DayTotals t;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget cell(String label, double v, String unit) => Column(
          children: [
            Text(v.toStringAsFixed(0), style: text.headlineMedium),
            Text('$label ($unit)', style: text.labelMedium),
          ],
        );

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            cell('Kalori', t.kcal, 'kcal'),
            cell('Protein', t.protein, 'g'),
            cell('Karb', t.carbs, 'g'),
            cell('Yağ', t.fat, 'g'),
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
          '${s.name} ${s.done.toStringAsFixed(0)}/'
          '${s.target.toStringAsFixed(0)} ${s.unit}',
        ),
        onPressed: add,
      ),
    );
  }
}
