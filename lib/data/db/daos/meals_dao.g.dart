// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'meals_dao.dart';

// ignore_for_file: type=lint
mixin _$MealsDaoMixin on DatabaseAccessor<AppDatabase> {
  $MealsTable get meals => attachedDatabase.meals;
  $FoodsTable get foods => attachedDatabase.foods;
  $MealItemsTable get mealItems => attachedDatabase.mealItems;
  $RoutinesTable get routines => attachedDatabase.routines;
  $RoutineLogsTable get routineLogs => attachedDatabase.routineLogs;
  MealsDaoManager get managers => MealsDaoManager(this);
}

class MealsDaoManager {
  final _$MealsDaoMixin _db;
  MealsDaoManager(this._db);
  $$MealsTableTableManager get meals =>
      $$MealsTableTableManager(_db.attachedDatabase, _db.meals);
  $$FoodsTableTableManager get foods =>
      $$FoodsTableTableManager(_db.attachedDatabase, _db.foods);
  $$MealItemsTableTableManager get mealItems =>
      $$MealItemsTableTableManager(_db.attachedDatabase, _db.mealItems);
  $$RoutinesTableTableManager get routines =>
      $$RoutinesTableTableManager(_db.attachedDatabase, _db.routines);
  $$RoutineLogsTableTableManager get routineLogs =>
      $$RoutineLogsTableTableManager(_db.attachedDatabase, _db.routineLogs);
}
