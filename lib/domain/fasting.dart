// Yeme olayı = kalorili öğün (veya breaksFast rutini). Açlık = iki yeme
// olayı arasındaki süre. Hesap instant'larla yapılır, gün sınırı önemsiz.

class TimeSpan {
  const TimeSpan(this.start, this.end);

  final DateTime start;
  final DateTime end;

  Duration get duration => end.difference(start);
}

class FastingSummary {
  const FastingSummary({this.lastEat, this.currentFast, this.longestRecent});

  final DateTime? lastEat;
  final Duration? currentFast;

  /// `lookback` içinde biten en uzun tamamlanmış açlık (genelde gece orucu).
  final TimeSpan? longestRecent;
}

FastingSummary summarizeFasting(
  List<DateTime> eatTimes,
  DateTime now, {
  Duration lookback = const Duration(hours: 36),
}) {
  final ts = eatTimes.where((t) => !t.isAfter(now)).toList()..sort();
  if (ts.isEmpty) return const FastingSummary();

  final from = now.subtract(lookback);
  TimeSpan? best;
  for (var i = 1; i < ts.length; i++) {
    if (ts[i].isBefore(from)) continue;
    final gap = TimeSpan(ts[i - 1], ts[i]);
    if (best == null || gap.duration > best.duration) best = gap;
  }
  return FastingSummary(
    lastEat: ts.last,
    currentFast: now.difference(ts.last),
    longestRecent: best,
  );
}

/// Bir günün ilk ve son yeme olayı.
TimeSpan? eatingWindow(List<DateTime> dayEatTimes) {
  if (dayEatTimes.isEmpty) return null;
  final ts = [...dayEatTimes]..sort();
  return TimeSpan(ts.first, ts.last);
}
