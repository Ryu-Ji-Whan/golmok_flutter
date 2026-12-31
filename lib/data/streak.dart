/// 연속 출석 (3판, 2026-12-31 사용자 결정)
/// - 하루에 한 번 앱을 켜면 출석 (marks 'attend' = '20261231')
/// - 하루를 빠지면 다시 1일부터. 단, 한 주(월~일)에 한 번은 빠진 하루를 "출석 방패"가 막아 줘서 이어진다
/// - 3·7·14·30일째에 새 스티커 (한 번씩만, marks 'streak' = '7')
library;

/// 지금 한국 시각 (폰이 해외 시간대여도 출석·들른 날·걸은 거리·2주 순위는 모두 한국 날짜로 센다)
DateTime kstNow() {
  final k = DateTime.now().toUtc().add(const Duration(hours: 9));
  return DateTime(k.year, k.month, k.day, k.hour, k.minute, k.second);
}

String dayKey(DateTime t) => '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}';

DateTime _d(DateTime t) => DateTime(t.year, t.month, t.day);

/// 그 날이 든 주의 월요일 (주 구분용)
String weekKey(DateTime t) => dayKey(_d(t).subtract(Duration(days: t.weekday - 1)));

/// 보상이 있는 날
const streakRewards = {3: 1, 7: 2, 14: 2, 30: 3};

class Streak {
  const Streak({required this.days, required this.shieldsUsed, required this.shieldReady, required this.attendedToday});

  /// 연속 출석 일수 (방패로 막은 날은 세지 않음)
  final int days;

  /// 이번 연속 기록에서 방패로 막은 날들
  final List<DateTime> shieldsUsed;

  /// 이번 주 방패가 아직 남았는지
  final bool shieldReady;
  final bool attendedToday;

  /// 다음 보상 날 (없으면 null)
  int? get nextReward {
    for (final k in streakRewards.keys) {
      if (k > days) return k;
    }
    return null;
  }

  /// [attend] = 출석한 날들('20261231'), [now] = 오늘
  /// 시간 순서로 따라간다: 하루 빠지고 다음 날 다시 오면 그 주 방패를 쓴다. 이미 쓴 주면 끊김 (끊겨도 그 주는 쓴 것으로 남음)
  static Streak of(Set<String> attend, DateTime now) {
    final today = _d(now);
    final todayIn = attend.contains(dayKey(today));
    final days = [for (final k in attend) if (k.length == 8) DateTime(int.parse(k.substring(0, 4)), int.parse(k.substring(4, 6)), int.parse(k.substring(6)))]
      ..removeWhere((d) => d.isAfter(today))
      ..sort();
    if (days.isEmpty) return Streak(days: 0, shieldsUsed: const [], shieldReady: true, attendedToday: false);
    var cur = days.first.isBefore(today.subtract(const Duration(days: 800))) ? today.subtract(const Duration(days: 800)) : days.first;
    var count = 0;
    var used = <DateTime>[];
    final weeks = <String>{};
    for (; !cur.isAfter(today); cur = DateTime(cur.year, cur.month, cur.day + 1)) {
      if (attend.contains(dayKey(cur))) {
        count++;
        continue;
      }
      if (count == 0) continue;
      final next = DateTime(cur.year, cur.month, cur.day + 1);
      if (!next.isAfter(today) && !attend.contains(dayKey(next))) {
        // 이틀 연속 빠짐 (오늘이 아직이면 끊긴 게 아님)
        if (next == today) break;
        count = 0;
        used = [];
        continue;
      }
      final w = weekKey(cur);
      if (next.isAfter(today)) break; // 오늘 빠진 것: 아직 모름
      if (weeks.contains(w)) {
        count = 0;
        used = [];
        continue;
      }
      weeks.add(w);
      used.add(cur);
    }
    return Streak(days: count, shieldsUsed: used, shieldReady: !weeks.contains(weekKey(today)), attendedToday: todayIn);
  }
}
