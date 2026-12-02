import 'package:drift/drift.dart';

import '../../../core/time.dart';
import '../database.dart';
import '../tables.dart';

part 'meals_dao.g.dart';

/// Değerler 1 servis içindir; DB'ye servings ile çarpılmış hali yazılır.
class MealItemInput {
  const MealItemInput({
    required this.name,
    this.foodId,
    this.servings = 1,
    this.kcal = 0,
    this.protein = 0,
    this.carbs = 0,
    this.fat = 0,
  });

  /// DB'deki toplam değerlerden (servings uygulanmış) geri çevirir.
  factory MealItemInput.fromTotals({
    required String name,
    int? foodId,
    required double servings,
    required double kcal,
    required double protein,
    required double carbs,
    required double fat,
  }) {
    final s = servings == 0 ? 1.0 : servings;
    return MealItemInput(
      name: name,
      foodId: foodId,
      servings: servings,
      kcal: kcal / s,
      protein: protein / s,
      carbs: carbs / s,
      fat: fat / s,
    );
  }

  factory MealItemInput.fromItem(MealItem i) => MealItemInput.fromTotals(
        name: i.name,
        foodId: i.foodId,
        servings: i.servings,
        kcal: i.kcal,
        protein: i.protein,
        carbs: i.carbs,
        fat: i.fat,
      );

  final String name;
  final int? foodId;
  final double servings;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;

  double get totalKcal => kcal * servings;
  double get totalProtein => protein * servings;

  MealItemInput copyWith({double? servings}) => MealItemInput(
        name: name,
        foodId: foodId,
        servings: servings ?? this.servings,
        kcal: kcal,
        protein: protein,
        carbs: carbs,
        fat: fat,
      );
}

class DayTotals {
  const DayTotals({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
  });

  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
}

class MealWithItems {
  const MealWithItems(this.meal, this.items);

  final Meal meal;
  final List<MealItem> items;

  double get kcal => items.fold(0.0, (a, i) => a + i.kcal);
  double get protein => items.fold(0.0, (a, i) => a + i.protein);
}

@DriftAccessor(tables: [Meals, MealItems, Routines, RoutineLogs])
class MealsDao extends DatabaseAccessor<AppDatabase> with _$MealsDaoMixin {
  MealsDao(super.db);

  Future<int> logMeal({
    required DateTime eatenAt,
    required int tzOffsetMin,
    required List<MealItemInput> items,
    String? label,
    String? note,
    String? menuSource,
    int rolloverHour = kDefaultRolloverHour,
  }) {
    return transaction(() async {
      final mealId = await into(meals).insert(
        MealsCompanion.insert(
          eatenAt: eatenAt.toUtc(),
          tzOffsetMin: tzOffsetMin,
          localDate:
              logicalDate(eatenAt, tzOffsetMin, rolloverHour: rolloverHour),
          label: Value(label),
          note: Value(note),
          menuSource: Value(menuSource),
        ),
      );
      await _insertItems(mealId, items);
      return mealId;
    });
  }

  /// Öğün satırını günceller, kalemleri tamamen yenileriyle değiştirir.
  Future<void> updateMeal({
    required int id,
    required DateTime eatenAt,
    required int tzOffsetMin,
    required List<MealItemInput> items,
    String? label,
    String? note,
  }) {
    return transaction(() async {
      await (update(meals)..where((t) => t.id.equals(id))).write(
        MealsCompanion(
          eatenAt: Value(eatenAt.toUtc()),
          tzOffsetMin: Value(tzOffsetMin),
          localDate: Value(logicalDate(eatenAt, tzOffsetMin)),
          label: Value(label),
          note: Value(note),
        ),
      );
      await (delete(mealItems)..where((t) => t.mealId.equals(id))).go();
      await _insertItems(id, items);
    });
  }

  Future<void> _insertItems(int mealId, List<MealItemInput> items) async {
    for (final it in items) {
      await into(mealItems).insert(
        MealItemsCompanion.insert(
          mealId: mealId,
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
  }

  Future<int> deleteMeal(int id) =>
      (delete(meals)..where((t) => t.id.equals(id))).go();

  /// `fromDate` günündeki öğünleri aynı saatlerle `toDate`'e kopyalar.
  Future<int> copyDay(String fromDate, String toDate) {
    return transaction(() async {
      final shift = Duration(days: dayDiff(fromDate, toDate));
      final src = await (select(meals)
            ..where((t) => t.localDate.equals(fromDate))
            ..orderBy([(t) => OrderingTerm.asc(t.eatenAt)]))
          .get();
      for (final m in src) {
        final at = m.eatenAt.add(shift);
        final newId = await into(meals).insert(
          MealsCompanion.insert(
            eatenAt: at.toUtc(),
            tzOffsetMin: m.tzOffsetMin,
            localDate: logicalDate(at, m.tzOffsetMin),
            label: Value(m.label),
            note: Value(m.note),
            menuSource: Value(m.menuSource),
          ),
        );
        final items = await (select(mealItems)
              ..where((t) => t.mealId.equals(m.id)))
            .get();
        for (final i in items) {
          await into(mealItems).insert(
            MealItemsCompanion.insert(
              mealId: newId,
              name: i.name,
              foodId: Value(i.foodId),
              servings: Value(i.servings),
              kcal: Value(i.kcal),
              protein: Value(i.protein),
              carbs: Value(i.carbs),
              fat: Value(i.fat),
            ),
          );
        }
      }
      return src.length;
    });
  }

  Stream<List<MealWithItems>> watchMealsOfDay(String localDate) {
    final q = select(meals).join([
      leftOuterJoin(mealItems, mealItems.mealId.equalsExp(meals.id)),
    ])
      ..where(meals.localDate.equals(localDate))
      ..orderBy([
        OrderingTerm.asc(meals.eatenAt),
        OrderingTerm.asc(mealItems.id),
      ]);

    return q.watch().map((rows) {
      final byId = <int, Meal>{};
      final items = <int, List<MealItem>>{};
      for (final r in rows) {
        final m = r.readTable(meals);
        byId[m.id] = m;
        final list = items.putIfAbsent(m.id, () => []);
        final it = r.readTableOrNull(mealItems);
        if (it != null) list.add(it);
      }
      return [for (final m in byId.values) MealWithItems(m, items[m.id]!)];
    });
  }

  Stream<DayTotals> watchDayTotals(String localDate) {
    final kcal = mealItems.kcal.sum();
    final protein = mealItems.protein.sum();
    final carbs = mealItems.carbs.sum();
    final fat = mealItems.fat.sum();

    final q = selectOnly(mealItems)
      ..join([
        innerJoin(
          meals,
          meals.id.equalsExp(mealItems.mealId),
          useColumns: false,
        ),
      ])
      ..addColumns([kcal, protein, carbs, fat])
      ..where(meals.localDate.equals(localDate));

    return q
        .map(
          (r) => DayTotals(
            kcal: r.read(kcal) ?? 0,
            protein: r.read(protein) ?? 0,
            carbs: r.read(carbs) ?? 0,
            fat: r.read(fat) ?? 0,
          ),
        )
        .watchSingle();
  }

  /// Açlık hesabı için yeme anları: kalorili öğünler + breaksFast rutinleri.
  Stream<List<DateTime>> watchEatTimes(DateTime from) {
    return customSelect(
      'SELECT m.eaten_at AS t FROM meals m '
      'JOIN meal_items i ON i.meal_id = m.id '
      'WHERE m.eaten_at >= ?1 '
      'GROUP BY m.id HAVING SUM(i.kcal) > 0 '
      'UNION ALL '
      'SELECT l.logged_at AS t FROM routine_logs l '
      'JOIN routines r ON r.id = l.routine_id '
      'WHERE r.breaks_fast = 1 AND l.logged_at >= ?1 '
      'ORDER BY t',
      variables: [Variable.withDateTime(from)],
      readsFrom: {meals, mealItems, routineLogs, routines},
    ).watch().map((rows) => [for (final r in rows) r.read<DateTime>('t')]);
  }
}
