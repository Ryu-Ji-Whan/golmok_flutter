import 'dart:convert';
import 'dart:io';

import 'geo.dart';

/// 지금 날씨 (Open-Meteo, 무료·키 없음, https://open-meteo.com — 데이터 CC BY 4.0)
/// 지도에 비·눈·구름·안개 효과를 띄우는 데만 쓴다. 위치는 0.1도(약 10km)로 뭉개서 보낸다
class Weather {
  const Weather(this.kind, this.amount);

  /// clear / clouds / fog / rain / snow / storm
  final String kind;

  /// 세기 0~1
  final double amount;

  Map<String, Object> toJson() => {'kind': kind, 'amount': amount};

  static Weather? _last;
  static DateTime? _at;
  static LatLng? _where;

  /// 30분 안에 같은 곳(5km 안)이면 다시 묻지 않는다. 실패하면 마지막 값 (없으면 null)
  static Future<Weather?> at(LatLng p) async {
    final at = _at, where = _where;
    if (_last != null && at != null && where != null && DateTime.now().difference(at) < const Duration(minutes: 30) && distanceM(where, p) < 5000) {
      return _last;
    }
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
        'latitude': p.lat.toStringAsFixed(1),
        'longitude': p.lng.toStringAsFixed(1),
        'current': 'weather_code,cloud_cover,precipitation',
      });
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 8));
      final res = await req.close().timeout(const Duration(seconds: 8));
      if (res.statusCode != 200) return _last;
      final body = jsonDecode(await res.transform(utf8.decoder).join().timeout(const Duration(seconds: 8))) as Map<String, dynamic>;
      final cur = body['current'] as Map<String, dynamic>;
      _last = fromCode((cur['weather_code'] as num?)?.toInt() ?? 0, (cur['cloud_cover'] as num?)?.toDouble() ?? 0, (cur['precipitation'] as num?)?.toDouble() ?? 0);
      _at = DateTime.now();
      _where = p;
      return _last;
    } catch (_) {
      return _last;
    } finally {
      client.close(force: true);
    }
  }

  /// WMO 날씨 코드 → 효과
  static Weather fromCode(int code, double cloud, double mm) {
    final rainAmt = (0.35 + mm / 6).clamp(0.3, 1.0);
    return switch (code) {
      0 || 1 => const Weather('clear', 0),
      2 || 3 => Weather('clouds', (cloud / 100).clamp(0.3, 1.0)),
      45 || 48 => const Weather('fog', 0.7),
      51 || 53 || 55 || 56 || 57 => const Weather('rain', 0.3),
      61 || 63 || 65 || 66 || 67 || 80 || 81 || 82 => Weather('rain', code == 65 || code == 82 ? 1.0 : rainAmt),
      71 || 73 || 75 || 77 || 85 || 86 => Weather('snow', code == 75 || code == 86 ? 1.0 : (code == 71 ? 0.4 : 0.7)),
      95 || 96 || 99 => const Weather('storm', 1),
      _ => const Weather('clear', 0),
    };
  }
}
