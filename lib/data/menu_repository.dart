import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../domain/menu_models.dart';

class MenuRepository {
  static const String rawJsonUrl =
      'https://raw.githubusercontent.com/BTasagil/fitlog/main/scraper/output/latest.json';

  Future<File> _cacheFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/menus_cache.json');
  }

  Future<MenuPayload> fetchMenus({bool forceRefresh = false}) async {
    final cache = await _cacheFile();

    if (!forceRefresh && await cache.exists()) {
      try {
        final cachedText = await cache.readAsString();
        final payload = MenuPayload.fromJson(
          jsonDecode(cachedText) as Map<String, dynamic>,
        );
        final now = DateTime.now();
        final currentMonth =
            '${now.year}-${now.month.toString().padLeft(2, '0')}';
        if (payload.month == currentMonth && payload.days.isNotEmpty) {
          debugPrint('[MenuRepo] Önbellekten yüklendi: ${payload.days.length} gün');
          return payload;
        }
      } catch (e) {
        debugPrint('[MenuRepo] Önbellek okunamadı: $e');
      }
    }

    try {
      debugPrint('[MenuRepo] İndiriliyor: $rawJsonUrl');
      final res = await http
          .get(Uri.parse(rawJsonUrl), headers: {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 8));
      debugPrint('[MenuRepo] HTTP ${res.statusCode}, boyut=${res.bodyBytes.length}');

      if (res.statusCode == 200) {
        final body = utf8.decode(res.bodyBytes);
        final payload =
            MenuPayload.fromJson(jsonDecode(body) as Map<String, dynamic>);
        debugPrint('[MenuRepo] Ayrıştırılan gün sayısı: ${payload.days.length}');
        if (payload.days.isNotEmpty) {
          await cache.writeAsString(body);
        }
        return payload;
      }
      throw Exception('Sunucu hatası: HTTP ${res.statusCode}');
    } catch (e) {
      debugPrint('[MenuRepo] İndirme hatası: $e');
      if (await cache.exists()) {
        final cachedText = await cache.readAsString();
        final payload = MenuPayload.fromJson(
          jsonDecode(cachedText) as Map<String, dynamic>,
        );
        if (payload.days.isNotEmpty) return payload;
      }
      rethrow;
    }
  }
}