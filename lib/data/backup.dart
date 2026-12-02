import 'dart:convert';
import 'dart:io';

import 'package:cross_file/cross_file.dart';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'db/database.dart';

/// Tüm tablolar, tablo adı -> satır listesi. Yeni tablo eklenince
/// kendiliğinden dahil olur. DateTime alanları epoch milisaniye.
Future<Map<String, Object?>> buildBackup(AppDatabase db) async {
  final tables = <String, Object?>{};
  for (final t in db.allTables) {
    final rows = await db.select(t).get();
    tables[t.actualTableName] = [
      for (final r in rows) (r as DataClass).toJson(),
    ];
  }
  return {
    'app': 'fitlog',
    'schemaVersion': db.schemaVersion,
    'exportedAt': DateTime.now().toUtc().toIso8601String(),
    'tables': tables,
  };
}

Future<void> shareBackup(AppDatabase db) async {
  final data = await buildBackup(db);
  final dir = await getTemporaryDirectory();
  final stamp = DateTime.now()
      .toIso8601String()
      .substring(0, 16)
      .replaceAll(RegExp(r'[-:T]'), '');
  final file = File('${dir.path}/fitlog_backup_$stamp.json');
  await file.writeAsString(const JsonEncoder.withIndent(' ').convert(data));
  await SharePlus.instance.share(
    ShareParams(files: [XFile(file.path)], text: 'FitLog yedek'),
  );
}
