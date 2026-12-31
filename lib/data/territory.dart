import 'dart:math' as math;

import 'dongs.dart';
import 'geo.dart';
import 'progress.dart';

/// 내 땅 (3판, 2026-12-31): 스티커마다 반경 [territoryRadiusM] 안이 내 땅 (와드처럼)
/// 점유율 = 동 안에 들어간 내 땅 넓이 ÷ 동 넓이(넓으면 [occupancyCapKm2]로 침)
/// 겹친 땅은 한 번만 센다: 동 둘레를 4m 칸으로 나눠 원 안에 든 칸을 모아 센다
class Territory {
  static const _step = 4.0; // m
  static final _cache = <String, (String, double)>{};

  /// 점유율을 셀 때 쓰는 동 넓이 (km²)
  static double denomKm2(Dong d) => math.min(d.areaKm2, occupancyCapKm2).clamp(0.01, occupancyCapKm2);

  /// 겹치지 않게 붙였을 때 스티커 하나가 올리는 점유율 %
  static double perSticker(Dong d) => math.pi * territoryRadiusM * territoryRadiusM / 1e6 / denomKm2(d) * 100;

  /// [d] 안 내 스티커 자리들로 점유율 % (0~100). 같은 자리 목록이면 다시 세지 않는다
  static double occupancy(Dong d, List<LatLng> pts) {
    if (pts.isEmpty) return 0;
    final sig = [for (final p in pts) '${p.lat.toStringAsFixed(6)},${p.lng.toStringAsFixed(6)}'].join(';');
    final hit = _cache[d.code];
    if (hit != null && hit.$1 == sig) return hit.$2;
    final pct = (_cells(d, pts) * _step * _step / 1e6 / denomKm2(d) * 100).clamp(0.0, 100.0);
    _cache[d.code] = (sig, pct);
    return pct;
  }

  static int _cells(Dong d, List<LatLng> pts) {
    final lat0 = (d.south + d.north) / 2, lng0 = (d.west + d.east) / 2;
    final mx = 111320 * math.cos(lat0 * math.pi / 180), my = 110574.0;
    const r = territoryRadiusM, n = territoryRadiusM ~/ _step + 1;
    final seen = <int>{};
    final inside = <int, bool>{};
    for (final p in pts) {
      final cx = (p.lng - lng0) * mx, cy = (p.lat - lat0) * my;
      final ix0 = (cx / _step).floor(), iy0 = (cy / _step).floor();
      for (var ix = ix0 - n; ix <= ix0 + n; ix++) {
        for (var iy = iy0 - n; iy <= iy0 + n; iy++) {
          final x = (ix + 0.5) * _step, y = (iy + 0.5) * _step;
          if ((x - cx) * (x - cx) + (y - cy) * (y - cy) > r * r) continue;
          final key = (ix + 1000000) * 2000003 + (iy + 1000000);
          if (seen.contains(key)) continue;
          final ok = inside[key] ??= d.contains(LatLng(lat0 + y / my, lng0 + x / mx));
          if (ok) seen.add(key);
        }
      }
    }
    return seen.length;
  }
}
