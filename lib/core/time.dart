/// Gün sınırı gece yarısı değil, `rolloverHour` (varsayılan 04:00).
/// 00:30'da yenen yemek önceki günün toplamına yazılır.
const int kDefaultRolloverHour = 4;

String logicalDate(
  DateTime instant,
  int tzOffsetMin, {
  int rolloverHour = kDefaultRolloverHour,
}) {
  final shifted = instant
      .toUtc()
      .add(Duration(minutes: tzOffsetMin - rolloverHour * 60));
  return ymd(shifted);
}

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${_p2(d.month)}-${_p2(d.day)}';

String _p2(int v) => v.toString().padLeft(2, '0');

int currentTzOffsetMin() => DateTime.now().timeZoneOffset.inMinutes;

String todayLogical() => logicalDate(DateTime.now(), currentTzOffsetMin());

/// Alanları (hour, minute...) yerel duvar saatini gösteren bir UTC DateTime.
DateTime wallClock(DateTime instant, int tzOffsetMin) =>
    instant.toUtc().add(Duration(minutes: tzOffsetMin));

String hhmm(DateTime instant, int tzOffsetMin) {
  final w = wallClock(instant, tzOffsetMin);
  return '${_p2(w.hour)}:${_p2(w.minute)}';
}

DateTime _parseYmd(String s) => DateTime.parse('${s}T00:00:00Z');

String shiftDate(String date, int days) =>
    ymd(_parseYmd(date).add(Duration(days: days)));

int dayDiff(String from, String to) =>
    _parseYmd(to).difference(_parseYmd(from)).inDays;

const kMealLabels = ['Kahvaltı', 'Öğle', 'Ara öğün', 'Akşam', 'Gece'];

String suggestLabel(int hour) {
  if (hour >= 4 && hour <= 10) return 'Kahvaltı';
  if (hour >= 11 && hour <= 15) return 'Öğle';
  if (hour >= 16 && hour <= 17) return 'Ara öğün';
  if (hour >= 18 && hour <= 21) return 'Akşam';
  return 'Gece';
}

const _months = [
  'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
  'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık',
];
const _weekdays = [
  'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar',
];

String prettyDate(String date) {
  final d = _parseYmd(date);
  return '${d.day} ${_months[d.month - 1]} ${_weekdays[d.weekday - 1]}';
}

String fmtDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes % 60;
  return h > 0 ? '$h sa $m dk' : '$m dk';
}
