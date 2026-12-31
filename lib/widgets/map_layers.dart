import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/progress.dart';
import '../data/store.dart';
import 'cartoon_map.dart';

/// 지도 표시: 내가 붙인 스티커 + 친구가 보낸 스티커(점선·From)
List<MapMark> buildMarks(AppStore s) => [
      for (final sp in s.spots)
        MapMark(id: sp.id, pos: sp.pos, sticker: sp.stickerId, kind: sp.isGift ? 'gift' : 'spot', label: sp.title, from: sp.fromName),
    ];

/// 지도에 그릴 동네: 해금한 동 전부 + [around] 근처 [km] 안의 잠긴 동 + 지금 서 있는 동
List<MapRegion> buildRegions(AppStore s, {LatLng? around, double km = 1.6}) {
  final list = <String, Dong>{};
  for (final d in s.unlockedDongs) {
    list[d.code] = d;
  }
  final p = around ?? s.center;
  for (final d in Dongs.near(p, km)) {
    list.putIfAbsent(d.code, () => d);
  }
  final here = s.currentDong;
  if (here != null) list.putIfAbsent(here.code, () => here);
  return [
    for (final d in list.values) _region(s, d, here?.code == d.code),
  ];
}

MapRegion _region(AppStore s, Dong d, bool here) {
  final open = s.isUnlocked(d.code);
  final st = open ? s.statOf(d.code) : null;
  return MapRegion(
    id: d.code,
    name: d.name,
    rings: d.ringsLngLat(),
    center: d.center,
    open: open,
    clear: open ? 1 : 0,
    tier: st?.tierIndex,
    here: here,
    label: st?.tier.name ?? '',
    pct: st == null ? null : pctText(st.occupancy),
  );
}

/// 내 땅: 해금한 동에 붙인 내 스티커 자리 (반경 [territoryRadiusM])
List<LatLng> buildTerritory(AppStore s) => [
      for (final sp in s.spots)
        if (!sp.isGift && sp.dong != null && s.isUnlocked(sp.dong!)) sp.pos,
    ];

/// 1등 골목대장이 세운 랜드마크 (그 동네를 보는 사람 모두에게 보임)
List<Map<String, Object>> buildKings(AppStore s) => [
      for (final k in s.kings.values)
        if (k.placed)
          {
            'id': k.dong,
            'name': k.nickname,
            'title': k.title ?? '',
            'sticker': k.sticker!,
            'lng': k.pos!.lng,
            'lat': k.pos!.lat,
            'me': k.isMe,
          },
    ];

/// 지도 효과: 내 땅(와드, 늘 켜짐 — 해금한 동은 흐리고 스티커 둘레 30m만 밝음) + 날씨
Future<void> syncEffects(MapHandle map, AppStore s, {bool territory = true}) async {
  await map.setTerritory(territory, buildTerritory(s), territoryRadiusM);
  await map.setWeather(s.weatherOn ? s.weather?.toJson() : null);
}

/// 지도에 세울 랜드마크: 획득한 것만 (입체 그림). 아직인 것은 랜드마크 도감에서
List<Map<String, Object>> buildLandmarks(AppStore s) => [
      for (final l in landmarks)
        if (s.landmarksDone.contains(l.id)) {'id': l.id, 'name': l.name, 'art': l.art ?? 'unknown', 'lng': l.pos.lng, 'lat': l.pos.lat},
    ];

/// 지도 하나에 동네·스티커·랜드마크·내 위치를 한 번에 올린다
Future<void> syncLocalMap(MapHandle map, AppStore s, {LatLng? around}) async {
  await map.setRegions(buildRegions(s, around: around));
  await map.setMarks(buildMarks(s));
  await map.setLandmarks(buildLandmarks(s));
  await map.setKings(buildKings(s));
  await map.setMe(s.center);
  await syncEffects(map, s);
}

/// 받침(이/가) 붙이기: "행궁동이", "부산이" / "서울이" …
String iGa(String word) => _josa(word, '이', '가');
String eulReul(String word) => _josa(word, '을', '를');
String eunNeun(String word) => _josa(word, '은', '는');

String _josa(String w, String withBatchim, String without) {
  if (w.isEmpty) return w;
  final c = w.codeUnitAt(w.length - 1);
  if (c < 0xAC00 || c > 0xD7A3) return '$w$withBatchim';
  return (c - 0xAC00) % 28 == 0 ? '$w$without' : '$w$withBatchim';
}

/// 작은 진행 막대
class TierBar extends StatelessWidget {
  const TierBar(this.value, {super.key, this.color, this.bg, this.height = 8});
  final double value;
  final Color? color, bg;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(value: value, minHeight: height, color: color, backgroundColor: bg),
      );
}
