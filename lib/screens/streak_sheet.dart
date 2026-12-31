import 'package:flutter/material.dart';

import '../data/store.dart';
import '../data/streak.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// 연속 출석 자세히: 이번 주 출석 도장, 출석 방패, 보상
Future<void> showStreakSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
      builder: (_) => const SafeArea(child: _StreakPanel()),
    );

class _StreakPanel extends StatelessWidget {
  const _StreakPanel();

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final st = s.streak;
    final now = kstNow(); // 한국 날짜 기준
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final shielded = {for (final d in st.shieldsUsed) dayKey(d)};
    const names = ['월', '화', '수', '목', '금', '토', '일'];
    final next = st.nextReward;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(child: Text('🔥', style: TextStyle(fontSize: 46, height: 1.1))),
        Center(child: Text('${st.days}일 연속 출석', style: jua(28))),
        const SizedBox(height: 4),
        Center(
          child: Text('하루에 한 번 앱을 켜면 출석이에요. 연속 출석 일수는 동네 순위 점수에도 들어가요.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: C.muted, height: 1.5)),
        ),
        const SizedBox(height: 16),
        // 이번 주 출석 도장
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Builder(builder: (_) {
                final d = monday.add(Duration(days: i));
                final k = dayKey(d);
                final done = s.attend.contains(k), shield = shielded.contains(k), today = k == dayKey(now);
                return Column(children: [
                  Text(names[i], style: TextStyle(fontSize: 12, color: today ? C.orangeText : C.muted, fontWeight: today ? FontWeight.w800 : FontWeight.w500)),
                  const SizedBox(height: 4),
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? C.orange : (shield ? C.mint : C.sand),
                      border: Border.all(color: today ? C.ink : C.line, width: today ? 2 : 1),
                    ),
                    child: Text(done ? '✓' : (shield ? '🛡️' : ''), style: TextStyle(fontSize: done ? 16 : 14, fontWeight: FontWeight.w900, color: C.white)),
                  ),
                ]);
              }),
            ),
        ]),
        const SizedBox(height: 16),
        CardBox(
          color: C.sand,
          shadow: false,
          child: Row(children: [
            Text('🛡️', style: TextStyle(fontSize: 28, color: st.shieldReady ? null : C.muted)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(st.shieldReady ? '출석 방패 1개 있어요' : '이번 주 방패를 썼어요',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                Text(st.shieldReady ? '하루를 깜빡해도 방패가 막아 줘서 연속 출석이 이어져요. 매주 월요일에 다시 생겨요.' : '다음 주 월요일에 새 방패가 생겨요. 그때까지는 하루도 빠지지 마세요!',
                    style: TextStyle(fontSize: 12, color: C.muted, height: 1.45)),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Text('연속 출석 보상', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: C.ink)),
        const SizedBox(height: 8),
        Row(children: [
          for (final e in streakRewards.entries)
            Expanded(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 3),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: s.streakMarks.contains('${e.key}') ? C.mint : (e.key == next ? C.peach : C.white),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: e.key == next ? C.orange : C.line),
                ),
                child: Column(children: [
                  Text('${e.key}일', style: jua(18)),
                  Text(s.streakMarks.contains('${e.key}') ? '받음 ✓' : '스티커 ${e.value}', style: TextStyle(fontSize: 11, color: C.muted)),
                ]),
              ),
            ),
        ]),
        if (next != null) ...[
          const SizedBox(height: 10),
          Center(child: Text('${next - st.days}일 더 오면 다음 보상!', style: TextStyle(fontSize: 13, color: C.orangeText, fontWeight: FontWeight.w700))),
        ],
      ]),
    );
  }
}
