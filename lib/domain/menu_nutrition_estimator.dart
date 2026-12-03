import 'menu_models.dart';

class DishNutrition {
  const DishNutrition({
    required this.kcal,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.isEstimatedKcal,
  });

  final int kcal;
  final double protein;
  final double carbs;
  final double fat;
  final bool isEstimatedKcal;
}

class _MacroRule {
  const _MacroRule(this.keywords, this.kcal, this.protein, this.carbs, this.fat);
  final List<String> keywords;
  final int kcal;
  final double protein;
  final double carbs;
  final double fat;
}

String _trLower(String s) =>
    s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().trim();

/// Menüdeki içme suyu kalemlerini tespit eder (çorba / meyve suyu hariç)
bool isWaterMenuItem(String? name) {
  if (name == null) return false;
  final t = _trLower(name)
      .replaceAll(RegExp(r'[\(\)\[\],.\-]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  if (t == 'su' || t == 'pet su' || t == 'içme suyu' || t == 'kapalı su') {
    return true;
  }
  if (RegExp(r'^\d+([.,]\d+)?\s*(ml|lt|l)\s*su$').hasMatch(t)) return true;
  if (RegExp(r'^su\s*\d+([.,]\d+)?\s*(ml|lt|l)$').hasMatch(t)) return true;
  return false;
}

bool _isExcludedFromMainDish(String t) {
  const excluded = [
    'çorba', 'ezogelin', 'tarhana', 'yayla',
    'salata', 'cacık', 'yoğurt', 'ayran', 'kefir', 'komposto', 'hoşaf',
    'turşu', 'söğüş', 'piyaz', 'haydari', 'şalgam', 'meyve suyu', 'limonata',
    'soda', 'maden suyu', 'ekmek', 'lavaş', 'roll', 'somun',
    'tatlı', 'sütlaç', 'muhallebi', 'kazandibi', 'keşkül', 'puding',
    'trileçe', 'supangle', 'magnolia', 'profiterol', 'güllaç', 'baklava',
    'tulumba', 'revani', 'şekerpare', 'kemalpaşa', 'kadayıf', 'helva',
    'lokma', 'kalburabastı', 'kek', 'pasta', 'brownie', 'ekler', 'kurabiye',
    'tavuk göğsü tatlı', 'yalancı tavuk göğsü',
    'muz', 'elma', 'portakal', 'mandalina', 'armut', 'üzüm', 'karpuz',
    'kavun', 'çilek', 'şeftali', 'erik', 'nar', 'kivi', 'meyve',
    'pilav', 'makarna', 'spagetti', 'penne', 'erişte', 'kuskus', 'noodle',
    'bulgur', 'püre', 'soğan halkası', 'patates kızartma', 'börek', 'poğaça',
  ];
  return excluded.any(t.contains);
}

bool _isMainDishName(String? name) {
  if (name == null || name.trim().isEmpty) return false;
  final t = _trLower(name);
  if (isWaterMenuItem(name) || _isExcludedFromMainDish(t)) return false;

  const mainKeywords = [
    'köfte', 'tavuk', 'piliç', 'hindi', 'balık', 'somon', 'hamsi', 'mezgit',
    'levrek', 'çupra', 'alabalık', 'uskumru', 'palamut', 'kavurma', 'kebap',
    'sote', 'dana', 'kuzu', 'biftek', 'bonfile', 'döner', 'iskender', 'ciğer',
    'tandır', 'hünkar', 'ali nazik', 'pirzola', 'baget', 'kanat', 'haşlama',
    'ızgara', 'şinitzel', 'schnitzel', 'nugget', 'kordon', 'pane', 'rosto',
    'karnıyarık', 'musakka', 'etli', 'kıymalı', 'kuşbaşı', 'fasulye', 'nohut',
    'barbunya', 'börülce', 'bakla', 'türlü', 'güveç', 'ıspanak', 'pırasa',
    'kabak', 'patlıcan', 'karnabahar', 'brokoli', 'semizotu', 'bamya',
    'kereviz', 'enginar', 'şakşuka', 'bezelye', 'oturtma', 'dolma', 'sarma',
    'mücver', 'mantı', 'lahmacun', 'yahni', 'kapama', 'buğulama', 'tantuni',
    'fajita', 'patates yemeği', 'yeşil mercimek', 'mercimek yemeği',
    'menemen', 'omlet', 'yumurta', 'fırın', 'beğendi',
  ];
  return mainKeywords.any(t.contains);
}

bool _isMainDishItem(MenuItem item) {
  if (item.type == 'combo') {
    return item.parts.any(_isMainDishName);
  }
  if (item.type == 'choice') {
    return item.options.isNotEmpty && item.options.every(_isMainDishItem);
  }
  return _isMainDishName(item.name);
}

MenuItem? _stripWater(MenuItem item) {
  if (item.type == 'choice') {
    final opts = <MenuItem>[];
    for (final o in item.options) {
      final cleaned = _stripWater(o);
      if (cleaned != null) opts.add(cleaned);
    }
    if (opts.isEmpty) return null;
    if (opts.length == 1) return opts.first;
    return MenuItem(type: 'choice', options: opts, raw: item.raw);
  }
  if (item.type == 'combo') {
    final parts = item.parts.where((p) => !isWaterMenuItem(p)).toList();
    if (parts.isEmpty) return null;
    if (parts.length == 1) {
      return MenuItem(type: 'single', name: parts.first, kcal: item.kcal);
    }
    return MenuItem(type: 'combo', parts: parts, kcal: item.kcal, raw: item.raw);
  }
  if (isWaterMenuItem(item.name)) return null;
  return item;
}

/// Suyu temizler ve ana yemekleri tek bir grup kartında birleştirir.
List<MenuItem> normalizeMenuItems(MenuDay day) {
  final cleaned = <MenuItem>[];
  for (final item in day.items) {
    final c = _stripWater(item);
    if (c != null) cleaned.add(c);
  }

  final mainOptions = <MenuItem>[];
  int? firstMainIndex;

  for (var i = 0; i < cleaned.length; i++) {
    final it = cleaned[i];
    if (_isMainDishItem(it)) {
      firstMainIndex ??= i;
      if (it.type == 'choice') {
        mainOptions.addAll(it.options);
      } else {
        mainOptions.add(it);
      }
    }
  }

  if (mainOptions.length <= 1 || firstMainIndex == null) {
    return cleaned;
  }

  final result = <MenuItem>[];
  var insertedMains = false;
  for (var i = 0; i < cleaned.length; i++) {
    final it = cleaned[i];
    if (_isMainDishItem(it)) {
      if (!insertedMains) {
        result.add(MenuItem(type: 'choice', options: mainOptions));
        insertedMains = true;
      }
      continue;
    }
    result.add(it);
  }
  return result;
}

/// Standart 1 yemekhane/KYK porsiyonu için kural listesi (özelden genele sıralı)
const List<_MacroRule> _rules = [
  _MacroRule(['500 ml su', 'pet su', 'içme suyu'], 0, 0, 0, 0),
  _MacroRule(['şalgam', 'maden suyu', 'soda'], 15, 0, 3, 0),
  _MacroRule(['ayran'], 75, 4, 5, 4),
  _MacroRule(['kefir'], 110, 6, 9, 5),
  _MacroRule(['komposto', 'hoşaf', 'limonata', 'meyve suyu', 'vişne suyu', 'şeftali suyu'], 110, 0.5, 27, 0),

  _MacroRule(['tavuk suyu', 'tavuklu çorba', 'tavuk çorba'], 130, 8, 14, 4),
  _MacroRule(['mercimek çorba', 'ezogelin'], 140, 7, 21, 3),
  _MacroRule(['yayla çorba', 'yoğurt çorba', 'düğün çorba'], 145, 6, 18, 5),
  _MacroRule(['tarhana'], 135, 5, 21, 3),
  _MacroRule(['işkembe', 'kelle paça', 'paça çorba'], 190, 14, 6, 12),
  _MacroRule(['çorba'], 120, 4, 18, 3.5),

  _MacroRule(['tavuk göğsü tatlı', 'yalancı tavuk göğsü', 'kazandibi', 'sütlaç', 'muhallebi', 'keşkül', 'puding', 'trileçe', 'supangle', 'magnolia', 'profiterol', 'güllaç'], 250, 6, 38, 8),
  _MacroRule(['baklava', 'tulumba', 'revani', 'şekerpare', 'kemalpaşa', 'kadayıf', 'helva', 'lokma', 'kalburabastı', 'kek', 'pasta', 'brownie', 'tatlı', 'ekler', 'kurabiye'], 320, 4, 48, 12),

  _MacroRule(['muz'], 105, 1.3, 27, 0.3),
  _MacroRule(['elma', 'portakal', 'mandalina', 'armut', 'üzüm', 'karpuz', 'kavun', 'çilek', 'şeftali', 'erik', 'nar', 'kivi', 'meyve'], 75, 1, 18, 0.3),

  _MacroRule(['tavuklu salata', 'ton balıklı salata'], 220, 20, 10, 11),
  _MacroRule(['piyaz'], 190, 10, 22, 6),
  _MacroRule(['çiğ köfte'], 240, 7, 38, 7),
  _MacroRule(['yoğurt', 'cacık', 'haydari', 'süzme'], 115, 6, 9, 6),
  _MacroRule(['salata', 'turşu', 'söğüş', 'ezme', 'köz'], 65, 2, 8, 3),

  _MacroRule(['çeyrek ekmek'], 160, 5, 32, 1),
  _MacroRule(['lavaş'], 170, 5, 34, 1.5),
  _MacroRule(['ekmek', 'roll', 'somun'], 140, 4.5, 28, 1),
  _MacroRule(['soğan halkası', 'patates kızartma', 'elma dilim', 'kroket'], 220, 3, 28, 11),
  _MacroRule(['patates püresi', 'püre'], 180, 4, 26, 7),
  _MacroRule(['lahmacun', 'kıymalı pide', 'etli ekmek', 'pizza'], 360, 16, 42, 14),
  _MacroRule(['mantı'], 380, 15, 52, 12),
  _MacroRule(['börek', 'gözleme', 'poğaça', 'pide', 'simit', 'açma'], 310, 11, 36, 13),

  _MacroRule(['tavuklu pilav'], 340, 16, 48, 9),
  _MacroRule(['nohutlu pilav'], 290, 8, 48, 7),
  _MacroRule(['kıymalı makarna', 'bolonez'], 340, 15, 44, 11),
  _MacroRule(['bulgur', 'firik', 'siyez'], 230, 6.5, 39, 5),
  _MacroRule(['makarna', 'spagetti', 'penne', 'erişte', 'kuskus', 'noodle', 'fettuccine'], 270, 8.5, 46, 5.5),
  _MacroRule(['pilav', 'şehriyeli', 'pirinç'], 260, 5, 45, 6.5),

  _MacroRule(['tavuk göğüs', 'ızgara tavuk', 'tavuk şiş', 'tavuk külbastı', 'piliç ızgara', 'tavuk haşlama'], 250, 32, 3, 10),
  _MacroRule(['tavuk şinitzel', 'schnitzel', 'çıtır tavuk', 'nugget', 'kordon blö', 'pane'], 360, 26, 22, 18),
  _MacroRule(['tavuk pirzola', 'tavuk but', 'baget', 'tavuk kanat', 'fırın tavuk', 'piliç çevirme', 'piliç topkapı'], 310, 28, 6, 19),
  _MacroRule(['tavuk', 'piliç'], 290, 28, 10, 15),
  _MacroRule(['hindi'], 250, 32, 4, 11),
  _MacroRule(['somon', 'levrek', 'çupra', 'alabalık', 'uskumru', 'hamsi', 'mezgit', 'palamut', 'ton ', 'balık'], 290, 28, 6, 17),
  _MacroRule(['fellah köfte'], 270, 7, 44, 7),
  _MacroRule(['kavurma', 'tas kebabı', 'orman kebabı', 'çökertme', 'et sote', 'dana', 'kuzu', 'biftek', 'bonfile', 'döner', 'iskender', 'ciğer', 'tandır', 'hünkar', 'ali nazik', 'kebap'], 360, 28, 12, 22),
  _MacroRule(['köfte'], 330, 22, 14, 20),
  _MacroRule(['karnıyarık', 'musakka', 'etli', 'kıymalı', 'kuşbaşı', 'sucuk', 'pastırma'], 290, 16, 16, 18),

  _MacroRule(['yumurta', 'omlet', 'menemen'], 180, 12, 5, 12),
  _MacroRule(['kuru fasulye', 'nohut', 'mercimek', 'barbunya', 'börülce', 'bakla'], 260, 13, 36, 7),
  _MacroRule(['dolma', 'sarma'], 230, 7, 28, 10),
  _MacroRule(['bezelye'], 210, 8, 24, 9),
  _MacroRule(['mücver'], 240, 7, 20, 14),
  _MacroRule(['türlü', 'güveç', 'ıspanak', 'pırasa', 'kabak', 'patlıcan', 'taze fasulye', 'karnabahar', 'brokoli', 'semizotu', 'bamya', 'kereviz', 'enginar', 'şakşuka', 'patates'], 170, 5, 18, 9),
];

DishNutrition estimateDishNutrition(String dishName, {int? officialKcal}) {
  final t = _trLower(dishName);

  int estKcal = 200;
  double estP = 7;
  double estC = 24;
  double estF = 8;

  if (isWaterMenuItem(dishName)) {
    estKcal = 0;
    estP = 0;
    estC = 0;
    estF = 0;
  } else {
    for (final r in _rules) {
      if (r.keywords.any(t.contains)) {
        estKcal = r.kcal;
        estP = r.protein;
        estC = r.carbs;
        estF = r.fat;
        break;
      }
    }
  }

  if (officialKcal != null && officialKcal > 0) {
    final scale = estKcal > 0 ? (officialKcal / estKcal).clamp(0.65, 1.45) : 1.0;
    return DishNutrition(
      kcal: officialKcal,
      protein: double.parse((estP * scale).toStringAsFixed(1)),
      carbs: double.parse((estC * scale).toStringAsFixed(1)),
      fat: double.parse((estF * scale).toStringAsFixed(1)),
      isEstimatedKcal: false,
    );
  }

  return DishNutrition(
    kcal: estKcal,
    protein: estP,
    carbs: estC,
    fat: estF,
    isEstimatedKcal: true,
  );
}

({int kcal, double protein}) menuDayTotals(MenuDay day) {
  final items = normalizeMenuItems(day);
  var kcal = 0;
  var protein = 0.0;

  ({int kcal, double protein}) evalItem(MenuItem item) {
    if (item.type == 'combo') {
      var cKcal = 0;
      var cP = 0.0;
      for (final part in item.parts) {
        final n = estimateDishNutrition(part);
        cKcal += n.kcal;
        cP += n.protein;
      }
      return (kcal: cKcal, protein: cP);
    }
    final n = estimateDishNutrition(item.name ?? '', officialKcal: item.kcal);
    return (kcal: n.kcal, protein: n.protein);
  }

  for (final item in items) {
    if (item.type == 'choice' && item.options.isNotEmpty) {
      var best = evalItem(item.options.first);
      for (final opt in item.options.skip(1)) {
        final cand = evalItem(opt);
        if (cand.protein > best.protein) best = cand;
      }
      kcal += best.kcal;
      protein += best.protein;
    } else {
      final res = evalItem(item);
      kcal += res.kcal;
      protein += res.protein;
    }
  }

  return (kcal: kcal, protein: protein);
}

/// İki öğün toplamı (İYTE + KYK) için 1..5 renk seviyesi
int dailyTotalProteinLevel(double totalProteinGrams) {
  if (totalProteinGrams >= 80) return 5;
  if (totalProteinGrams >= 65) return 4;
  if (totalProteinGrams >= 50) return 3;
  if (totalProteinGrams >= 35) return 2;
  return 1;
}

/// Tek öğün (sadece İYTE veya sadece KYK) için 1..5 renk seviyesi
int singleMealProteinLevel(double mealProteinGrams) {
  if (mealProteinGrams >= 42) return 5;
  if (mealProteinGrams >= 34) return 4;
  if (mealProteinGrams >= 26) return 3;
  if (mealProteinGrams >= 18) return 2;
  return 1;
}

/// Tek yemek nokta rengi seviyesi (1..5)
int dishProteinLevel(double dishProteinGrams) {
  if (dishProteinGrams >= 25) return 5;
  if (dishProteinGrams >= 16) return 4;
  if (dishProteinGrams >= 10) return 3;
  if (dishProteinGrams >= 5) return 2;
  return 1;
}