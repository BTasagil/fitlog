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

  final String name;
  final int? foodId;
  final double servings;
  final double kcal;
  final double protein;
  final double carbs;
  final double fat;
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

@DriftAccessor(tables: [Meals, MealItems])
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
      return mealId;
    });
  }

  Future<int> deleteMeal(int id) =>
      (delete(meals)..where((t) => t.id.equals(id))).go();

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
}
