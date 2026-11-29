import 'package:geolocator/geolocator.dart';
import 'package:native_geofence/native_geofence.dart' as ng;
import 'package:permission_handler/permission_handler.dart';

import '../widgets/map_layers.dart' show iGa, eulReul;
import 'db.dart';
import 'dongs.dart';
import 'geo.dart';
import 'progress.dart';
import 'reminders.dart';
import 'store.dart';

/// 앱이 꺼져 있어도 오는 "그 자리에 가면" 알림 (지오펜스)
/// - 폰 운영체제가 정해 둔 구역(근처 잠긴 동네 가운데, 아직 못 깬 랜드마크)을 지켜보다가
///   들어가면 앱을 잠깐 깨워 알림을 보낸다. 앱이 완전히 꺼져 있어도 된다 (폰 전원이 켜져 있어야 함)
/// - 위치 권한 "항상 허용"이 있어야 한다. 프로필 스위치 두 개로 따로 켠다 (2026-11-30):
///   랜드마크 미션 근처(kv `geo_alerts_lm`) / 잠긴 동네 근처(kv `geo_alerts_dong`). 예전 하나짜리 `geo_alerts`=1이면 둘 다 켠 것으로
/// - 아이폰은 앱 하나에 구역 20개까지라 19개만: 랜드마크 먼저(동네도 켜면 7곳, 아니면 19곳), 남는 자리에 잠긴 동네
/// - 랜드마크는 미션 반경보다 300m 넓게 깔아서 다가가는 중에 알린다
/// - 한 구역은 한 번 알리면 지운다. 앱을 내릴 때마다 지금 상태로 다시 깐다
class GeoAlerts {
  static bool lm = false, dong = false;
  static bool get enabled => lm || dong;

  /// 끄기·다시 깔기가 겹칠 때 예전 작업이 구역을 되살리지 않게 하는 번호
  static int _gen = 0;

  /// 구역 깔기·지우기를 한 줄로 세워 차례대로 (예전 깔기가 새로 깐 구역을 뒤늦게 지우지 않게)
  static Future<void> _queue = Future.value();
  static Future<void> _serial(Future<void> Function() job) {
    final next = _queue.then((_) => job()).catchError((_) {});
    _queue = next;
    return next;
  }

  static Future<void> load(AppDb db) async {
    final old = await db.kv('geo_alerts') == '1';
    final l = await db.kv('geo_alerts_lm'), d = await db.kv('geo_alerts_dong');
    lm = l == null ? old : l == '1';
    dong = d == null ? old : d == '1';
  }

  /// 켜고 끄기. 새로 켤 때는 위치 "항상 허용"·알림 허용을 받아야 성공(true)
  static Future<bool> set(AppStore s, AppDb db, {bool? landmarks, bool? dongs}) async {
    final nl = landmarks ?? lm, nd = dongs ?? dong;
    if ((nl && !lm) || (nd && !dong)) {
      var st = await Permission.locationWhenInUse.request();
      if (!st.isGranted) return false;
      st = await Permission.locationAlways.request();
      if (!st.isGranted) return false;
      // 알림 권한이 없으면 구역에 들어가도 알릴 수 없으니 켜지 않는다
      if (!await Reminders.askPermission()) return false;
    }
    lm = nl;
    dong = nd;
    await db.setKv('geo_alerts_lm', lm ? '1' : '0');
    await db.setKv('geo_alerts_dong', dong ? '1' : '0');
    if (enabled) {
      await refresh(s);
    } else {
      _gen++;
      await _serial(() async {
        await ng.NativeGeofenceManager.instance.initialize();
        await ng.NativeGeofenceManager.instance.removeAllGeofences();
      });
    }
    return true;
  }

  /// 지금 상태로 구역을 다시 깐다 (앱을 내릴 때)
  static Future<void> refresh(AppStore s) async {
    if (!enabled) return;
    final gen = ++_gen;
    bool stale() => !enabled || gen != _gen; // 그 사이에 껐거나 새로 깔기 시작함
    await _serial(() => _lay(s, stale));
  }

  static Future<void> _lay(AppStore s, bool Function() stale) async {
    if (stale()) return; // 줄을 서 있는 동안 더 새 요청이 들어왔으면 그쪽이 깐다
    try {
      if (await Geolocator.checkPermission() != LocationPermission.always) return;
      final p = s.lastPos ?? s.home;
      if (p == null) return;
      final m = ng.NativeGeofenceManager.instance;
      await m.initialize();
      await m.removeAllGeofences();
      var room = 19;
      if (lm) {
        final lms = landmarks.where((l) => !s.landmarksDone.contains(l.id) && distanceM(p, l.pos) < 150000).toList()
          ..sort((a, b) => distanceM(p, a.pos).compareTo(distanceM(p, b.pos)));
        for (final l in lms.take(dong ? 7 : 19)) {
          if (stale()) break;
          await m.createGeofence(_fence('lm|${l.id}|${l.name}', l.pos, (l.radiusM + 300).clamp(400, 2000).toDouble()), onGeofence);
          room--;
        }
      }
      if (dong) {
        final here = s.currentDong?.code;
        final locked = Dongs.near(p, 4).where((d) => !s.isUnlocked(d.code) && d.code != here).toList()
          ..sort((a, b) => distanceM(p, a.center).compareTo(distanceM(p, b.center)));
        for (final d in locked.take(room)) {
          if (stale()) break;
          await m.createGeofence(_fence('dong|${d.code}|${d.name}', d.center, 350), onGeofence);
        }
      }
      // 까는 도중에 껐으면 이미 깐 구역도 지운다
      if (!enabled) await m.removeAllGeofences();
    } catch (_) {}
  }

  static ng.Geofence _fence(String id, LatLng at, double r) => ng.Geofence(
        id: id,
        location: ng.Location(latitude: at.lat, longitude: at.lng),
        radiusMeters: r,
        triggers: const {ng.GeofenceEvent.enter},
        iosSettings: const ng.IosGeofenceSettings(initialTrigger: false),
        androidSettings: const ng.AndroidGeofenceSettings(initialTriggers: {}),
      );
}

/// 구역에 들어갔을 때 (앱이 꺼져 있으면 폰이 앱을 잠깐 깨워서 부른다)
@pragma('vm:entry-point')
Future<void> onGeofence(ng.GeofenceCallbackParams params) async {
  for (final g in params.geofences) {
    final parts = g.id.split('|');
    if (parts.length < 3) continue;
    final name = parts[2];
    final shown = parts[0] == 'dong'
        ? await Reminders.showNow('🔒 $name 근처예요!', '지금 골목대장을 켜면 ${eulReul(name)} 해금할 수 있어요')
        : await Reminders.showNow('📸 랜드마크 미션: $name 근처예요!', '${iGa(name)} 다 보이게 사진을 찍으면 내 지도에 $name 세워져요');
    if (!shown) continue; // 못 띄웠으면 구역을 남겨 다음에 다시 알린다
    try {
      await ng.NativeGeofenceManager.instance.removeGeofenceById(g.id); // 한 번만 알린다
    } catch (_) {}
  }
}
