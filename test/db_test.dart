import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:fitlog/data/db/daos/meals_dao.dart';
import 'package:fitlog/data/db/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tr = 180;
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });

  tearDown(() => db.close());

  test('ilk açılışta varsayılan rutinler eklenir', () async {
    final rows = await db.select(db.routines).get();
    expect(rows.map((r) => r.name).toList(), ['Su', 'Kreatin']);
  });

  test('günlük toplam: servings çarpılır, gece öğünü önceki güne gider',
      () async {
    // 2026-12-01 13:00 TR
    await db.mealsDao.logMeal(
      eatenAt: DateTime.utc(2026, 12, 1, 10),
      tzOffsetMin: tr,
      items: const [
        MealItemInput(name: 'Yumurta', servings: 2, kcal: 78, protein: 6.3),
        MealItemInput(name: 'Ekmek', kcal: 70, protein: 3.5, carbs: 12),
      ],
    );
    // 2026-12-02 00:30 TR -> logical 2026-12-01
    await db.mealsDao.logMeal(
      eatenAt: DateTime.utc(2026, 12, 1, 21, 30),
      tzOffsetMin: tr,
      items: const [MealItemInput(name: 'Yoğurt', kcal: 100, protein: 10)],
    );

    final d1 = await db.mealsDao.watchDayTotals('2026-12-01').first;
    expect(d1.kcal, closeTo(326, 1e-9)); // 156 + 70 + 100
    expect(d1.protein, closeTo(26.1, 1e-9)); // 12.6 + 3.5 + 10
    expect(d1.carbs, closeTo(12, 1e-9));

    final d2 = await db.mealsDao.watchDayTotals('2026-12-02').first;
    expect(d2.kcal, 0);
  });

  test('stream yeni öğünle güncellenir', () async {
    final stream = db.mealsDao.watchDayTotals('2026-12-01');
    final expectation = expectLater(
      stream.map((t) => t.kcal),
      emitsThrough(200.0),
    );
    await db.mealsDao.logMeal(
      eatenAt: DateTime.utc(2026, 12, 1, 10),
      tzOffsetMin: tr,
      items: const [MealItemInput(name: 'X', kcal: 200)],
    );
    await expectation;
  });

  test('öğün silinince kalemleri de silinir (FK cascade)', () async {
    final id = await db.mealsDao.logMeal(
      eatenAt: DateTime.utc(2026, 12, 1, 10),
      tzOffsetMin: tr,
      items: const [
        MealItemInput(name: 'A'),
        MealItemInput(name: 'B'),
      ],
    );
    expect(await db.select(db.mealItems).get(), hasLength(2));
    await db.mealsDao.deleteMeal(id);
    expect(await db.select(db.mealItems).get(), isEmpty);
  });

  test('rutin: counter dokunuş, undo ve gün ayrımı', () async {
    final su = (await db.select(db.routines).get()).first;
    final at = DateTime.utc(2026, 12, 1, 10);

    await db.routinesDao.tap(su.id, at: at, tzOffsetMin: tr);
    await db.routinesDao.tap(su.id, at: at, tzOffsetMin: tr);
    await db.routinesDao.tap(su.id, at: at, tzOffsetMin: tr);
    await db.routinesDao.undoLast(su.id, '2026-12-01');

    final s1 = await db.routinesDao.watchStatus('2026-12-01').first;
    expect(s1.first.name, 'Su');
    expect(s1.first.kind, RoutineKind.counter);
    expect(s1.first.done, 2);
    expect(s1[1].done, 0); // Kreatin, log yok

    final s2 = await db.routinesDao.watchStatus('2026-12-02').first;
    expect(s2.first.done, 0);
  });

  test('menü günü (source, date) tekil: upsert tek satır bırakır', () async {
    for (final json in ['[]', '[{"type":"single","name":"Pilav"}]']) {
      await db.upsertMenuDay(
        source: 'kyk_izmir_dinner',
        localDate: '2026-12-01',
        itemsJson: json,
      );
    }
    final rows = await db.select(db.menuDays).get();
    expect(rows, hasLength(1));
    expect(rows.single.itemsJson, contains('Pilav'));
  });

  test('body metric externalId tekrar import edilemez', () async {
    BodyMetricsCompanion row() => BodyMetricsCompanion.insert(
          measuredAt: DateTime.utc(2026, 12, 1, 5),
          tzOffsetMin: tr,
          localDate: '2026-12-01',
          weightKg: const Value(78.4),
          source: DataSource.samsungCsv,
          externalId: const Value('samsung-abc'),
        );
    await db.into(db.bodyMetrics).insert(row());
    await expectLater(
      db.into(db.bodyMetrics).insert(row()),
      throwsA(isA<Exception>()),
    );
  });
}
