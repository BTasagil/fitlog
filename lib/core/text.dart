/// Türkçe arama için: küçük harf + aksan katlama (Ç->c, İ/ı->i ...).
/// Dart'ın toLowerCase'i locale bilmiyor ('I' -> 'i'), o yüzden elle.
String foldTr(String s) {
  final b = StringBuffer();
  for (final r in s.runes) {
    final c = String.fromCharCode(r);
    b.write(switch (c) {
      'İ' || 'I' || 'ı' => 'i',
      'Ç' || 'ç' => 'c',
      'Ğ' || 'ğ' => 'g',
      'Ö' || 'ö' => 'o',
      'Ş' || 'ş' => 's',
      'Ü' || 'ü' => 'u',
      _ => c.toLowerCase(),
    });
  }
  return b.toString().trim();
}

/// Sorgudaki her kelime isimde geçiyorsa eşleşir ("corba merc" -> Mercimek Çorbası).
bool matchesQuery(String name, String query) {
  final n = foldTr(name);
  final words = foldTr(query).split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
  return words.every(n.contains);
}

int compareTr(String a, String b) => foldTr(a).compareTo(foldTr(b));

/// "12,5" de kabul edilir.
double? parseNum(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

String fmtNum(double v, {int digits = 0}) {
  final s = v.toStringAsFixed(digits);
  return digits > 0 ? s.replaceAll(RegExp(r'\.?0+$'), '') : s;
}
