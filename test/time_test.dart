import 'package:fitlog/core/time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const tr = 180; // UTC+3

  test('gece 00:30 önceki güne yazılır', () {
    // 2026-12-01 21:30Z = 2026-12-02 00:30 TR
    expect(logicalDate(DateTime.utc(2026, 12, 1, 21, 30), tr), '2026-12-01');
  });

  test('sabah 08:00 aynı güne yazılır', () {
    expect(logicalDate(DateTime.utc(2026, 12, 2, 5), tr), '2026-12-02');
  });

  test('rollover sınırı: 03:59 önceki gün, 04:00 yeni gün', () {
    expect(logicalDate(DateTime.utc(2026, 12, 2, 0, 59), tr), '2026-12-01');
    expect(logicalDate(DateTime.utc(2026, 12, 2, 1, 0), tr), '2026-12-02');
  });

  test('rolloverHour 0 = klasik gece yarısı', () {
    expect(
      logicalDate(DateTime.utc(2026, 12, 1, 21, 30), tr, rolloverHour: 0),
      '2026-12-02',
    );
  });

  test('ay ve yıl geçişi', () {
    // 2027-01-01 02:00 TR -> rollover ile 2026-12-31
    expect(logicalDate(DateTime.utc(2026, 12, 31, 23), tr), '2026-12-31');
  });
}
