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
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

int currentTzOffsetMin() => DateTime.now().timeZoneOffset.inMinutes;

String todayLogical() => logicalDate(DateTime.now(), currentTzOffsetMin());
