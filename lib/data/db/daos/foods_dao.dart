import 'package:drift/drift.dart';

import '../../../core/text.dart';
import '../database.dart';
import '../tables.dart';

part 'foods_dao.g.dart';

@DriftAccessor(tables: [Foods, Meals, MealItems])
class FoodsDao extends DatabaseAccessor<AppDatabase> with _$FoodsDaoMixin {
  FoodsDao(super.db);

  /// Favoriler önce, sonra Türkçe alfabetik (SQLite sıralaması Ç/Ş'yi sona atar).
  Stream<List<Food>> watchAll() => select(foods).watch().map(
        (list) => [...list]
          ..sort((a, b) {
            if (a.isFavorite != b.isFavorite) return a.isFavorite ? -1 : 1;
            return compareTr(a.name, b.name);
          }),
      );

  /// id yoksa ekler, varsa günceller. Yeni id'yi (veya mevcut id'yi) döner.
  Future<int> saveFood(FoodsCompanion c) async {
    if (c.id.present) {
      await (update(foods)..where((t) => t.id.equals(c.id.value))).write(c);
      return c.id.value;
    }
    return into(foods).insert(c);
  }

  Future<void> setFavorite(int id, bool value) =>
      (update(foods)..where((t) => t.id.equals(id)))
          .write(FoodsCompanion(isFavorite: Value(value)));

  Future<int> deleteFood(int id) =>
      (delete(foods)..where((t) => t.id.equals(id))).go();

  /// Son yenen öğünlerdeki kütüphane yemekleri, en yeniden eskiye, tekil.
  Future<List<Food>> recentFoods({int limit = 12}) async {
    final q = select(mealItems).join([
      innerJoin(
        meals,
        meals.id.equalsExp(mealItems.mealId),
        useColumns: false,
      ),
    ])
      ..where(mealItems.foodId.isNotNull())
      ..orderBy([OrderingTerm.desc(meals.eatenAt)])
      ..limit(300);

    final ids = <int>[];
    for (final r in await q.get()) {
      final id = r.readTable(mealItems).foodId!;
      if (!ids.contains(id)) ids.add(id);
      if (ids.length == limit) break;
    }
    if (ids.isEmpty) return [];

    final rows = await (select(foods)..where((t) => t.id.isIn(ids))).get();
    final byId = {for (final f in rows) f.id: f};
    return [
      for (final id in ids)
        if (byId[id] != null) byId[id]!,
    ];
  }
}
