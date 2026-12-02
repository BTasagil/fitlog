import 'package:fitlog/domain/fasting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final eats = [
    DateTime.utc(2026, 12, 1, 18), // akşam
    DateTime.utc(2026, 12, 1, 8),
    DateTime.utc(2026, 12, 1, 12),
    DateTime.utc(2026, 12, 2, 6), // ertesi sabah
  ];
  final now = DateTime.utc(2026, 12, 2, 9);

  test('kayıt yoksa boş özet', () {
    final s = summarizeFasting(const [], now);
    expect(s.lastEat, isNull);
    expect(s.currentFast, isNull);
    expect(s.longestRecent, isNull);
  });

  test('şu anki açlık ve en uzun gece açlığı', () {
    final s = summarizeFasting(eats, now);
    expect(s.lastEat, DateTime.utc(2026, 12, 2, 6));
    expect(s.currentFast, const Duration(hours: 3));
    expect(s.longestRecent!.start, DateTime.utc(2026, 12, 1, 18));
    expect(s.longestRecent!.end, DateTime.utc(2026, 12, 2, 6));
    expect(s.longestRecent!.duration, const Duration(hours: 12));
  });

  test('gelecekteki kayıtlar yok sayılır', () {
    final s = summarizeFasting([...eats, DateTime.utc(2026, 12, 2, 20)], now);
    expect(s.lastEat, DateTime.utc(2026, 12, 2, 6));
  });

  test('lookback dışındaki boşluklar sayılmaz', () {
    final s = summarizeFasting(
      eats,
      now,
      lookback: const Duration(hours: 22), // 1 Ara 11:00Z sonrası biten
    );
    // 08->12 (bitiş 12:00, içeride) 4 sa, 12->18 6 sa, 18->06 12 sa
    expect(s.longestRecent!.duration, const Duration(hours: 12));

    final s2 = summarizeFasting(
      eats.sublist(1, 3), // sadece 08 ve 12
      DateTime.utc(2026, 12, 1, 13),
      lookback: const Duration(minutes: 30),
    );
    expect(s2.longestRecent, isNull);
  });

  test('yeme penceresi', () {
    final w = eatingWindow(eats.sublist(0, 3));
    expect(w!.start, DateTime.utc(2026, 12, 1, 8));
    expect(w.end, DateTime.utc(2026, 12, 1, 18));
    expect(w.duration, const Duration(hours: 10));
    expect(eatingWindow(const []), isNull);
  });
}
