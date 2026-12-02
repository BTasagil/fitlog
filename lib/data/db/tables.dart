import 'package:drift/drift.dart';

import 'enums.dart';

// Zaman kuralı: her olay UTC instant + tz_offset_min + local_date (logical
// gün, bkz. core/time.dart) olarak tutulur. Instant aralık hesapları için
// (açlık penceresi), local_date günlük gruplama için.

// ---------- Beslenme ----------

class Foods extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().withLength(min: 1, max: 200)();
  TextColumn get servingLabel =>
      text().withDefault(const Constant('1 porsiyon'))();
  RealColumn get servingGrams => real().nullable()();
  // Değerler 1 servis içindir.
  RealColumn get kcal => real().withDefault(const Constant(0))();
  RealColumn get protein => real().withDefault(const Constant(0))();
  RealColumn get carbs => real().withDefault(const Constant(0))();
  RealColumn get fat => real().withDefault(const Constant(0))();
  TextColumn get source =>
      textEnum<FoodSource>().withDefault(const Constant('manual'))();
  TextColumn get barcode => text().nullable().unique()();
  BoolColumn get isFavorite => boolean().withDefault(const Constant(false))();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

class Meals extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get eatenAt => dateTime()();
  IntColumn get tzOffsetMin => integer()();
  TextColumn get localDate => text()();
  TextColumn get label => text().nullable()();
  TextColumn get note => text().nullable()();
  TextColumn get menuSource => text().nullable()();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

// Besin değerleri kayıt anında servings ile çarpılıp kopyalanır (snapshot):
// food sonradan düzenlenirse geçmiş günlerin toplamı değişmez.
class MealItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get mealId =>
      integer().references(Meals, #id, onDelete: KeyAction.cascade)();
  IntColumn get foodId => integer()
      .nullable()
      .references(Foods, #id, onDelete: KeyAction.setNull)();
  TextColumn get name => text()();
  RealColumn get servings => real().withDefault(const Constant(1))();
  RealColumn get kcal => real().withDefault(const Constant(0))();
  RealColumn get protein => real().withDefault(const Constant(0))();
  RealColumn get carbs => real().withDefault(const Constant(0))();
  RealColumn get fat => real().withDefault(const Constant(0))();
}

class MealTemplates extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get label => text().nullable()();
}

class MealTemplateItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get templateId =>
      integer().references(MealTemplates, #id, onDelete: KeyAction.cascade)();
  IntColumn get foodId => integer()
      .nullable()
      .references(Foods, #id, onDelete: KeyAction.setNull)();
  TextColumn get name => text()();
  RealColumn get servings => real().withDefault(const Constant(1))();
  RealColumn get kcal => real().withDefault(const Constant(0))();
  RealColumn get protein => real().withDefault(const Constant(0))();
  RealColumn get carbs => real().withDefault(const Constant(0))();
  RealColumn get fat => real().withDefault(const Constant(0))();
}

// Menüden gelen yemek adı -> kütüphanedeki food. Bir kez eşlenir, sonra
// aynı yemek her geldiğinde makrolar otomatik dolar.
class DishLinks extends Table {
  TextColumn get dishName => text()();
  IntColumn get foodId =>
      integer().references(Foods, #id, onDelete: KeyAction.cascade)();

  @override
  Set<Column> get primaryKey => {dishName};
}

class MenuDays extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get source => text()(); // kyk_izmir_dinner, iyte_lunch
  TextColumn get localDate => text()();
  TextColumn get itemsJson => text()();
  DateTimeColumn get fetchedAt => dateTime().withDefault(currentDateAndTime)();

  @override
  List<Set<Column>> get uniqueKeys => [
        {source, localDate},
      ];
}

// ---------- Rutinler (su, kreatin ...) ----------

class Routines extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text()();
  TextColumn get kind => textEnum<RoutineKind>()();
  TextColumn get unit => text().withDefault(const Constant(''))();
  RealColumn get amountPerTap => real().withDefault(const Constant(1))();
  RealColumn get targetPerDay => real().withDefault(const Constant(1))();
  // Kalorisiz rutinler açlık penceresini bozmaz.
  BoolColumn get breaksFast => boolean().withDefault(const Constant(false))();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
}

class RoutineLogs extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get routineId =>
      integer().references(Routines, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get loggedAt => dateTime()();
  IntColumn get tzOffsetMin => integer()();
  TextColumn get localDate => text()();
  RealColumn get amount => real().withDefault(const Constant(1))();
}

// Kaydı olmayan gün != 0 kcal. AI export'ta sadece isComplete günler
// beslenme ortalamasına girer.
@DataClassName('DayStatus')
class DayStatuses extends Table {
  TextColumn get localDate => text()();
  BoolColumn get isComplete => boolean().withDefault(const Constant(false))();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {localDate};
}

// ---------- Antrenman ----------

class Exercises extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
  TextColumn get primaryMuscle => textEnum<MuscleGroup>()();
  // Virgülle ayrılmış MuscleGroup adları.
  TextColumn get secondaryMuscles => text().withDefault(const Constant(''))();
  TextColumn get equipment => text().nullable()();
  TextColumn get mediaRef => text().nullable()();
  BoolColumn get isCustom => boolean().withDefault(const Constant(true))();
}

class Workouts extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startedAt => dateTime()();
  DateTimeColumn get endedAt => dateTime().nullable()();
  IntColumn get tzOffsetMin => integer()();
  TextColumn get localDate => text()();
  TextColumn get note => text().nullable()();
}

class WorkoutSets extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get workoutId =>
      integer().references(Workouts, #id, onDelete: KeyAction.cascade)();
  IntColumn get exerciseId =>
      integer().references(Exercises, #id, onDelete: KeyAction.restrict)();
  IntColumn get setIndex => integer()();
  IntColumn get reps => integer()();
  RealColumn get weightKg => real()();
  IntColumn get rir => integer().nullable()();
  BoolColumn get isWarmup => boolean().withDefault(const Constant(false))();
  DateTimeColumn get completedAt => dateTime()();
}

// ---------- Vücut & sağlık ----------

class BodyMetrics extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get measuredAt => dateTime()();
  IntColumn get tzOffsetMin => integer()();
  TextColumn get localDate => text()();
  RealColumn get weightKg => real().nullable()();
  RealColumn get bodyFatPct => real().nullable()();
  RealColumn get skeletalMuscleKg => real().nullable()();
  TextColumn get source => textEnum<DataSource>()();
  // Sabah, aç, tuvalet sonrası. Trend sadece bunlarla hesaplanabilir.
  BoolColumn get standardCondition =>
      boolean().withDefault(const Constant(false))();
  // Import tekrarlarını engellemek için kaynak tarafındaki ID.
  TextColumn get externalId => text().nullable().unique()();
}

@DataClassName('DailyActivity')
class DailyActivities extends Table {
  TextColumn get localDate => text()();
  TextColumn get source => textEnum<DataSource>()();
  IntColumn get steps => integer().nullable()();
  RealColumn get activeKcal => real().nullable()();
  RealColumn get distanceM => real().nullable()();

  @override
  Set<Column> get primaryKey => {localDate, source};
}

class SleepSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get startAt => dateTime()();
  DateTimeColumn get endAt => dateTime()();
  IntColumn get tzOffsetMin => integer()();
  // Uyanılan günün logical tarihi.
  TextColumn get localDate => text()();
  TextColumn get stagesJson => text().nullable()();
  TextColumn get source => textEnum<DataSource>()();
  TextColumn get externalId => text().nullable().unique()();
}

class ProgressPhotos extends Table {
  IntColumn get id => integer().autoIncrement()();
  DateTimeColumn get takenAt => dateTime()();
  TextColumn get localDate => text()();
  TextColumn get filePath => text()();
  TextColumn get pose => textEnum<PhotoPose>()();
  TextColumn get note => text().nullable()();
}

class AppSettings extends Table {
  TextColumn get settingKey => text()();
  TextColumn get settingValue => text()();

  @override
  Set<Column> get primaryKey => {settingKey};
}
