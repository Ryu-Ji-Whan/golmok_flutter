/// 동네 리더보드 2주 주기 (서버 007 board_period()와 같은 식)
/// 한국 시간 2026-01-05(월) 0시부터 14일씩. 점수 = 들른 날 ×3 + 연속 출석 ×3 + 점유율 1%당 2점 + 걸은 거리 1km당 1점
library;

final _epoch = DateTime.utc(2026, 1, 5);

/// 한국 날짜 (시각은 버림)
DateTime kstDay(DateTime t) {
  final k = t.toUtc().add(const Duration(hours: 9));
  return DateTime.utc(k.year, k.month, k.day);
}

int boardPeriod(DateTime t) {
  final days = kstDay(t).difference(_epoch).inDays;
  return (days / 14).floor();
}

/// 그 주기 첫날 (한국 날짜)
DateTime periodStart(int p) => _epoch.add(Duration(days: p * 14));

/// 그 주기 마지막 날 (한국 날짜)
DateTime periodEnd(int p) => periodStart(p).add(const Duration(days: 13));

int boardScore({required int visits, required int streak, required double occupancy, required int meters}) =>
    visits * 3 + streak * 3 + (occupancy * 2).round() + meters ~/ 1000;
