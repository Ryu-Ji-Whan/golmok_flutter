import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:golmok_flutter/data/dongs.dart';
import 'package:golmok_flutter/data/geo.dart';
import 'package:golmok_flutter/data/content.dart';
import 'package:golmok_flutter/data/progress.dart';
import 'package:golmok_flutter/data/stickers.dart';
import 'package:golmok_flutter/data/streak.dart';
import 'package:golmok_flutter/data/territory.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('행정동 경계를 읽고 좌표로 동을 찾는다', () async {
    await Dongs.load();
    expect(Dongs.all.length, greaterThan(3000));
    final h = Dongs.at(const LatLng(37.2836, 127.0152))!;
    expect(h.name, '행궁동');
    expect(h.city, '수원시');
    expect(h.gu, '팔달구');
    expect(h.contains(h.center), isTrue);
    final m = Dongs.at(const LatLng(37.5560, 126.9050))!;
    expect(m.city, '서울특별시');
    expect(cityShort(m.city), '서울');
    expect(Dongs.at(const LatLng(36.0, 124.0)), isNull); // 바다
    expect(Dongs.near(const LatLng(37.2836, 127.0152), 1.5).length, greaterThan(5));
  });

  test('칭호 단계는 점유율로 (신입 0 / 순찰대 1% / 부대장 3% / 골목대장 7%)', () {
    DongStat st(double occ) => DongStat(code: 'x', stickers: 0, days: 0, occupancy: occ, perSticker: 0.28);
    expect(st(0.5).tier.name, '신입');
    expect(st(0.5).remaining, 2); // (1 - 0.5) / 0.28 → 2개
    expect(st(1.0).tier.name, '순찰대');
    expect(st(3.2).tier.name, '부대장');
    expect(st(7.0).next, isNull);
  });

  test('내 땅: 겹친 원은 한 번만 세고, 넓은 동은 2km²로 친다', () async {
    await Dongs.load();
    final h = Dongs.at(const LatLng(37.2836, 127.0152))!; // 행궁동 약 1.6km²
    expect(h.areaKm2, closeTo(1.62, 0.1));
    final one = Territory.occupancy(h, [h.center]);
    expect(one, closeTo(Territory.perSticker(h), 0.03)); // 원 하나 ≈ π·30² / 1.62km²
    expect(Territory.occupancy(h, [h.center, h.center]), closeTo(one, 1e-9)); // 같은 자리 두 개 = 하나
    final far = LatLng(h.center.lat + 0.001, h.center.lng); // 약 110m 떨어진 곳
    expect(Territory.occupancy(h, [h.center, far]), closeTo(one * 2, 0.05));
    final big = Dongs.all.firstWhere((d) => d.areaKm2 > 30);
    expect(Territory.perSticker(big), closeTo(math.pi * 900 / 1e6 / 2 * 100, 1e-6));
  });

  test('연속 출석과 출석 방패 (한 주에 한 번 빠진 하루를 막음)', () {
    final now = DateTime(2026, 12, 31); // 목요일
    String k(int back) => dayKey(now.subtract(Duration(days: back)));
    expect(Streak.of({k(0), k(1), k(2)}, now).days, 3);
    // 어제 빠짐 → 방패로 이어짐 (오늘·그저께·그 전날 = 3일)
    final a = Streak.of({k(0), k(2), k(3)}, now);
    expect(a.days, 3);
    expect(a.shieldReady, isFalse);
    // 같은 주에 두 번 빠지면 끊김 (월요일에 방패, 수요일에 끊김 → 오늘만 1일)
    expect(Streak.of({k(0), k(2), k(4)}, now).days, 1);
    // 이틀 연속 빠지면 끊김
    expect(Streak.of({k(0), k(3)}, now).days, 1);
    expect(Streak.of({k(0)}, now).shieldReady, isTrue);
    // 화·목 빠지고 수·금 출석 (오늘 = 금): 화요일에 방패를 썼으니 목요일에 끊김 → 1일
    final fri = DateTime(2027, 1, 1);
    String f(int back) => dayKey(fri.subtract(Duration(days: back)));
    expect(Streak.of({f(0), f(2), f(4), f(5)}, fri).days, 1);
    // 어제 빠지고 오늘 아직 안 옴: 끊긴 게 아님
    expect(Streak.of({k(2), k(3)}, now).days, 2);
  });

  test('스티커는 모두 한 묶음에만 들어 있다', () {
    final all = [for (final p in packs) ...p.stickers];
    expect(all.toSet().length, all.length);
    expect(all.toSet(), stickers.keys.toSet());
    expect(unlockQueue.toSet().intersection({...starterStickers, ...welcomeStickers, ...legendStickers}), isEmpty);
  });

  test('전남·광주 통합 뒤에도 광주·여수는 따로, 권역은 전라', () async {
    await Dongs.load();
    final gj = Dongs.at(const LatLng(35.1595, 126.8526))!; // 광주 시청 근처
    expect(gj.city, '광주');
    expect(regionOfCode(gj.code).id, 'jeonnam');
    final ys = Dongs.at(const LatLng(34.7604, 127.6622))!; // 여수
    expect(ys.city, '여수시');
    expect(regionOfCode(Dongs.at(const LatLng(35.1796, 129.0756))!.code).id, 'gnam'); // 부산
  });
}
