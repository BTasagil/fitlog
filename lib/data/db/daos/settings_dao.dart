import 'package:drift/drift.dart';

import '../database.dart';
import '../tables.dart';

part 'settings_dao.g.dart';

abstract final class SettingKeys {
  static const targetKcal = 'target_kcal';
  static const targetProtein = 'target_protein';
}

@DriftAccessor(tables: [AppSettings, DayStatuses])
class SettingsDao extends DatabaseAccessor<AppDatabase>
    with _$SettingsDaoMixin {
  SettingsDao(super.db);

  Stream<String?> watchValue(String key) =>
      (select(appSettings)..where((t) => t.settingKey.equals(key)))
          .watchSingleOrNull()
          .map((r) => r?.settingValue);

  Future<void> setValue(String key, String? value) async {
    if (value == null) {
      await (delete(appSettings)..where((t) => t.settingKey.equals(key))).go();
      return;
    }
    await into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(settingKey: key, settingValue: value),
    );
  }

  Stream<bool> watchDayComplete(String date) =>
      (select(dayStatuses)..where((t) => t.localDate.equals(date)))
          .watchSingleOrNull()
          .map((r) => r?.isComplete ?? false);

  Future<void> setDayComplete(String date, bool value) =>
      into(dayStatuses).insertOnConflictUpdate(
        DayStatusesCompanion.insert(localDate: date, isComplete: Value(value)),
      );
}
