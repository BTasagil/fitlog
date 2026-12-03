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
import '../menus/menus_screen.dart';
import '../../domain/menu_models.dart';
import '../menus/menu_items_widget.dart';
import '../menus/menu_providers.dart';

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
    final now = ref.watch(clockProvider).value ?? DateTime.now();
    final suggestedSource =
      date == today ? activeSuggestedMenuSource(now) : null;
    final menuPayload =
      suggestedSource == null ? null : ref.watch(menuPayloadProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beslenme'),
        actions: [
          IconButton(
            tooltip: 'Yemekhane Menüleri',
            icon: const Icon(Icons.restaurant_menu),
            onPressed: () => _push(const MenusScreen()),
          ),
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
              data: (list) {
                MenuDay? suggestedDay;
                if (suggestedSource != null && menuPayload != null) {
                  for (final d in menuPayload.days) {
                    if (d.date == date && d.source == suggestedSource) {
                      suggestedDay = d;
                      break;
                    }
                  }
                }

                if (list.isEmpty && suggestedDay == null) {
                  return const Center(child: Text('Bu gün için kayıt yok.'));
                }

                return ListView(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 96),
                  children: [
                    if (suggestedDay != null)
                      _SuggestedMenuCard(day: suggestedDay),
                    for (final m in list)
                      _MealCard(
                        m: m,
                        onTap: () => _push(MealEditorScreen(existing: m)),
                        onAction: (a) => _mealAction(a, m),
                      ),
                  ],
                );
              },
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

class _SuggestedMenuCard extends StatelessWidget {
  const _SuggestedMenuCard({required this.day});

  final MenuDay day;

  @override
  Widget build(BuildContext context) {
    final isIyte = day.source == 'iyte_lunch';
    final title = isIyte ? 'Öneri · İYTE Öğle Menüsü' : 'Öneri · KYK Akşam Menüsü';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ExpansionTile(
        initiallyExpanded: true,
        leading: Icon(isIyte ? Icons.school_outlined : Icons.dinner_dining_outlined),
        title: Text(title, style: Theme.of(context).textTheme.titleSmall),
        subtitle: Text(
          isIyte ? '11:30–14:00 arası aktif' : '16:00–23:00 arası aktif',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        children: [
          MenuDayPicker(day: day, compact: true),
        ],
      ),
    );
  }
}