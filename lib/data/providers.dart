import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/time.dart';
import 'db/daos/meals_dao.dart';
import 'db/daos/routines_dao.dart';
import 'db/database.dart';

final dbProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase.defaults();
  ref.onDispose(db.close);
  return db;
});

// Logical gün dakikada bir kontrol edilir; 04:00'te kendiliğinden değişir.
final todayProvider = StreamProvider<String>((ref) async* {
  var last = todayLogical();
  yield last;
  await for (final _ in Stream<void>.periodic(const Duration(minutes: 1))) {
    final now = todayLogical();
    if (now != last) {
      last = now;
      yield now;
    }
  }
});

final dayTotalsProvider = StreamProvider.family<DayTotals, String>(
  (ref, date) => ref.watch(dbProvider).mealsDao.watchDayTotals(date),
);

final routineStatusProvider =
    StreamProvider.family<List<RoutineStatus>, String>(
  (ref, date) => ref.watch(dbProvider).routinesDao.watchStatus(date),
);
