import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'daos/foods_dao.dart';
import 'daos/meals_dao.dart';
import 'daos/routines_dao.dart';
import 'daos/settings_dao.dart';
import 'daos/templates_dao.dart';
import 'enums.dart';
import 'tables.dart';

export 'enums.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Foods,
    Meals,
    MealItems,
    MealTemplates,
    MealTemplateItems,
    DishLinks,
    MenuDays,
    Routines,
    RoutineLogs,
    DayStatuses,
    Exercises,
    Workouts,
    WorkoutSets,
    BodyMetrics,
    DailyActivities,
    SleepSessions,
    ProgressPhotos,
    AppSettings,
  ],
  daos: [MealsDao, RoutinesDao, FoodsDao, TemplatesDao, SettingsDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  AppDatabase.defaults() : super(driftDatabase(name: 'fitlog'));

  // Şema her değiştiğinde +1 ve migration adımı yazılır.
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _seedDefaults();
        },
        beforeOpen: (details) async {
          // SQLite'ta FK kontrolü bağlantı başına açılmalı, yoksa
          // cascade delete çalışmaz.
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  // Conflict hedefi PK (id) değil, (source, localDate) unique key'i.
  Future<void> upsertMenuDay({
    required String source,
    required String localDate,
    required String itemsJson,
  }) {
    final row = MenuDaysCompanion.insert(
      source: source,
      localDate: localDate,
      itemsJson: itemsJson,
    );
    return into(menuDays).insert(
      row,
      onConflict: DoUpdate(
        (_) => row,
        target: [menuDays.source, menuDays.localDate],
      ),
    );
  }

  Future<void> _seedDefaults() async {
    await batch((b) {
      b.insertAll(routines, [
        RoutinesCompanion.insert(
          name: 'Su',
          kind: RoutineKind.counter,
          unit: const Value('bardak'),
          targetPerDay: const Value(10.0),
          sortOrder: const Value(0),
        ),
        RoutinesCompanion.insert(
          name: 'Kreatin',
          kind: RoutineKind.check,
          unit: const Value('5 g'),
          sortOrder: const Value(1),
        ),
      ]);
    });
  }
}
