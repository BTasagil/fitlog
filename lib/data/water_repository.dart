import 'package:drift/drift.dart';

import '../core/time.dart';
import 'db/database.dart';
import 'db/enums.dart';

const double kDailyWaterTargetMl = 3000.0;

class WaterDaySummary {
  const WaterDaySummary({
    required this.date,
    required this.totalMl,
  });

  final String date;
  final double totalMl;
}

class WaterOverview {
  const WaterOverview({
    required this.todayMl,
    required this.targetMl,
    required this.days,
    required this.averageMl,
    required this.goalReachedDays,
  });

  final double todayMl;
  final double targetMl;
  final List<WaterDaySummary> days;
  final double averageMl;
  final int goalReachedDays;
}

class WaterRepository {
  WaterRepository(this.db);

  final AppDatabase db;

  static bool isWaterRoutineName(String name) =>
      name.trim().toLowerCase() == 'su';

  static double _toMl(double amount, String unit) {
    final u = unit.trim().toLowerCase();
    if (u == 'ml') return amount;
    if (u == 'l' || u == 'lt' || u == 'litre') return amount * 1000.0;
    if (u == 'bardak') return amount * 250.0;
    return amount;
  }

  Future<int> _ensureWaterRoutineId() async {
    final all = await db.select(db.routines).get();
    Routine? existing;
    for (final r in all) {
      if (isWaterRoutineName(r.name)) {
        existing = r;
        break;
      }
    }

    if (existing != null) {
      final u = existing.unit.trim().toLowerCase();
      if (u != 'ml') {
        final factor = (u == 'l' || u == 'lt' || u == 'litre')
            ? 1000.0
            : (u == 'bardak' ? 250.0 : 1.0);
        await db.transaction(() async {
          if (factor != 1.0) {
            final logs = await (db.select(db.routineLogs)
                  ..where((t) => t.routineId.equals(existing!.id)))
                .get();
            for (final log in logs) {
              await (db.update(db.routineLogs)
                    ..where((t) => t.id.equals(log.id)))
                  .write(RoutineLogsCompanion(amount: Value(log.amount * factor)));
            }
          }
          await (db.update(db.routines)
                ..where((t) => t.id.equals(existing!.id)))
              .write(
            const RoutinesCompanion(
              unit: Value('ml'),
              amountPerTap: Value(250),
              targetPerDay: Value(kDailyWaterTargetMl),
            ),
          );
        });
      } else if (existing.targetPerDay < 500) {
        await (db.update(db.routines)..where((t) => t.id.equals(existing!.id)))
            .write(const RoutinesCompanion(targetPerDay: Value(kDailyWaterTargetMl)));
      }
      return existing.id;
    }

    return db.into(db.routines).insert(
      RoutinesCompanion.insert(
        name: 'Su',
        kind: RoutineKind.counter,
        unit: const Value('ml'),
        amountPerTap: const Value(250),
        targetPerDay: const Value(kDailyWaterTargetMl),
        breaksFast: const Value(false),
      ),
    );
  }

  Future<void> addWater(
    double ml, {
    DateTime? at,
    int? tzOffsetMin,
  }) async {
    final routineId = await _ensureWaterRoutineId();
    final time = at ?? DateTime.now();
    final tz = tzOffsetMin ?? currentTzOffsetMin();
    await db.into(db.routineLogs).insert(
      RoutineLogsCompanion.insert(
        routineId: routineId,
        loggedAt: time.toUtc(),
        tzOffsetMin: tz,
        localDate: logicalDate(time, tz),
        amount: Value(ml),
      ),
    );
  }

  Future<void> undoLastWater(String localDate) async {
    final all = await db.select(db.routines).get();
    Routine? existing;
    for (final r in all) {
      if (isWaterRoutineName(r.name)) {
        existing = r;
        break;
      }
    }
    if (existing == null) return;

    final last = await (db.select(db.routineLogs)
          ..where(
            (t) =>
                t.routineId.equals(existing!.id) &
                t.localDate.equals(localDate),
          )
          ..orderBy([
            (t) => OrderingTerm.desc(t.loggedAt),
            (t) => OrderingTerm.desc(t.id),
          ])
          ..limit(1))
        .getSingleOrNull();

    if (last != null) {
      await (db.delete(db.routineLogs)..where((t) => t.id.equals(last.id))).go();
    }
  }

  Stream<WaterOverview> watchOverview(String todayDate) {
    final q = db.select(db.routineLogs).join([
      innerJoin(
        db.routines,
        db.routines.id.equalsExp(db.routineLogs.routineId),
      ),
    ]);

    return q.watch().map((rows) {
      final byDate = <String, double>{};
      for (final row in rows) {
        final routine = row.readTable(db.routines);
        if (!isWaterRoutineName(routine.name)) continue;
        final log = row.readTable(db.routineLogs);
        final ml = _toMl(log.amount, routine.unit);
        byDate[log.localDate] = (byDate[log.localDate] ?? 0) + ml;
      }

      final todayMl = byDate[todayDate] ?? 0.0;
      byDate.putIfAbsent(todayDate, () => 0.0);

      final sortedDates = byDate.keys.toList()..sort((a, b) => b.compareTo(a));
      final days = [
        for (final d in sortedDates)
          WaterDaySummary(date: d, totalMl: byDate[d] ?? 0.0),
      ];

      final activeDays = days.where((d) => d.totalMl > 0).toList();
      final avg = activeDays.isEmpty
          ? 0.0
          : activeDays.fold<double>(0, (s, d) => s + d.totalMl) /
              activeDays.length;
      final goalDays =
          days.where((d) => d.totalMl >= kDailyWaterTargetMl).length;

      return WaterOverview(
        todayMl: todayMl,
        targetMl: kDailyWaterTargetMl,
        days: days,
        averageMl: avg,
        goalReachedDays: goalDays,
      );
    });
  }
}