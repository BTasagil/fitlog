import 'dart:ui';

class MenuPayload {
  final String generatedAt;
  final String month;
  final List<MenuDay> days;

  MenuPayload({
    required this.generatedAt,
    required this.month,
    required this.days,
  });

  factory MenuPayload.fromJson(Map<String, dynamic> json) {
    final parsedDays = <MenuDay>[];

    if (json['days'] is List) {
      for (final e in json['days'] as List) {
        if (e is Map<String, dynamic>) parsedDays.add(MenuDay.fromJson(e));
      }
    } else if (json['menus'] is List) {
      for (final e in json['menus'] as List) {
        if (e is Map<String, dynamic>) parsedDays.add(MenuDay.fromJson(e));
      }
    } else {
      for (final entry in json.entries) {
        if (entry.value is List) {
          for (final e in entry.value as List) {
            if (e is Map<String, dynamic>) {
              parsedDays.add(MenuDay.fromJson({'source': entry.key, ...e}));
            }
          }
        }
      }
    }

    return MenuPayload(
      generatedAt: json['generated_at'] as String? ?? '',
      month: json['month'] as String? ?? '',
      days: parsedDays,
    );
  }
}

class MenuDay {
  final String date; // YYYY-MM-DD
  final String source; // 'iyte_lunch' | 'kyk_izmir_dinner'
  final List<MenuItem> items;

  MenuDay({
    required this.date,
    required this.source,
    required this.items,
  });

  factory MenuDay.fromJson(Map<String, dynamic> json) {
    final rawItems = (json['items'] as List<dynamic>? ?? []);
    return MenuDay(
      date: json['date'] as String? ?? '',
      source: json['source'] as String? ?? '',
      items: rawItems
          .map((e) => MenuItem.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class MenuItem {
  final String type; // 'single' | 'choice' | 'combo'
  final String? name;
  final int? kcal;
  final String? portion;
  final List<String> parts;
  final List<MenuItem> options;
  final String? raw;

  MenuItem({
    required this.type,
    this.name,
    this.kcal,
    this.portion,
    this.parts = const [],
    this.options = const [],
    this.raw,
  });

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      type: json['type'] as String? ?? 'single',
      name: json['name'] as String?,
      kcal: (json['kcal'] as num?)?.toInt(),
      portion: json['portion'] as String?,
      parts: (json['parts'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      options: (json['options'] as List<dynamic>? ?? [])
          .map((e) => MenuItem.fromJson(e as Map<String, dynamic>))
          .toList(),
      raw: json['raw'] as String?,
    );
  }
}

/// 0 -> 1.0, sonrasında +0.5 / -0.5 porsiyon mantığı
double stepMenuQuantity(double current, {required bool increment}) {
  if (increment) {
    if (current <= 0) return 1.0;
    return ((current * 2).round() + 1) / 2.0;
  } else {
    if (current <= 0.5) return 0.0;
    return ((current * 2).round() - 1) / 2.0;
  }
}

/// 11:30–14:00 -> İYTE Öğle, 16:00–23:00 -> KYK Akşam, diğer saatler -> null
String? activeSuggestedMenuSource(DateTime now) {
  final mins = now.hour * 60 + now.minute;
  if (mins >= 11 * 60 + 30 && mins <= 14 * 60) {
    return 'iyte_lunch';
  }
  if (mins >= 16 * 60 && mins <= 23 * 60) {
    return 'kyk_izmir_dinner';
  }
  return null;
}

/// 5 kademeli protein renk skalası (1: Beyaz -> 5: Koyu Mavi)
const List<Color> kProteinScaleColors = [
  Color(0xFFFFFFFF), // 1 - Düşük
  Color(0xFFDCEBFF), // 2 - Düşük-Orta
  Color(0xFF93C5FD), // 3 - Orta
  Color(0xFF2563EB), // 4 - Yüksek
  Color(0xFF1E3A8A), // 5 - Çok Yüksek
];

Color proteinColorForLevel(int level) =>
    kProteinScaleColors[(level.clamp(1, 5)) - 1];

Color proteinTextColorForLevel(int level) =>
    level >= 4 ? const Color(0xFFFFFFFF) : const Color(0xFF0F172A);

String _trLower(String s) =>
    s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

/// Yemek adına göre 1..5 arası protein yoğunluğu tahmini
int classifyProteinLevel(String dishName) {
  final t = _trLower(dishName);

  const level5 = [
    'tavuk', 'piliç', 'şinitzel', 'schnitzel', 'nugget',
    'balık', 'somon', 'hamsi', 'mezgit', 'alabalık', 'uskumru', 'çupra', 'levrek', 'ton ',
    'hindi', 'biftek', 'bonfile', 'kavurma', 'et sote', 'tas kebabı',
    'orman kebabı', 'çökertme', 'iskender', 'kuzu', 'dana', 'ciğer',
    'pirzola', 'baget', 'kanat', 'göğüs', 'şiş', 'tantuni', 'döner',
  ];
  for (final k in level5) {
    if (t.contains(k)) return 5;
  }

  const level4 = [
    'köfte', 'kıymalı', 'etli', 'sucuk', 'pastırma', 'yumurta',
    'menemen', 'omlet', 'karnıyarık', 'musakka', 'hünkar', 'ali nazik',
    'mantı', 'lahmacun', 'kuşbaşı', 'beğendi',
  ];
  for (final k in level4) {
    if (t.contains(k)) return 4;
  }

  final isSideOrSoup = t.contains('çorba') || t.contains('pilav') || t.contains('makarna');
  if (!isSideOrSoup) {
    const level3 = [
      'kuru fasulye', 'fasulye', 'nohut', 'mercimek', 'barbunya',
      'börülce', 'peynir', 'kaşar', 'lor', 'dolma', 'sarma', 'güveç',
    ];
    for (final k in level3) {
      if (t.contains(k)) return 3;
    }
  }

  const level2 = [
    'yoğurt', 'ayran', 'cacık', 'kefir', 'sütlaç', 'muhallebi',
    'kazandibi', 'keşkül', 'puding', 'börek', 'poğaça',
    'mercimek çorba', 'tarhana', 'yayla çorba', 'nohutlu',
  ];
  for (final k in level2) {
    if (t.contains(k)) return 2;
  }

  return 1;
}

/// Bir günün takvim kutusu için en yüksek protein seviyesi (1..5)
int dayProteinLevel(MenuDay day) {
  var maxLevel = 1;
  void check(String? name) {
    if (name == null || name.isEmpty) return;
    final lvl = classifyProteinLevel(name);
    if (lvl > maxLevel) maxLevel = lvl;
  }

  for (final item in day.items) {
    if (item.type == 'choice') {
      for (final opt in item.options) {
        if (opt.type == 'combo') {
          for (final p in opt.parts) {
            check(p);
          }
        } else {
          check(opt.name);
        }
      }
    } else if (item.type == 'combo') {
      for (final p in item.parts) {
        check(p);
      }
    } else {
      check(item.name);
    }
  }
  return maxLevel;
}