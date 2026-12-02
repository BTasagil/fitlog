import 'package:drift/drift.dart';

import '../../../core/text.dart';
import '../database.dart';
import '../tables.dart';
import 'meals_dao.dart';

part 'templates_dao.g.dart';

class TemplateWithItems {
  const TemplateWithItems(this.template, this.items);

  final MealTemplate template;
  final List<MealTemplateItem> items;

  double get kcal => items.fold(0.0, (a, i) => a + i.kcal);
  double get protein => items.fold(0.0, (a, i) => a + i.protein);

  List<MealItemInput> toInputs() => [
        for (final i in items)
          MealItemInput.fromTotals(
            name: i.name,
            foodId: i.foodId,
            servings: i.servings,
            kcal: i.kcal,
            protein: i.protein,
            carbs: i.carbs,
            fat: i.fat,
          ),
      ];
}

@DriftAccessor(tables: [MealTemplates, MealTemplateItems])
class TemplatesDao extends DatabaseAccessor<AppDatabase>
    with _$TemplatesDaoMixin {
  TemplatesDao(super.db);

  Future<int> saveTemplate({
    required String name,
    String? label,
    required List<MealItemInput> items,
  }) {
    return transaction(() async {
      final id = await into(mealTemplates).insert(
        MealTemplatesCompanion.insert(name: name, label: Value(label)),
      );
      for (final it in items) {
        await into(mealTemplateItems).insert(
          MealTemplateItemsCompanion.insert(
            templateId: id,
            name: it.name,
            foodId: Value(it.foodId),
            servings: Value(it.servings),
            kcal: Value(it.kcal * it.servings),
            protein: Value(it.protein * it.servings),
            carbs: Value(it.carbs * it.servings),
            fat: Value(it.fat * it.servings),
          ),
        );
      }
      return id;
    });
  }

  Future<int> deleteTemplate(int id) =>
      (delete(mealTemplates)..where((t) => t.id.equals(id))).go();

  Stream<List<TemplateWithItems>> watchAll() {
    final q = select(mealTemplates).join([
      leftOuterJoin(
        mealTemplateItems,
        mealTemplateItems.templateId.equalsExp(mealTemplates.id),
      ),
    ])
      ..orderBy([OrderingTerm.asc(mealTemplateItems.id)]);

    return q.watch().map((rows) {
      final byId = <int, MealTemplate>{};
      final items = <int, List<MealTemplateItem>>{};
      for (final r in rows) {
        final t = r.readTable(mealTemplates);
        byId[t.id] = t;
        final list = items.putIfAbsent(t.id, () => []);
        final it = r.readTableOrNull(mealTemplateItems);
        if (it != null) list.add(it);
      }
      final out = [
        for (final t in byId.values) TemplateWithItems(t, items[t.id]!),
      ];
      out.sort((a, b) => compareTr(a.template.name, b.template.name));
      return out;
    });
  }
}
