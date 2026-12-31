/// 연속 출석 (3판, 2026-12-31 사용자 결정)
/// - 하루에 한 번 앱을 켜면 출석 (marks 'attend' = '20261231')
/// - 하루를 빠지면 다시 1일부터. 단, 한 주(월~일)에 한 번은 빠진 하루를 "출석 방패"가 막아 줘서 이어진다
/// - 3·7·14·30일째에 새 스티커 (한 번씩만, marks 'streak' = '7')
library;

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
  static Streak of(Set<String> attend, DateTime now) {
    final today = _d(now);
    final todayIn = attend.contains(dayKey(today));
    var cur = todayIn ? today : today.subtract(const Duration(days: 1));
    var days = 0;
    final used = <DateTime>[];
    final weeks = <String>{};
    // 날짜를 거꾸로 짚어 가며 센다. 빠진 날은 그 주 방패가 남았고 바로 전날 출석했으면 건너뛴다
    for (var guard = 0; guard < 4000; guard++) {
      if (attend.contains(dayKey(cur))) {
        days++;
      } else {
        final prev = cur.subtract(const Duration(days: 1));
        final w = weekKey(cur);
        if (days > 0 && !weeks.contains(w) && attend.contains(dayKey(prev))) {
          weeks.add(w);
          used.add(cur);
        } else {
          break;
        }
      }
      cur = cur.subtract(const Duration(days: 1));
    }
    return Streak(days: days, shieldsUsed: used, shieldReady: !weeks.contains(weekKey(today)), attendedToday: todayIn);
  }
}
