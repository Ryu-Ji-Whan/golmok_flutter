import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../widgets/map_layers.dart' show iGa, eulReul;
import 'dongs.dart';
import 'geo.dart';
import 'progress.dart';
import 'store.dart';

/// 앱을 켜지 않은 동안 오는 알림 (폰 안에서 예약, 서버 필요 없음)
/// - 칭호가 곧 오르는 동네: "행궁동에서 스티커 2개만 더 남기면 '행궁동 주민'이 돼요!"
/// - 근처 아직 잠긴 동네: "바로 옆 신풍동이 아직 잠겨 있어요. 가서 골목대장을 켜면 자물쇠가 열려요!"
/// - 가까운 랜드마크 미션
/// 앱을 내릴 때마다 지금 상태로 다시 예약한다 (예약했던 건 지우고). 시간은 한국 시간 기준.
class Reminders {
  static final _p = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _channel = AndroidNotificationDetails(
    'golmok_hints',
    '동네 해금 알림',
    channelDescription: '곧 칭호가 오르는 동네, 아직 잠긴 근처 동네, 랜드마크 미션을 알려 줘요',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Seoul'));
      await _p.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
        ),
      );
      _ready = true;
    } catch (_) {}
  }

  /// 알림 권한 묻기. 허용됐으면 true (거부하면 false — 켰다고 표시하지 않으려고)
  static Future<bool> askPermission() async {
    await init();
    if (!_ready) return false;
    try {
      final a = await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      final i = await _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()?.requestPermissions(alert: true, badge: true, sound: true);
      // 권한을 받아도 설정에서 이 알림 종류(채널)만 꺼 둘 수 있으니 실제로 보여 줄 수 있는지까지 확인
      return (a ?? i ?? true) && await canNotify();
    } catch (_) {
      return false;
    }
  }

  /// 지금 알림을 실제로 보여 줄 수 있는지 (설정에서 앱 알림이나 이 채널을 꺼 두면 show가 성공처럼 끝나도 안 보임)
  static Future<bool> canNotify() async {
    await init();
    if (!_ready) return false;
    try {
      final android = _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) {
        if (await android.areNotificationsEnabled() == false) return false;
        final chans = await android.getNotificationChannels() ?? const [];
        for (final c in chans) {
          if (c.id == _channel.channelId && c.importance == Importance.none) return false;
        }
        return true;
      }
      final ios = _p.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      if (ios != null) return (await ios.checkPermissions())?.isEnabled ?? false;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 바로 알림 하나 (지오펜스 등). 실제로 보여 줄 수 있어서 띄웠으면 true
  static Future<bool> showNow(String title, String body) async {
    if (!await canNotify()) return false;
    try {
      await _p.show(
        id: DateTime.now().millisecondsSinceEpoch % 100000 + 1000,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(android: _channel, iOS: DarwinNotificationDetails()),
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 시험: 10초 뒤 알림 하나 (앱을 내리거나 꺼도 오는지 보려고). 예약했으면 true, 권한이 없거나 실패하면 false
  static Future<bool> testIn10s() async {
    if (!await askPermission()) return false;
    try {
      await _p.zonedSchedule(
        id: 99,
        scheduledDate: tz.TZDateTime.now(tz.local).add(const Duration(seconds: 10)),
        title: '골목대장 알림 시험 🔔',
        body: '알림이 잘 와요! 앱이 꺼져 있어도 이렇게 와요',
        notificationDetails: const NotificationDetails(android: _channel, iOS: DarwinNotificationDetails()),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 지금 상태로 보낼 말 (중요한 순서)
  static List<(String, String)> messages(AppStore s) {
    final out = <(String, String)>[];
    // 0) 연속 출석이 이어지는 중이면 끊기지 않게 (3판)
    final streak = s.streak.days;
    if (streak >= 2) out.add(('🔥 $streak일 연속 출석 중!', '오늘도 골목대장을 켜서 연속 출석을 이어 가요'));
    // 1) 칭호가 곧 오르는 동네 (남은 점수가 가장 적은 곳)
    final near = [
      for (final d in s.unlockedDongs)
        if (s.statOf(d.code).next != null) (d, s.statOf(d.code)),
    ]..sort((a, b) => a.$2.remaining.compareTo(b.$2.remaining));
    if (near.isNotEmpty && near.first.$2.remaining <= 5) {
      final (d, st) = near.first;
      final t = titleOf(d.name, st.tierIndex + 1);
      out.add(('칭호가 곧 올라요!', '${d.name}에서 스티커를 ${st.remaining}개쯤 더 붙이면 "$t"${iGa(t).substring(t.length)} 돼요!'));
    }
    // 2) 아직 잠긴 동네: 지금 서 있는 곳 → 가까운 근처 동네
    final here = s.currentDong;
    final p = s.lastPos ?? s.home;
    if (here != null && !s.isUnlocked(here.code)) {
      out.add(('${here.name} 자물쇠', '지금 골목대장을 켜서 ${eulReul(here.name)} 해금해 봐요!'));
    } else if (p != null) {
      final locked = Dongs.near(p, 2).where((d) => !s.isUnlocked(d.code)).toList()
        ..sort((a, b) => distanceM(p, a.center).compareTo(distanceM(p, b.center)));
      if (locked.isNotEmpty) {
        final d = locked.first;
        out.add(('아직 잠긴 동네가 있어요', '바로 옆 ${iGa(d.name)} 아직 잠겨 있어요. 가서 골목대장을 켜면 자물쇠가 열려요!'));
      }
    }
    // 3) 가장 가까운 랜드마크 미션 (50km 안)
    if (p != null) {
      final todo = landmarks.where((l) => !s.landmarksDone.contains(l.id) && distanceM(p, l.pos) < 50000).toList()
        ..sort((a, b) => distanceM(p, a.pos).compareTo(distanceM(p, b.pos)));
      if (todo.isNotEmpty) {
        final l = todo.first;
        out.add(('${l.emoji} 랜드마크 미션', '${l.name} 근처에서 사진을 찍으면 내 지도에 ${iGa(l.name)} 생겨요!'));
      }
    }
    if (out.isEmpty && s.unlocked.isEmpty) {
      out.add(('골목대장', '지금 있는 동네의 자물쇠를 열어 나만의 지도를 시작해 봐요!'));
    }
    return out;
  }

  /// 예약을 지우고 지금 상태로 다시 (내일 저녁, 모레 점심, 나흘 뒤 저녁)
  static Future<void> reschedule(AppStore s) async {
    await init();
    if (!_ready) return;
    try {
      for (final id in [100, 101, 102]) {
        await _p.cancel(id: id);
      }
      final msgs = messages(s);
      final now = tz.TZDateTime.now(tz.local);
      final slots = [(1, 19, 0), (2, 12, 30), (4, 19, 0)];
      for (var i = 0; i < msgs.length && i < slots.length; i++) {
        final (days, h, m) = slots[i];
        final at = tz.TZDateTime(tz.local, now.year, now.month, now.day + days, h, m);
        await _p.zonedSchedule(
          id: 100 + i,
          scheduledDate: at,
          title: msgs[i].$1,
          body: msgs[i].$2,
          notificationDetails: const NotificationDetails(android: _channel, iOS: DarwinNotificationDetails()),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } catch (_) {}
  }
}
