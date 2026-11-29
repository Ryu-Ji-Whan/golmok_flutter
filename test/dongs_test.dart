import 'package:flutter_test/flutter_test.dart';
import 'package:golmok_flutter/data/dongs.dart';
import 'package:golmok_flutter/data/geo.dart';
import 'package:golmok_flutter/data/content.dart';
import 'package:golmok_flutter/data/progress.dart';
import 'package:golmok_flutter/data/stickers.dart';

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

  test('칭호 단계와 남은 점수', () {
    expect(DongStat(code: 'x', stickers: 0, days: 1).tier.name, '초보');
    final s = DongStat(code: 'x', stickers: 3, days: 2);
    expect(s.tier.name, '여행자');
    expect(s.remaining, 10);
    expect(DongStat(code: 'x', stickers: 30, days: 5).next, isNull);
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
