import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../core/time.dart';
import '../../data/db/daos/meals_dao.dart';
import '../../data/providers.dart';
import '../../ui/dialogs.dart';
import 'food_library_screen.dart';
import 'meal_editor_screen.dart';
import 'templates_screen.dart';

class NutritionScreen extends ConsumerStatefulWidget {
  const NutritionScreen({super.key});

  @override
  ConsumerState<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends ConsumerState<NutritionScreen> {
  String? _date; // null = bugünü takip et

  void _push(Widget page) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

  Future<void> _copyPrevious(String date) async {
    final prev = shiftDate(date, -1);
    final ok = await confirmDialog(
      context,
      'Önceki günü kopyala',
      message: '${prettyDate(prev)} öğünleri aynı saatlerle '
          '${prettyDate(date)} gününe eklenecek.',
      ok: 'Kopyala',
    );
    if (!ok || !mounted) return;
    final n = await ref.read(dbProvider).mealsDao.copyDay(prev, date);
    if (mounted) toast(context, n == 0 ? 'Önceki gün boş' : '$n öğün kopyalandı');
  }

  Future<void> _mealAction(String action, MealWithItems m) async {
    final db = ref.read(dbProvider);
    switch (action) {
      case 'now':
        await db.mealsDao.logMeal(
          eatenAt: DateTime.now(),
          tzOffsetMin: currentTzOffsetMin(),
          items: m.items.map(MealItemInput.fromItem).toList(),
          label: m.meal.label,
        );
        if (mounted) toast(context, 'Şu ana kopyalandı');
      case 'template':
        final name = await askText(context, 'Şablon adı', initial: m.meal.label ?? '');
        if (name == null || !mounted) return;
        await db.templatesDao.saveTemplate(
          name: name,
          label: m.meal.label,
          items: m.items.map(MealItemInput.fromItem).toList(),
        );
        if (mounted) toast(context, 'Şablon kaydedildi');
      case 'delete':
        final ok = await confirmDialog(context, 'Öğün silinsin mi?', ok: 'Sil');
        if (ok && mounted) await db.mealsDao.deleteMeal(m.meal.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider).value ?? todayLogical();
    final date = _date ?? today;
    final meals = ref.watch(mealsOfDayProvider(date));
    final totals = ref.watch(dayTotalsProvider(date)).value;
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beslenme'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) {
              switch (v) {
                case 'copy':
                  _copyPrevious(date);
                case 'library':
                  _push(const FoodLibraryScreen());
                default:
                  _push(const TemplatesScreen());
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'copy', child: Text('Önceki günü kopyala')),
              PopupMenuItem(value: 'library', child: Text('Yemek kütüphanesi')),
              PopupMenuItem(value: 'templates', child: Text('Şablonlar')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Öğün ekle'),
        onPressed: () {
          final d = DateTime.parse(date);
          _push(
            MealEditorScreen(
              initialTime:
                  date == today ? null : DateTime(d.year, d.month, d.day, 12),
            ),
          );
        },
      ),
      body: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(() => _date = shiftDate(date, -1)),
              ),
              TextButton(
                onPressed: () => setState(() => _date = null),
                child: Text(
                  date == today ? 'Bugün · ${prettyDate(date)}' : prettyDate(date),
                  style: text.titleMedium,
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: date == today
                    ? null
                    : () => setState(() {
                          final next = shiftDate(date, 1);
                          _date = next == today ? null : next;
                        }),
              ),
            ],
          ),
          if (totals != null)
            Text(
              '${fmtNum(totals.kcal)} kcal · P ${fmtNum(totals.protein)} · '
              'K ${fmtNum(totals.carbs)} · Y ${fmtNum(totals.fat)}',
              style: text.bodyMedium,
            ),
          const SizedBox(height: 8),
          Expanded(
            child: meals.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text('Hata: $e')),
              data: (list) => list.isEmpty
                  ? const Center(child: Text('Bu gün için kayıt yok.'))
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                      children: [
                        for (final m in list)
                          _MealCard(
                            m: m,
                            onTap: () => _push(MealEditorScreen(existing: m)),
                            onAction: (a) => _mealAction(a, m),
                          ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MealCard extends StatelessWidget {
  const _MealCard({
    required this.m,
    required this.onTap,
    required this.onAction,
  });

  final MealWithItems m;
  final VoidCallback onTap;
  final ValueChanged<String> onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 4, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    hhmm(m.meal.eatenAt, m.meal.tzOffsetMin),
                    style: text.titleMedium,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(m.meal.label ?? '', style: text.titleSmall)),
                  Text('${fmtNum(m.kcal)} kcal · ${fmtNum(m.protein)} g P'),
                  PopupMenuButton<String>(
                    onSelected: onAction,
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'now', child: Text('Şu ana kopyala')),
                      PopupMenuItem(
                        value: 'template',
                        child: Text('Şablon olarak kaydet'),
                      ),
                      PopupMenuItem(value: 'delete', child: Text('Sil')),
                    ],
                  ),
                ],
              ),
              for (final i in m.items)
                Text(
                  '• ${i.name}'
                  '${i.servings == 1 ? '' : ' ×${fmtNum(i.servings, digits: 2)}'}'
                  ' — ${fmtNum(i.kcal)} kcal',
                  style: text.bodyMedium,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
