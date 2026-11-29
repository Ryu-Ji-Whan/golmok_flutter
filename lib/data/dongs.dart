import 'dart:convert';
import 'dart:io' show gzip;
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

import 'geo.dart';

/// 행정동 하나 (예: 수원시 팔달구 행궁동)
/// 경계는 앱에 들어 있는 assets/data/dong.json.gz (통계청 SGIS 행정동 경계, tool/build_dong.py 로 만듦)
class Dong {
  Dong(this.code, this.name, this.city, this.gu, this.rings) {
    var w = 999.0, s = 999.0, e = -999.0, n = -999.0;
    for (final r in rings) {
      for (final p in r) {
        if (p.lng < w) w = p.lng;
        if (p.lng > e) e = p.lng;
        if (p.lat < s) s = p.lat;
        if (p.lat > n) n = p.lat;
      }
    }
    west = w;
    south = s;
    east = e;
    north = n;
  }

  /// 행정동 코드 (10자리)
  final String code;

  /// 동 이름 (행궁동)
  final String name;

  /// 시 (수원시 / 서울특별시 / 제주시 …) — 추억 앨범을 나누는 단위
  final String city;

  /// 구 (팔달구, 없으면 '')
  final String gu;

  /// 바깥 경계 링들 (섬이 있으면 여러 개)
  final List<List<LatLng>> rings;

  late final double west, south, east, north;

  String get fullName => [cityShort(city), gu, name].where((x) => x.isNotEmpty).join(' ');

  /// 가장 큰 링의 무게중심 (자물쇠·이름표 자리)
  late final LatLng center = () {
    var best = rings.first;
    var bestA = 0.0;
    for (final r in rings) {
      final a = _area(r).abs();
      if (a > bestA) {
        bestA = a;
        best = r;
      }
    }
    var cx = 0.0, cy = 0.0, a2 = 0.0;
    for (var i = 0; i < best.length - 1; i++) {
      final p = best[i], q = best[i + 1];
      final c = p.lng * q.lat - q.lng * p.lat;
      a2 += c;
      cx += (p.lng + q.lng) * c;
      cy += (p.lat + q.lat) * c;
    }
    if (a2.abs() < 1e-12) return LatLng((south + north) / 2, (west + east) / 2);
    return LatLng(cy / (3 * a2), cx / (3 * a2));
  }();

  bool contains(LatLng p) {
    if (p.lng < west || p.lng > east || p.lat < south || p.lat > north) return false;
    for (final r in rings) {
      if (_inRing(r, p)) return true;
    }
    return false;
  }

  /// 지도(WebView)에 보낼 모양: [[[경도, 위도], ...], ...]
  List<List<List<double>>> ringsLngLat() => [
        for (final r in rings) [for (final p in r) p.toLngLat()],
      ];

  static double _area(List<LatLng> r) {
    var s = 0.0;
    for (var i = 0; i < r.length - 1; i++) {
      s += r[i].lng * r[i + 1].lat - r[i + 1].lng * r[i].lat;
    }
    return s / 2;
  }

  static bool _inRing(List<LatLng> r, LatLng p) {
    var inside = false;
    for (var i = 0, j = r.length - 1; i < r.length; j = i++) {
      final a = r[i], b = r[j];
      if ((a.lat > p.lat) != (b.lat > p.lat) && p.lng < (b.lng - a.lng) * (p.lat - a.lat) / (b.lat - a.lat) + a.lng) {
        inside = !inside;
      }
    }
    return inside;
  }
}

/// "서울특별시" → "서울", "수원시"는 그대로
String cityShort(String city) {
  for (final suf in ['특별자치시', '특별시', '광역시']) {
    if (city.endsWith(suf)) return city.substring(0, city.length - suf.length);
  }
  return city;
}

/// 전국 행정동 목록. 앱을 켤 때 한 번 읽는다.
class Dongs {
  static final Map<String, Dong> _byCode = {};
  static List<Dong> _all = const [];
  static String source = '';

  static bool get loaded => _all.isNotEmpty;
  static List<Dong> get all => _all;

  static Future<void> load() async {
    if (loaded) return;
    final bytes = await rootBundle.load('assets/data/dong.json.gz');
    final raw = gzip.decode(bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes));
    final data = jsonDecode(utf8.decode(raw)) as Map<String, dynamic>;
    source = data['src'] as String? ?? '';
    final out = <Dong>[];
    for (final row in data['d'] as List) {
      final r = row as List;
      final rings = <List<LatLng>>[];
      for (final enc in r[4] as List) {
        final e = (enc as List).cast<int>();
        var x = e[0], y = e[1];
        final pts = <LatLng>[LatLng(y / 1e5, x / 1e5)];
        for (var i = 2; i + 1 < e.length; i += 2) {
          x += e[i];
          y += e[i + 1];
          pts.add(LatLng(y / 1e5, x / 1e5));
        }
        rings.add(pts);
      }
      final d = Dong(r[0] as String, r[1] as String, r[2] as String, r[3] as String, rings);
      out.add(d);
      _byCode[d.code] = d;
    }
    _all = out;
  }

  static Dong? byCode(String? code) => code == null ? null : _byCode[code];

  /// p가 들어 있는 동 (바다 위 등 없으면 null)
  static Dong? at(LatLng p) {
    for (final d in _all) {
      if (d.contains(p)) return d;
    }
    return null;
  }

  /// p에서 [km] 안쪽에 걸친 동들
  static List<Dong> near(LatLng p, double km) {
    final dLat = km / 111.32;
    final dLng = km / (111.32 * math.cos(p.lat * math.pi / 180));
    return [
      for (final d in _all)
        if (d.east >= p.lng - dLng && d.west <= p.lng + dLng && d.north >= p.lat - dLat && d.south <= p.lat + dLat) d,
    ];
  }
}

/// 추억 앨범의 큼직한 8권역 (tool/build_korea_regions.py 와 같은 색)
class Region {
  const Region(this.id, this.name, this.color, this.dark);
  final String id, name;
  final int color, dark; // 0xFFRRGGBB
}

const regions = [
  Region('seoul', '서울', 0xFFF6B8A8, 0xFFC0503A),
  Region('gyeonggi', '경기', 0xFFFCE3A6, 0xFFC99A2E),
  Region('gangwon', '강원', 0xFFBFE3C4, 0xFF3F8A4E),
  Region('chung', '충청', 0xFFCFE0F5, 0xFF4A74A8),
  Region('jeolla', '전라', 0xFFE8D3F0, 0xFF8A5AA0),
  Region('gbuk', '경북', 0xFFFFD6B0, 0xFFC0702E),
  Region('gnam', '경남', 0xFFC9EDE3, 0xFF2F8A6E),
  Region('jeju', '제주', 0xFFFBD0DC, 0xFFC04A70),
];

/// 행정동 코드 앞 두 자리(시도)로 권역 찾기
Region regionOfCode(String code) {
  final sido = code.length >= 2 ? code.substring(0, 2) : '';
  final id = switch (sido) {
    '11' => 'seoul',
    '41' || '28' => 'gyeonggi',
    '42' || '51' => 'gangwon',
    '43' || '44' || '30' || '36' => 'chung',
    '45' || '52' || '46' || '29' || '12' => 'jeolla',
    '47' || '27' => 'gbuk',
    '48' || '26' || '31' => 'gnam',
    '50' => 'jeju',
    _ => 'gyeonggi',
  };
  return regions.firstWhere((r) => r.id == id);
}

/// 시 이름으로 권역 찾기 (그 시의 아무 동 하나로)
Region? regionOfCity(String city) {
  for (final d in Dongs.all) {
    if (d.city == city) return regionOfCode(d.code);
  }
  return null;
}
