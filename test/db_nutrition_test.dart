import 'dart:convert';

import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart' show NativeDatabase;
import 'package:fitlog/data/backup.dart';
import 'package:fitlog/data/db/daos/meals_dao.dart';
import 'package:fitlog/data/db/daos/settings_dao.dart';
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

  Future<int> meal(DateTime at, List<MealItemInput> items) =>
      db.mealsDao.logMeal(eatenAt: at, tzOffsetMin: tr, items: items);

  test('updateMeal kalemleri değiştirir ve günü taşır', () async {
    final id = await meal(DateTime.utc(2026, 12, 1, 10), const [
      MealItemInput(name: 'A', kcal: 50),
      MealItemInput(name: 'B', kcal: 60),
    ]);
    await db.mealsDao.updateMeal(
      id: id,
      eatenAt: DateTime.utc(2026, 12, 2, 10),
      tzOffsetMin: tr,
      label: 'Öğle',
      items: const [MealItemInput(name: 'C', servings: 2, kcal: 100)],
    );

    expect(await db.mealsDao.watchMealsOfDay('2026-12-01').first, isEmpty);
    final d2 = await db.mealsDao.watchMealsOfDay('2026-12-02').first;
    expect(d2, hasLength(1));
    expect(d2.single.meal.label, 'Öğle');
    expect(d2.single.items.single.name, 'C');
    expect(d2.single.kcal, 200);
  });

  test('watchMealsOfDay saate göre sıralı, kalemsiz öğün de gelir', () async {
    await meal(DateTime.utc(2026, 12, 1, 15), const [
      MealItemInput(name: 'Geç', kcal: 1),
    ]);
    await meal(DateTime.utc(2026, 12, 1, 6), const []);

    final list = await db.mealsDao.watchMealsOfDay('2026-12-01').first;
    expect(list, hasLength(2));
    expect(list.first.items, isEmpty);
    expect(list.last.items.single.name, 'Geç');
  });

  test('copyDay aynı saatlerle ertesi güne kopyalar', () async {
    await meal(DateTime.utc(2026, 12, 1, 8), const [
      MealItemInput(name: 'Yumurta', servings: 2, kcal: 78, protein: 6.3),
    ]);
    await meal(DateTime.utc(2026, 12, 1, 17), const [
      MealItemInput(name: 'Pilav', kcal: 300),
    ]);

    final n = await db.mealsDao.copyDay('2026-12-01', '2026-12-02');
    expect(n, 2);

    final d2 = await db.mealsDao.watchMealsOfDay('2026-12-02').first;
    expect(d2, hasLength(2));
    expect(
      d2.first.meal.eatenAt.isAtSameMomentAs(DateTime.utc(2026, 12, 2, 8)),
      isTrue,
    );
    expect(d2.first.items.single.servings, 2);

    final t1 = await db.mealsDao.watchDayTotals('2026-12-01').first;
    final t2 = await db.mealsDao.watchDayTotals('2026-12-02').first;
    expect(t2.kcal, t1.kcal);
    expect(t2.protein, closeTo(12.6, 1e-9));
  });

  test('yeme anları: 0 kcal öğün ve breaksFast=false rutin sayılmaz', () async {
    final from = DateTime.utc(2026, 12, 1);
    await meal(DateTime.utc(2026, 12, 1, 9), const [
      MealItemInput(name: 'Tost', kcal: 300),
    ]);
    await meal(DateTime.utc(2026, 12, 1, 10), const [
      MealItemInput(name: 'Su'),
    ]);
    final kreatin = (await db.select(db.routines).get())
        .firstWhere((r) => r.name == 'Kreatin');
    await db.routinesDao.tap(
      kreatin.id,
      at: DateTime.utc(2026, 12, 1, 11),
      tzOffsetMin: tr,
    );

    var times = await db.mealsDao.watchEatTimes(from).first;
    expect(times, hasLength(1));
    expect(times.single.isAtSameMomentAs(DateTime.utc(2026, 12, 1, 9)), isTrue);

    final sut = await db.into(db.routines).insert(
          RoutinesCompanion.insert(
            name: 'Süt',
            kind: RoutineKind.counter,
            breaksFast: const Value(true),
          ),
        );
    await db.routinesDao.tap(
      sut,
      at: DateTime.utc(2026, 12, 1, 12),
      tzOffsetMin: tr,
    );
    times = await db.mealsDao.watchEatTimes(from).first;
    expect(times, hasLength(2));
    expect(times.last.isAtSameMomentAs(DateTime.utc(2026, 12, 1, 12)), isTrue);
  });

  test('yemek kütüphanesi: favori önce, Türkçe sıralı, güncelleme', () async {
    final dao = db.foodsDao;
    final corba =
        await dao.saveFood(const FoodsCompanion(name: Value('Çorba')));
    await dao.saveFood(const FoodsCompanion(name: Value('Ayran')));
    await dao.saveFood(
      const FoodsCompanion(name: Value('Zeytin'), isFavorite: Value(true)),
    );

    var names = (await dao.watchAll().first).map((f) => f.name).toList();
    expect(names, ['Zeytin', 'Ayran', 'Çorba']);

    await dao.saveFood(
      FoodsCompanion(id: Value(corba), name: const Value('Mercimek Çorbası')),
    );
    names = (await dao.watchAll().first).map((f) => f.name).toList();
    expect(names, contains('Mercimek Çorbası'));
    expect(names, hasLength(3));
  });

  test('son kullanılan yemekler en yeniden eskiye', () async {
    final ayran =
        await db.foodsDao.saveFood(const FoodsCompanion(name: Value('Ayran')));
    final corba =
        await db.foodsDao.saveFood(const FoodsCompanion(name: Value('Çorba')));
    await meal(DateTime.utc(2026, 12, 1, 8), [
      MealItemInput(name: 'Ayran', foodId: ayran),
    ]);
    await meal(DateTime.utc(2026, 12, 1, 12), [
      MealItemInput(name: 'Çorba', foodId: corba),
    ]);
    await meal(DateTime.utc(2026, 12, 1, 6), const [
      MealItemInput(name: 'Serbest metin'),
    ]);

    final recent = await db.foodsDao.recentFoods();
    expect(recent.map((f) => f.name).toList(), ['Çorba', 'Ayran']);
  });

  test('şablon: toplam saklanır, servis başına geri çevrilir', () async {
    await db.templatesDao.saveTemplate(
      name: 'Std kahvaltı',
      label: 'Kahvaltı',
      items: const [
        MealItemInput(name: 'Yumurta', servings: 2, kcal: 78, protein: 6.3),
      ],
    );
    final t = (await db.templatesDao.watchAll().first).single;
    expect(t.kcal, 156);
    expect(t.protein, closeTo(12.6, 1e-9));
    final input = t.toInputs().single;
    expect(input.servings, 2);
    expect(input.kcal, closeTo(78, 1e-9));
  });

  test('ayarlar ve gün tamamlandı', () async {
    final s = db.settingsDao;
    await s.setValue(SettingKeys.targetKcal, '2400');
    expect(await s.watchValue(SettingKeys.targetKcal).first, '2400');
    await s.setValue(SettingKeys.targetKcal, null);
    expect(await s.watchValue(SettingKeys.targetKcal).first, isNull);

    await s.setDayComplete('2026-12-01', true);
    await s.setDayComplete('2026-12-01', false);
    expect(await s.watchDayComplete('2026-12-01').first, isFalse);
    expect(await db.select(db.dayStatuses).get(), hasLength(1));
    expect(await s.watchDayComplete('2026-12-02').first, isFalse);
  });

  test('JSON yedek tüm tabloları içerir ve encode edilebilir', () async {
    await meal(DateTime.utc(2026, 12, 1, 8), const [
      MealItemInput(name: 'X', kcal: 1),
    ]);
    final b = await buildBackup(db);
    final tables = b['tables']! as Map<String, Object?>;
    expect(tables.keys, containsAll(['foods', 'meals', 'meal_items', 'routines']));
    expect(tables['routines'], hasLength(2));
    expect(tables['meal_items'], hasLength(1));
    expect(() => jsonEncode(b), returnsNormally);
  });
}
