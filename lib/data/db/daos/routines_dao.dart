import 'package:drift/drift.dart';

import '../../../core/time.dart';
import '../database.dart';
import '../tables.dart';

part 'routines_dao.g.dart';

class RoutineStatus {
  const RoutineStatus({
    required this.id,
    required this.name,
    required this.kind,
    required this.unit,
    required this.target,
    required this.done,
  });

  final int id;
  final String name;
  final RoutineKind kind;
  final String unit;
  final double target;
  final double done;

  bool get isDone => done >= target;
}

@DriftAccessor(tables: [Routines, RoutineLogs])
class RoutinesDao extends DatabaseAccessor<AppDatabase>
    with _$RoutinesDaoMixin {
  RoutinesDao(super.db);

  Stream<List<RoutineStatus>> watchStatus(String localDate) {
    return customSelect(
      'SELECT r.id, r.name, r.kind, r.unit, r.target_per_day, '
      'COALESCE(SUM(l.amount), 0.0) AS done '
      'FROM routines r '
      'LEFT JOIN routine_logs l '
      'ON l.routine_id = r.id AND l.local_date = ? '
      'WHERE r.is_active = 1 '
      'GROUP BY r.id '
      'ORDER BY r.sort_order, r.id',
      variables: [Variable.withString(localDate)],
      readsFrom: {routines, routineLogs},
    ).watch().map(
          (rows) => [
            for (final r in rows)
              RoutineStatus(
                id: r.read<int>('id'),
                name: r.read<String>('name'),
                kind: RoutineKind.values.byName(r.read<String>('kind')),
                unit: r.read<String>('unit'),
                target: r.read<double>('target_per_day'),
                done: r.read<double>('done'),
              ),
          ],
        );
  }

  Future<void> tap(
    int routineId, {
    required DateTime at,
    required int tzOffsetMin,
  }) async {
    final r = await (select(routines)..where((t) => t.id.equals(routineId)))
        .getSingle();
    await into(routineLogs).insert(
      RoutineLogsCompanion.insert(
        routineId: routineId,
        loggedAt: at.toUtc(),
        tzOffsetMin: tzOffsetMin,
        localDate: logicalDate(at, tzOffsetMin),
        amount: Value(r.amountPerTap),
      ),
    );
  }

  Future<void> undoLast(int routineId, String localDate) async {
    final last = await (select(routineLogs)
          ..where(
            (t) => t.routineId.equals(routineId) & t.localDate.equals(localDate),
          )
          ..orderBy([(t) => OrderingTerm.desc(t.loggedAt)])
          ..limit(1))
        .getSingleOrNull();
    if (last == null) return;
    await (delete(routineLogs)..where((t) => t.id.equals(last.id))).go();
  }
}
