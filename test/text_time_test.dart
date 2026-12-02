import 'package:fitlog/core/text.dart';
import 'package:fitlog/core/time.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('foldTr / arama', () {
    test('Türkçe harfler katlanır', () {
      expect(foldTr('ÇORBA'), 'corba');
      expect(foldTr('İşkembe'), 'iskembe');
      expect(foldTr('IŞIK'), 'isik');
      expect(foldTr('Güveç'), 'guvec');
    });

    test('çok kelimeli sorgu', () {
      expect(matchesQuery('Mercimek Çorbası', 'corba merc'), isTrue);
      expect(matchesQuery('Bulgur Pilavı', 'pilav'), isTrue);
      expect(matchesQuery('Bulgur Pilavı', 'makarna'), isFalse);
      expect(matchesQuery('Bulgur Pilavı', '   '), isTrue);
    });

    test('Türkçe sıralama', () {
      final l = ['Zeytin', 'Çorba', 'Ayran']..sort(compareTr);
      expect(l, ['Ayran', 'Çorba', 'Zeytin']);
    });

    test('sayı parse/format', () {
      expect(parseNum('12,5'), 12.5);
      expect(parseNum(' 7 '), 7);
      expect(parseNum('abc'), isNull);
      expect(fmtNum(12.50, digits: 2), '12.5');
      expect(fmtNum(3.0, digits: 2), '3');
      expect(fmtNum(100.0, digits: 1), '100');
      expect(fmtNum(2.345), '2');
    });
  });

  group('zaman yardımcıları', () {
    test('hhmm yerel saat', () {
      expect(hhmm(DateTime.utc(2026, 12, 1, 21, 5), 180), '00:05');
    });

    test('shiftDate / dayDiff', () {
      expect(shiftDate('2026-12-31', 1), '2027-01-01');
      expect(shiftDate('2026-03-01', -1), '2026-02-28');
      expect(dayDiff('2026-12-01', '2026-12-03'), 2);
      expect(dayDiff('2026-12-03', '2026-12-01'), -2);
    });

    test('etiket önerisi', () {
      expect(suggestLabel(8), 'Kahvaltı');
      expect(suggestLabel(13), 'Öğle');
      expect(suggestLabel(16), 'Ara öğün');
      expect(suggestLabel(19), 'Akşam');
      expect(suggestLabel(23), 'Gece');
      expect(suggestLabel(2), 'Gece');
    });

    test('prettyDate / fmtDuration', () {
      expect(prettyDate('2026-12-02'), '2 Aralık Çarşamba');
      expect(prettyDate('2027-01-01'), '1 Ocak Cuma');
      expect(fmtDuration(const Duration(hours: 14, minutes: 25)), '14 sa 25 dk');
      expect(fmtDuration(const Duration(minutes: 7)), '7 dk');
    });
  });
}
