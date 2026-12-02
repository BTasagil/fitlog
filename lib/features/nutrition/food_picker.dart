import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/text.dart';
import '../../data/db/daos/meals_dao.dart';
import '../../data/db/database.dart';
import '../../data/providers.dart';
import '../../ui/dialogs.dart';
import 'food_form.dart';

String foodSubtitle(Food f) =>
    '${f.servingLabel} · ${fmtNum(f.kcal)} kcal · ${fmtNum(f.protein, digits: 1)} g P';

MealItemInput foodToInput(Food f, double servings) => MealItemInput(
      name: f.name,
      foodId: f.id,
      servings: servings,
      kcal: f.kcal,
      protein: f.protein,
      carbs: f.carbs,
      fat: f.fat,
    );

Future<MealItemInput?> pickFood(BuildContext context) {
  return showModalBottomSheet<MealItemInput>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _FoodPicker(),
  );
}

class _FoodPicker extends ConsumerStatefulWidget {
  const _FoodPicker();

  @override
  ConsumerState<_FoodPicker> createState() => _FoodPickerState();
}

class _FoodPickerState extends ConsumerState<_FoodPicker> {
  final _q = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _choose(Food f) async {
    final s = await askNumber(
      context,
      '${f.name}: kaç servis?',
      initial: 1,
      hint: f.servingLabel,
    );
    if (s == null || s <= 0 || !mounted) return;
    Navigator.pop(context, foodToInput(f, s));
  }

  Future<void> _createNew() async {
    final r = await showFoodForm(context, initialName: _query.trim());
    if (r == null || !mounted) return;
    final id = await ref.read(dbProvider).foodsDao.saveFood(r.food);
    if (!mounted) return;
    final s = await askNumber(context, 'Kaç servis?', initial: 1);
    if (s == null || s <= 0 || !mounted) return;
    Navigator.pop(context, r.toInput(foodId: id, servings: s));
  }

  @override
  Widget build(BuildContext context) {
    final all = ref.watch(foodsProvider).value ?? const <Food>[];
    final recent = ref.watch(recentFoodsProvider).value ?? const <Food>[];
    final text = Theme.of(context).textTheme;

    Widget header(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(t, style: text.titleSmall),
        );
    Widget tile(Food f) => ListTile(
          leading: f.isFavorite ? const Icon(Icons.star, size: 20) : null,
          title: Text(f.name),
          subtitle: Text(foodSubtitle(f)),
          onTap: () => _choose(f),
        );

    final children = <Widget>[];
    if (_query.trim().isEmpty) {
      final favs = all.where((f) => f.isFavorite).toList();
      if (favs.isNotEmpty) children..add(header('Favoriler'))..addAll(favs.map(tile));
      if (recent.isNotEmpty) {
        children..add(header('Son kullanılanlar'))..addAll(recent.map(tile));
      }
      children..add(header('Tümü (${all.length})'))..addAll(all.map(tile));
    } else {
      children.add(
        ListTile(
          leading: const Icon(Icons.add),
          title: Text('"${_query.trim()}" yeni yemek olarak ekle'),
          onTap: _createNew,
        ),
      );
      children.addAll(all.where((f) => matchesQuery(f.name, _query)).map(tile));
    }

    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(12),
              child: TextField(
                controller: _q,
                autofocus: true,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Yemek ara (ör. corba, tavuk)',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            if (all.isEmpty && _query.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Kütüphane boş. Yazmaya başla, sonra "yeni yemek olarak ekle".',
                ),
              ),
            Expanded(child: ListView(children: children)),
          ],
        ),
      ),
    );
  }
}
