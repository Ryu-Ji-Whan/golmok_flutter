import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';

import 'geo.dart';

/// 폰 뒤쪽 카메라가 향한 방향(정북 0°, 시계 방향)을 읽는다. 랜드마크 미션에서 "그쪽을 보고 찍는지" 확인할 때 쓴다.
/// - 안드로이드: sensors_plus 가속도(위쪽) + 자기장(보정됨)
/// - 아이폰: sensors_plus 자기장은 보정 전 값이라 크게 틀린다 → 앱 시작 코드(build.yml이 AppDelegate에 넣음)의
///   채널 `golmok/heading`이 CoreMotion의 보정된 자기장·중력을 준다
/// 계산: 위쪽 A, 자기장 M → 동쪽 E = M×A, 북쪽 N = A×E, 카메라 = 화면 반대쪽(-z) → atan2(카메라·E, 카메라·N)
class Heading {
  static const _ch = MethodChannel('golmok/heading');

  /// 한국의 자북-진북 차이 (서쪽으로 약 8.5°). 자기 방위 + 이 값 = 진방위
  static const declination = -8.5;

  /// 카메라 방향(진북 기준 도)을 계속 보낸다. 센서가 없으면 아무것도 안 보냄
  static Stream<double> stream() {
    late StreamController<double> c;
    final subs = <StreamSubscription<dynamic>>[];
    Timer? poll;
    List<double>? up, mag;
    double? smooth;

    void emit() {
      final h = _azimuth(up, mag);
      if (h == null) return;
      // 흔들림 줄이기 (각도라서 차이를 -180~180으로 접어서 섞는다)
      smooth = smooth == null ? h : (smooth! + 0.25 * angleDiff(h, smooth!)) % 360;
      if (smooth! < 0) smooth = smooth! + 360;
      c.add(smooth!);
    }

    c = StreamController<double>(
      onListen: () async {
        if (Platform.isIOS) {
          var ok = false;
          try {
            ok = await _ch.invokeMethod<bool>('start') ?? false;
          } catch (_) {}
          if (!ok) return;
          poll = Timer.periodic(const Duration(milliseconds: 100), (_) async {
            try {
              final v = (await _ch.invokeMethod<List<dynamic>>('sample'))?.cast<num>();
              if (v == null || v.length < 6) return;
              up = [v[0].toDouble(), v[1].toDouble(), v[2].toDouble()];
              mag = [v[3].toDouble(), v[4].toDouble(), v[5].toDouble()];
              emit();
            } catch (_) {}
          });
        } else {
          subs.add(accelerometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
            up = [e.x, e.y, e.z];
            emit();
          }, onError: (_) {}));
          subs.add(magnetometerEventStream(samplingPeriod: SensorInterval.uiInterval).listen((e) {
            mag = [e.x, e.y, e.z];
          }, onError: (_) {}));
        }
      },
      onCancel: () async {
        poll?.cancel();
        for (final s in subs) {
          await s.cancel();
        }
        if (Platform.isIOS) {
          try {
            await _ch.invokeMethod('stop');
          } catch (_) {}
        }
      },
    );
    return c.stream;
  }

  static double? _azimuth(List<double>? a, List<double>? m) {
    if (a == null || m == null) return null;
    final ex = m[1] * a[2] - m[2] * a[1], ey = m[2] * a[0] - m[0] * a[2], ez = m[0] * a[1] - m[1] * a[0];
    final en = math.sqrt(ex * ex + ey * ey + ez * ez);
    final an = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2]);
    if (en < 1e-6 || an < 1e-6) return null;
    final e = [ex / en, ey / en, ez / en], u = [a[0] / an, a[1] / an, a[2] / an];
    final n = [u[1] * e[2] - u[2] * e[1], u[2] * e[0] - u[0] * e[2], u[0] * e[1] - u[1] * e[0]];
    // 카메라 = (0, 0, -1)
    final deg = math.atan2(-e[2], -n[2]) * 180 / math.pi + declination;
    return (deg % 360 + 360) % 360;
  }
}

/// from에서 to로 가는 방위(진북 0°, 시계 방향)
double bearingTo(LatLng from, LatLng to) {
  double r(double d) => d * math.pi / 180;
  final y = math.sin(r(to.lng - from.lng)) * math.cos(r(to.lat));
  final x = math.cos(r(from.lat)) * math.sin(r(to.lat)) - math.sin(r(from.lat)) * math.cos(r(to.lat)) * math.cos(r(to.lng - from.lng));
  return (math.atan2(y, x) * 180 / math.pi + 360) % 360;
}

/// 두 방위의 차이 (-180~180)
double angleDiff(double a, double b) => ((a - b + 540) % 360) - 180;
