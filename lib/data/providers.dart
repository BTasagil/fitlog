import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/time.dart';
import 'db/daos/meals_dao.dart';
import 'db/daos/routines_dao.dart';
import 'db/daos/templates_dao.dart';
import 'db/database.dart';
import 'water_repository.dart';

final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.defaults();
  ref.onDispose(db.close);
  return db;
});

Stream<T> _ticker<T>(T Function() read) async* {
  yield read();
  await for (final _ in Stream<void>.periodic(const Duration(minutes: 1))) {
    yield read();
  }
}

/// Dakikada bir güncellenen saat (açlık sayacı için).
final clockProvider = StreamProvider<DateTime>((ref) => _ticker(DateTime.now));

// Logical gün; 04:00'te kendiliğinden değişir.
final todayProvider =
    StreamProvider<String>((ref) => _ticker(todayLogical).distinct());

final dayTotalsProvider = StreamProvider.family<DayTotals, String>(
  (ref, date) => ref.watch(dbProvider).mealsDao.watchDayTotals(date),
);

final mealsOfDayProvider = StreamProvider.family<List<MealWithItems>, String>(
  (ref, date) => ref.watch(dbProvider).mealsDao.watchMealsOfDay(date),
);

final eatTimesProvider = StreamProvider<List<DateTime>>(
  (ref) => ref
      .watch(dbProvider)
      .mealsDao
      .watchEatTimes(DateTime.now().subtract(const Duration(days: 3))),
);

final routineStatusProvider =
    StreamProvider.family<List<RoutineStatus>, String>(
  (ref, date) => ref.watch(dbProvider).routinesDao.watchStatus(date),
);

final foodsProvider = StreamProvider<List<Food>>(
  (ref) => ref.watch(dbProvider).foodsDao.watchAll(),
);

final recentFoodsProvider = FutureProvider.autoDispose<List<Food>>(
  (ref) => ref.watch(dbProvider).foodsDao.recentFoods(),
);

final templatesProvider = StreamProvider<List<TemplateWithItems>>(
  (ref) => ref.watch(dbProvider).templatesDao.watchAll(),
);

final settingProvider = StreamProvider.family<String?, String>(
  (ref, key) => ref.watch(dbProvider).settingsDao.watchValue(key),
);

final dayCompleteProvider = StreamProvider.family<bool, String>(
  (ref, date) => ref.watch(dbProvider).settingsDao.watchDayComplete(date),
);

final waterRepositoryProvider = Provider<WaterRepository>(
  (ref) => WaterRepository(ref.watch(dbProvider)),
);

final waterOverviewProvider = StreamProvider.family<WaterOverview, String>(
  (ref, date) => ref.watch(waterRepositoryProvider).watchOverview(date),
);