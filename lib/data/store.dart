import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:geolocator/geolocator.dart';

import 'dart:convert';

import 'board.dart';
import 'content.dart';
import 'db.dart';
import 'dongs.dart';
import 'geo_alerts.dart';
import 'geo.dart';
import 'models.dart';
import 'progress.dart';
import 'remote.dart';
import 'streak.dart';
import 'territory.dart';
import 'weather.dart';
import '../theme.dart';
import '../widgets/photo.dart';

final _rand = math.Random();
String newId(String prefix) =>
    '${prefix}_${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}_${_rand.nextInt(1 << 30).toRadixString(36)}';

/// 위치 권한 결과
enum LocateResult { ok, serviceOff, denied, deniedForever }

/// 화면에 크게 축하해 줄 일 (해금·칭호 올라감·랜드마크)
class Celebration {
  Celebration.unlock(this.dong, this.newStickers)
      : kind = 'unlock',
        tierIndex = 0,
        landmark = null;
  Celebration.tier(this.dong, this.tierIndex, this.newStickers)
      : kind = 'tier',
        landmark = null;
  Celebration.landmark(Landmark this.landmark)
      : kind = 'landmark',
        dong = null,
        tierIndex = 0,
        newStickers = const [];

  /// 연속 출석 보상 ([tierIndex] 자리에 연속 일수)
  Celebration.streak(int days, this.newStickers)
      : kind = 'streak',
        dong = null,
        tierIndex = days,
        landmark = null;

  final String kind;
  final Dong? dong;
  final int tierIndex;
  final List<String> newStickers;
  final Landmark? landmark;
}

String _day(DateTime t) => '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}';

/// 앱 전체 상태. 바뀌는 내용은 바로 데이터베이스(AppDb)에 저장한다.
///
/// 골목대장 2판(2026-11-29): 산책 대신 "동네 해금"
/// - 동(행정동)마다 자물쇠. 그 동에 가서 앱을 켜면 열리고, 흐린 지도가 나타난다
/// - 그 동에 스티커를 붙이고 자주 들르면(하루 한 번) 점수가 올라 지도가 진해지고 칭호·새 스티커를 받는다
class AppStore extends ChangeNotifier {
  AppStore._(this._db);
  final AppDb _db;

  Profile? profile;
  List<Spot> spots = [];
  Set<String> owned = {};

  /// 해금한 동 (코드 → 해금한 시각)
  Map<String, DateTime> unlocked = {};

  /// 들른 날: '동코드@20261129'
  Set<String> visits = {};

  /// 칭호 보상을 받은 단계: '동코드:단계'
  Set<String> tierMarks = {};

  /// 미션을 깬 랜드마크
  Set<String> landmarksDone = {};

  /// "오늘 하루 보지 않기"를 누른 날 ('20261130'). 그날은 동네 지도에 랜드마크 미션 버튼을 안 띄운다
  String? missionHiddenDay;
  static String _dayKey(DateTime t) => '${t.year}${t.month.toString().padLeft(2, '0')}${t.day.toString().padLeft(2, '0')}';
  bool get missionsHiddenToday => missionHiddenDay == _dayKey(DateTime.now());
  Future<void> hideMissionsToday() async {
    missionHiddenDay = _dayKey(DateTime.now());
    await _db.setKv('mission_hidden_day', missionHiddenDay!);
    notifyListeners();
  }

  /// 랜드마크 미션 사진 (id → 'file:photos/…')
  Map<String, String> landmarkPhotos = {};

  /// 처음 위치를 잡은 곳
  LatLng? home;
  LatLng? lastPos;

  /// 지금 서 있는 동 (모르면 null)
  Dong? currentDong;

  /// 지도 테마 (assets/map/cartoon_map.html 의 THEMES). 폰에만 저장
  String mapTheme = 'pastel';

  /// 밤(저녁 7시~아침 6시)에는 저절로 밤 산책 테마 (kv `auto_night`, 기본 켬)
  bool autoNight = true;

  /// 지도에 날씨(비·눈·구름) 효과 (kv `weather_fx`, 기본 켬)
  bool weatherOn = true;

  /// 동네 지도에 내 땅(점유율) 보기 (kv `territory_on`)
  bool territoryOn = false;

  /// 지금 날씨 (모르면 null)
  Weather? weather;

  /// 출석한 날 ('20261231')
  Set<String> attend = {};

  /// 받은 연속 출석 보상 ('7')
  Set<String> streakMarks = {};

  /// 걸은 거리: '동코드@20261231' → m (앱이 켜져 있는 동안만 셈, kv `walk_m`)
  Map<String, double> walkM = {};

  /// 동네별 1등 골목대장 (지난 2주 1등). 서버에서 받음
  Map<String, DongKing> kings = {};
  DateTime? _kingsAt;
  String _kingsFor = '';

  /// 친구에게 받았지만 아직 받기·거절하지 않은 스티커
  List<Gift> gifts = [];

  /// 나에게 온 친구 요청 수
  int friendRequests = 0;
  DateTime? _inboxAt;

  /// 내가 친구에게 보낸 스티커 (폰에만)
  List<SentGift> sent = [];

  /// 아직 보여 주지 않은 축하 (화면이 하나씩 꺼내 보여 준다)
  final List<Celebration> celebrations = [];

  bool get loggedIn => profile?.loggedIn ?? false;

  static Future<AppStore> load() async {
    final db = await AppDb.open();
    final s = AppStore._(db);
    s.profile = await db.profile();
    s.spots = await db.spots();
    s.sent = await db.sent();
    s.owned = await db.marks('owned');
    if (s.owned.isEmpty) {
      s.owned = starterStickers.toSet();
      await db.addMarks('owned', s.owned);
    }
    s.unlocked = await db.marksAt('dong');
    s.visits = await db.marks('visit');
    s.tierMarks = await db.marks('tier');
    s.landmarksDone = await db.marks('landmark');
    for (final id in s.landmarksDone) {
      final ph = await db.kv('landmark_photo:$id');
      if (ph != null) s.landmarkPhotos[id] = ph;
    }
    final h = await db.kv('home');
    if (h != null) {
      final parts = h.split(',');
      s.home = LatLng(double.parse(parts[0]), double.parse(parts[1]));
    }
    s.lastPos = s.home;
    if (s.home != null) s.currentDong = Dongs.at(s.home!);
    s.mapTheme = await db.kv('map_theme') ?? 'pastel';
    if (!palettes.containsKey(s.mapTheme)) s.mapTheme = 'pastel'; // 3판에서 뺀 테마(연필·수채화·벚꽃)를 쓰던 폰
    s.autoNight = await db.kv('auto_night') != '0';
    s.weatherOn = await db.kv('weather_fx') != '0';
    s.territoryOn = await db.kv('territory_on') == '1';
    s.attend = await db.marks('attend');
    s.streakMarks = await db.marks('streak');
    try {
      final w = await db.kv('walk_m');
      if (w != null) s.walkM = {for (final e in (jsonDecode(w) as Map<String, dynamic>).entries) e.key: (e.value as num).toDouble()};
    } catch (_) {}
    s.missionHiddenDay = await db.kv('mission_hidden_day');
    C.use(s.effectiveTheme);
    await s._loadPackPrefs();
    await GeoAlerts.load(db);
    await s._fillDongs();
    await s.checkIn();
    return s;
  }

  /// 예전(산책 시절) 기록이나 서버에서 받은 기록에 동 코드 채우기
  Future<void> _fillDongs() async {
    for (var i = 0; i < spots.length; i++) {
      final sp = spots[i];
      if (sp.dong != null) continue;
      final d = Dongs.at(sp.pos);
      if (d == null) continue;
      spots[i] = sp.copyWith(dong: d.code);
      await _db.saveSpot(spots[i]);
    }
  }

  LatLng get center => lastPos ?? home ?? defaultCenter;

  // ── 동네 해금 ──
  bool isUnlocked(String code) => unlocked.containsKey(code);

  /// 이 자리에 스티커를 붙일 수 있는지 (해금한 동 안인지)
  bool canStickAt(LatLng p) {
    final d = Dongs.at(p);
    return d != null && isUnlocked(d.code);
  }

  /// 동네 하나의 상태. 칭호는 점유율(내 땅)로 정한다 (3판)
  DongStat statOf(String code) {
    final d = Dongs.byCode(code);
    final mine = spots.where((x) => x.dong == code && !x.isGift).length;
    final days = visits.where((v) => v.startsWith('$code@')).length;
    if (d == null) return DongStat(code: code, stickers: mine, days: days, occupancy: 0, perSticker: 1);
    return DongStat(code: code, stickers: mine, days: days, occupancy: Territory.occupancy(d, territoryPoints(d)), perSticker: Territory.perSticker(d));
  }

  /// 그 동에 땅이 걸치는 내 스티커 자리 (동 경계에서 반경 안쪽이면 옆 동 스티커도)
  List<LatLng> territoryPoints(Dong d) {
    const m = territoryRadiusM / 111000 * 1.6;
    return [
      for (final sp in spots)
        if (!sp.isGift && sp.lat >= d.south - m && sp.lat <= d.north + m && sp.lng >= d.west - m * 1.3 && sp.lng <= d.east + m * 1.3) sp.pos,
    ];
  }

  /// 해금한 동들 (최근 해금한 순)
  List<Dong> get unlockedDongs {
    final list = unlocked.keys.map(Dongs.byCode).whereType<Dong>().toList();
    list.sort((a, b) => unlocked[b.code]!.compareTo(unlocked[a.code]!));
    return list;
  }

  /// 지금 서 있는 동을 연다. 이미 열렸거나 동을 모르면 null
  Future<Celebration?> unlockHere() async {
    final d = currentDong;
    if (d == null || isUnlocked(d.code)) return null;
    unlocked[d.code] = DateTime.now();
    await _db.addMarks('dong', [d.code]);
    Remote.addMarks('dong', [d.code]);
    await _visit(d.code, check: false);
    final got = await _grantTiers(d.code);
    final c = Celebration.unlock(d, got);
    celebrations.add(c);
    notifyListeners();
    return c;
  }

  /// 오늘 이 동에 들른 것으로 기록 (하루 한 번)
  Future<void> _visit(String code, {bool check = true}) async {
    final id = '$code@${_day(DateTime.now())}';
    if (!visits.add(id)) return;
    await _db.addMarks('visit', [id]);
    Remote.addMarks('visit', [id]);
    if (check) await _checkTier(code);
  }

  /// 점수가 올라 새 칭호가 되었으면 스티커를 주고 축하에 넣는다
  Future<void> _checkTier(String? code) async {
    if (code == null || !isUnlocked(code)) return;
    final before = tierMarks.length;
    final got = await _grantTiers(code);
    if (tierMarks.length == before) return;
    final d = Dongs.byCode(code);
    if (d != null) celebrations.add(Celebration.tier(d, statOf(code).tierIndex, got));
  }

  /// 지금 점수까지 아직 안 받은 단계 보상을 모두 준다. 새로 받은 스티커 id들
  Future<List<String>> _grantTiers(String code) async {
    final t = statOf(code).tierIndex;
    final got = <String>[];
    for (var i = 0; i <= t; i++) {
      final mark = '$code:$i';
      if (tierMarks.contains(mark)) continue;
      tierMarks.add(mark);
      await _db.addMarks('tier', [mark]);
      Remote.addMarks('tier', [mark]);
      final next = unlockQueue.where((id) => !owned.contains(id) && !got.contains(id)).take(tiers[i].reward);
      got.addAll(next);
    }
    // 아무 동네나 골목대장이 되면 골목대장 한정 묶음
    if (t >= tiers.length - 1) got.addAll(legendStickers.where((id) => !owned.contains(id) && !got.contains(id)));
    if (got.isNotEmpty) await own(got);
    return got;
  }

  Celebration? takeCelebration() => celebrations.isEmpty ? null : celebrations.removeAt(0);

  // ── 연속 출석 ──
  Streak get streak => Streak.of(attend, DateTime.now());

  /// 오늘 출석 (앱을 켤 때·다시 열 때). 보상 날이면 스티커와 축하
  Future<void> checkIn() async {
    final today = dayKey(DateTime.now());
    if (attend.contains(today)) return;
    attend.add(today);
    await _db.addMarks('attend', [today]);
    Remote.addMarks('attend', [today]);
    final st = streak;
    for (final e in streakRewards.entries) {
      if (st.days < e.key || streakMarks.contains('${e.key}')) continue;
      // 스티커를 먼저 주고 나서 받았다고 적는다 (중간에 꺼져도 보상을 놓치지 않게)
      final got = st.days == e.key ? unlockQueue.where((id) => !owned.contains(id)).take(e.value).toList() : <String>[];
      if (got.isNotEmpty) await own(got);
      streakMarks.add('${e.key}');
      await _db.addMarks('streak', ['${e.key}']);
      Remote.addMarks('streak', ['${e.key}']);
      if (st.days != e.key) continue; // 예전 기록으로 이미 넘긴 보상은 조용히 표시만
      celebrations.add(Celebration.streak(e.key, got));
    }
    notifyListeners();
  }

  // ── 2주 리더보드 ──
  /// 이번 2주 동안 그 동에 들른 날 수
  int visitsInPeriod(String code) {
    final p = boardPeriod(DateTime.now());
    final start = periodStart(p);
    final from = dayKey(DateTime(start.year, start.month, start.day));
    return visits.where((v) => v.startsWith('$code@') && v.substring(code.length + 1).compareTo(from) >= 0).length;
  }

  /// 이번 2주 동안 그 동에서 걸은 거리 (m)
  int metersInPeriod(String code) {
    final start = periodStart(boardPeriod(DateTime.now()));
    final from = dayKey(DateTime(start.year, start.month, start.day));
    var m = 0.0;
    walkM.forEach((k, v) {
      if (k.startsWith('$code@') && k.substring(code.length + 1).compareTo(from) >= 0) m += v;
    });
    return m.round();
  }

  int scoreOf(String code) =>
      boardScore(visits: visitsInPeriod(code), streak: streak.days, occupancy: statOf(code).occupancy, meters: metersInPeriod(code));

  DateTime? _scoresAt;

  /// 이번 2주에 뭔가 한 동네들의 내 점수를 서버에 올린다 (1분에 한 번까지, [force]면 바로)
  Future<void> uploadScores({bool force = false}) async {
    if (!Remote.signedIn) return;
    final at = _scoresAt;
    if (!force && at != null && DateTime.now().difference(at) < const Duration(minutes: 1)) return;
    _scoresAt = DateTime.now();
    final codes = <String>{
      for (final c in unlocked.keys)
        if (visitsInPeriod(c) > 0 || metersInPeriod(c) > 0) c,
    };
    final st = streak.days;
    for (final c in codes) {
      await Remote.saveDongScore(c, visits: visitsInPeriod(c), streak: st, occupancy: statOf(c).occupancy, meters: metersInPeriod(c));
    }
  }

  /// 지도에 보이는 동네들의 1등 골목대장을 받아 온다 (같은 동네들이면 5분에 한 번까지)
  Future<void> refreshKings(Iterable<String> codes, {bool force = false}) async {
    if (!Remote.signedIn) return;
    final list = codes.toSet().toList()..sort();
    final key = list.join(',');
    final at = _kingsAt;
    if (!force && key == _kingsFor && at != null && DateTime.now().difference(at) < const Duration(minutes: 5)) return;
    _kingsAt = DateTime.now();
    _kingsFor = key;
    final got = await Remote.dongKings(list);
    if (got == null) return;
    for (final c in list) {
      kings.remove(c);
    }
    for (final k in got) {
      kings[k.dong] = k;
    }
    notifyListeners();
  }

  Future<bool> unclaimKing(String dong) async {
    final ok = await Remote.unclaimKing(dong);
    if (ok) await refreshKings([dong, ...kings.keys], force: true);
    return ok;
  }

  Future<String?> claimKing(String dong, Spot sp) async {
    final err = await Remote.claimKing(dong, sp.id);
    if (err == null) await refreshKings([dong, ...kings.keys], force: true);
    return err;
  }

  // ── 계정 ──
  /// 서버에 닉네임이 겹치면 오류 문장을 돌려주고 가입하지 않는다.
  Future<String?> signup(Profile p, List<String> gift) async {
    if (Remote.signedIn) {
      final err = await Remote.saveProfile(p);
      if (err != null) return err;
    }
    profile = p;
    await _db.saveProfile(p);
    await own(gift);
    if (Remote.signedIn) {
      // 로그인 전에 이 폰에서 남긴 기록도 내 계정으로 올린다.
      await Remote.uploadAll(walks: const [], spots: spots, explored: const {}, marks: _allMarks(), coupons: const []);
    }
    return null;
  }

  Map<String, Set<String>> _allMarks() => {
        'owned': owned,
        'dong': unlocked.keys.toSet(),
        'visit': visits,
        'tier': tierMarks,
        'landmark': landmarksDone,
        'attend': attend,
        'streak': streakMarks,
      };

  /// 로그인한 뒤: 서버에 내 데이터가 있으면 이 폰을 그 데이터로 바꾼다.
  /// 서버에 프로필이 있으면 true, 없으면 false(회원가입 이어서).
  Future<bool> afterRemoteLogin() async {
    final d = await Remote.fetchAll();
    if (d == null || d.profile == null) return false;
    // 이 폰에만 있는 사진 목록은 지키기 (서버에는 대표 사진 경로만 있음)
    final localPhotos = {for (final sp in spots) sp.id: sp.photos};
    final keepTheme = mapTheme;
    await _db.wipe();
    profile = d.profile;
    await _db.saveProfile(d.profile!);
    spots = [
      for (final sp in d.spots)
        localPhotos[sp.id] != null && localPhotos[sp.id]!.isNotEmpty ? sp.copyWith(photos: localPhotos[sp.id]) : sp,
    ];
    for (final sp in spots) {
      await _db.saveSpot(sp);
    }
    final m = d.marks;
    owned = {...starterStickers, ...?m['owned']};
    await _db.addMarks('owned', owned);
    unlocked = {for (final c in m['dong'] ?? <String>{}) c: DateTime.now()};
    await _db.addMarks('dong', unlocked.keys);
    visits = m['visit'] ?? {};
    await _db.addMarks('visit', visits);
    tierMarks = m['tier'] ?? {};
    await _db.addMarks('tier', tierMarks);
    landmarksDone = m['landmark'] ?? {};
    await _db.addMarks('landmark', landmarksDone);
    attend = {...attend, ...?m['attend']};
    await _db.addMarks('attend', attend);
    streakMarks = {...streakMarks, ...?m['streak']};
    await _db.addMarks('streak', streakMarks);
    if (home != null) await _db.setKv('home', '${home!.lat},${home!.lng}');
    await _db.setKv('map_theme', keepTheme);
    await _saveWalk();
    await _db.setKv('auto_night', autoNight ? '1' : '0');
    await _db.setKv('weather_fx', weatherOn ? '1' : '0');
    await _db.setKv('territory_on', territoryOn ? '1' : '0');
    await _fillDongs();
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    if (profile != null) {
      profile = profile!.copyWith(loggedIn: false);
      await _db.saveProfile(profile!);
    }
    await Remote.signOut();
    notifyListeners();
  }

  /// 로그아웃했던 계정과 같은 방법으로 들어오면 가입 없이 돌아간다.
  bool canRestore(String provider) => profile != null && !profile!.loggedIn && profile!.provider == provider;

  Future<void> restoreLogin() async {
    profile = profile!.copyWith(loggedIn: true);
    await _db.saveProfile(profile!);
    notifyListeners();
  }

  /// 서버에 닉네임이 겹치면 오류 문장을 돌려준다.
  Future<String?> updateProfile({String? nickname, String? characterId, String? areaName}) async {
    final next = profile!.copyWith(nickname: nickname, characterId: characterId, areaName: areaName);
    final err = await Remote.saveProfile(next);
    if (err != null) return err;
    profile = next;
    await _db.saveProfile(profile!);
    notifyListeners();
    return null;
  }

  Future<void> reset() async {
    await Remote.signOut();
    await _db.wipe();
    profile = null;
    spots = [];
    owned = starterStickers.toSet();
    await _db.addMarks('owned', owned);
    unlocked = {};
    visits = {};
    tierMarks = {};
    landmarksDone = {};
    landmarkPhotos = {};
    attend = {};
    streakMarks = {};
    walkM = {};
    kings = {};
    celebrations.clear();
    gifts = [];
    friendRequests = 0;
    sent = [];
    home = null;
    lastPos = null;
    currentDong = null;
    notifyListeners();
  }

  // ── 위치 ──
  Future<LocateResult> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocateResult.serviceOff;
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
    if (perm == LocationPermission.deniedForever) return LocateResult.deniedForever;
    if (perm == LocationPermission.denied) return LocateResult.denied;
    return LocateResult.ok;
  }

  /// 현재 위치를 한 번 잡는다. 지금 있는 동을 알아내고, 해금한 동이면 오늘 들른 것으로 센다.
  Future<LocateResult> locate() async {
    final r = await ensurePermission();
    if (r != LocateResult.ok) return r;
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15)),
      );
      await onPosition(LatLng(pos.latitude, pos.longitude));
    } catch (_) {
      // 실내 등에서 시간 초과면 마지막 위치를 그대로 쓴다.
    }
    unawaited(refreshWeather());
    unawaited(uploadScores());
    return LocateResult.ok;
  }

  Future<void> onPosition(LatLng p) async {
    lastPos = p;
    if (home == null) {
      home = p;
      await _db.setKv('home', '${p.lat},${p.lng}');
    }
    currentDong = Dongs.at(p);
    final d = currentDong;
    if (d != null && isUnlocked(d.code)) await _visit(d.code);
    notifyListeners();
  }

  // ── 걸은 거리 (앱이 켜져 있는 동안만) ──
  StreamSubscription<Position>? _track;
  bool _wantTrack = false; // 마지막으로 원한 상태 (권한 확인을 기다리는 사이 꺼 달라고 했으면 시작하지 않음)
  Position? _prev;
  double _unsaved = 0;

  /// 앱이 화면에 있는 동안 위치를 따라가며 동네별 걸은 거리를 센다 (권한이 있을 때만, 새로 묻지 않음)
  Future<void> startTracking() async {
    _wantTrack = true;
    if (_track != null) return;
    final perm = await Geolocator.checkPermission();
    if (perm != LocationPermission.always && perm != LocationPermission.whileInUse) return;
    if (_track != null || !_wantTrack) return;
    _prev = null;
    _track = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 12),
    ).listen(_onTrack, onError: (_) {});
  }

  Future<void> stopTracking() async {
    _wantTrack = false;
    final t = _track;
    _track = null;
    await t?.cancel();
    _prev = null;
    await _saveWalk();
  }

  Future<void> _onTrack(Position p) async {
    final prev = _prev;
    if (p.accuracy > 35) return; // 흐린 위치는 버림
    _prev = p;
    final here = LatLng(p.latitude, p.longitude);
    if (prev != null) {
      final m = distanceM(LatLng(prev.latitude, prev.longitude), here);
      final sec = p.timestamp.difference(prev.timestamp).inMilliseconds / 1000;
      // 초속 7m(시속 25km)보다 빠르면 차·버스로 보고 안 셈
      if (sec > 0 && m / sec <= 7 && m < 500) {
        final d = Dongs.at(here);
        if (d != null) {
          final k = '${d.code}@${dayKey(DateTime.now())}';
          walkM[k] = (walkM[k] ?? 0) + m;
          _unsaved += m;
          if (_unsaved > 200) await _saveWalk();
        }
      }
    }
    final before = currentDong?.code;
    await onPosition(here);
    if (currentDong?.code != before) unawaited(uploadScores());
  }

  Future<void> _saveWalk() async {
    _unsaved = 0;
    // 한 달 넘은 기록은 지운다
    final old = dayKey(DateTime.now().subtract(const Duration(days: 35)));
    walkM.removeWhere((k, _) => k.substring(k.indexOf('@') + 1).compareTo(old) < 0);
    await _db.setKv('walk_m', jsonEncode(walkM));
  }

  // ── 테마: 밤 자동 · 날씨 · 내 땅 보기 ──
  static bool isNightTime(DateTime t) => t.hour >= 19 || t.hour < 6;

  /// 지금 실제로 쓰는 테마 (밤 자동이 켜져 있고 저녁 7시~아침 6시면 밤 산책)
  String get effectiveTheme => autoNight && isNightTime(DateTime.now()) ? 'night' : mapTheme;

  /// 밤·낮이 바뀌었으면 앱·지도 색을 바꾼다 (1분마다·다시 열 때)
  void checkNight() {
    final want = effectiveTheme;
    if (want == C.themeId) return;
    C.use(want);
    notifyListeners();
    WidgetsBinding.instance.reassembleApplication();
  }

  Future<void> setAutoNight(bool on) async {
    autoNight = on;
    await _db.setKv('auto_night', on ? '1' : '0');
    notifyListeners();
    checkNight();
  }

  Future<void> setWeatherOn(bool on) async {
    weatherOn = on;
    await _db.setKv('weather_fx', on ? '1' : '0');
    notifyListeners();
    if (on) unawaited(refreshWeather());
  }

  Future<void> setTerritoryOn(bool on) async {
    territoryOn = on;
    await _db.setKv('territory_on', on ? '1' : '0');
    notifyListeners();
  }

  Future<void> refreshWeather() async {
    if (!weatherOn) return;
    final w = await Weather.at(center);
    if (w == null || (w.kind == weather?.kind && w.amount == weather?.amount)) return;
    weather = w;
    notifyListeners();
  }

  // ── 기록 (스티커 붙인 장소) ──
  /// [at]이 있으면 그 자리에, 없으면 지금 있는 자리에 붙인다 (해금한 동 안이어야 함)
  Future<Spot> addSpot({required String stickerId, required String title, required String memo, List<String> photos = const [], LatLng? at, String? via}) async {
    final p = at ?? center;
    final dong = Dongs.at(p)?.code;
    final s = Spot(
      id: newId('spot'),
      lat: p.lat,
      lng: p.lng,
      stickerId: stickerId,
      title: title,
      memo: memo,
      photos: photos,
      createdAt: DateTime.now(),
      dong: dong,
      via: via,
    );
    spots.insert(0, s);
    await _db.saveSpot(s);
    await _checkTier(dong);
    notifyListeners();
    // 서버 저장이 끝난 뒤 점수를 올린다 (기록 화면은 기다리지 않음)
    unawaited(Remote.saveSpot(s).then((_) => uploadScores(force: true)));
    return s;
  }

  Future<void> updateSpot(Spot s) async {
    spots = [for (final x in spots) x.id == s.id ? s : x];
    await _db.saveSpot(s);
    notifyListeners();
    Remote.saveSpot(s);
  }

  /// 기록을 지운다 (사진 파일도). 이미 받은 칭호·스티커는 그대로
  Future<void> deleteSpot(String id) async {
    final sp = spotById(id);
    spots.removeWhere((x) => x.id == id);
    await _db.deleteSpot(id);
    notifyListeners();
    unawaited(Remote.deleteSpot(id).then((_) => uploadScores(force: true)));
    for (final f in sp?.photos ?? const <String>[]) {
      await Photos.delete(f);
    }
  }

  Spot? spotById(String id) {
    for (final s in spots) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// 시(추억 앨범 단위) 이름 → 그 시에 내가 붙인 스티커들 (최근 것 먼저)
  Map<String, List<Spot>> get spotsByCity {
    final out = <String, List<Spot>>{};
    for (final sp in spots) {
      if (sp.isGift) continue; // 친구에게 받은 스티커는 앨범에 넣지 않는다
      final city = Dongs.byCode(sp.dong)?.city ?? Dongs.at(sp.pos)?.city ?? '그 밖의 곳';
      out.putIfAbsent(city, () => []).add(sp);
    }
    return out;
  }

  // ── 랜드마크 미션 ──
  /// 지금 위치에서 깰 수 있는 랜드마크 (가장 가까운 것). 없으면 null
  Landmark? landmarkHere() {
    final p = lastPos;
    if (p == null) return null;
    Landmark? best;
    var bestD = double.infinity;
    for (final l in landmarks) {
      final d = distanceM(p, l.pos);
      if (d <= l.radiusM && d < bestD) {
        best = l;
        bestD = d;
      }
    }
    return best;
  }

  Future<void> completeLandmark(Landmark l, String photo) async {
    final again = !landmarksDone.add(l.id);
    final old = landmarkPhotos[l.id];
    landmarkPhotos[l.id] = photo;
    if (old != null && old != photo) await Photos.delete(old);
    if (again) {
      await _db.setKv('landmark_photo:${l.id}', photo);
      notifyListeners();
      return;
    }
    await _db.addMarks('landmark', [l.id]);
    await _db.setKv('landmark_photo:${l.id}', photo);
    Remote.addMarks('landmark', [l.id]);
    celebrations.add(Celebration.landmark(l));
    notifyListeners();
  }

  /// 지도 테마 = 앱 테마. 색·제목 글씨체를 바꾸고 화면 전체를 새 색으로 다시 그린다
  Future<void> setMapTheme(String id) async {
    mapTheme = id;
    C.use(effectiveTheme);
    await _db.setKv('map_theme', id);
    notifyListeners();
    // 화면들이 색을 C에서 직접 읽으므로 모든 화면을 한 번 다시 그린다 (지금 보던 화면·상태는 그대로)
    WidgetsBinding.instance.reassembleApplication();
  }

  // ── 친구에게 받은 스티커 ──
  /// 받은 스티커·친구 요청을 서버에서 확인한다. [force]가 아니면 30초 안에 다시 묻지 않는다.
  Future<void> refreshInbox({bool force = false}) async {
    if (!Remote.signedIn) return;
    final at = _inboxAt;
    if (!force && at != null && DateTime.now().difference(at) < const Duration(seconds: 30)) return;
    _inboxAt = DateTime.now();
    final g = await Remote.gifts();
    final f = await Remote.friends();
    gifts = g;
    if (f != null) friendRequests = f.where((x) => x.state == 'received').length;
    notifyListeners();
  }

  void setFriendRequests(int n) {
    if (n == friendRequests) return;
    friendRequests = n;
    notifyListeners();
  }

  /// 받은 스티커를 내 기록으로. 보낸 사진이 있었는데 받지 못했으면 [photoMissed]가 true
  bool photoMissed = false;
  Future<Spot> acceptGift(Gift g) async {
    String? photo;
    photoMissed = false;
    if (g.photo != null) {
      // 한 번 실패하면 잠깐 뒤 다시 (받으면 서버 사진은 지워지므로)
      final bytes = await Remote.giftPhoto(g.photo!) ??
          await Future.delayed(const Duration(seconds: 1), () => Remote.giftPhoto(g.photo!));
      if (bytes != null) {
        try {
          photo = await Photos.saveBytes(bytes, ext: g.photo!.toLowerCase().endsWith('.png') ? '.png' : '.jpg');
        } catch (_) {}
      }
      photoMissed = photo == null;
    }
    final sp = Spot(
      id: newId('spot'),
      lat: g.lat,
      lng: g.lng,
      stickerId: g.stickerId,
      title: g.title,
      memo: g.memo,
      photo: photo,
      visibility: SpotVisibility.me,
      createdAt: DateTime.now(),
      fromName: g.fromName,
      dong: Dongs.at(g.pos)?.code,
    );
    spots.insert(0, sp);
    await _db.saveSpot(sp);
    gifts.removeWhere((x) => x.id == g.id);
    notifyListeners();
    Remote.saveSpot(sp);
    await Remote.closeGift(g);
    return sp;
  }

  /// 친구에게 보낸 기록 남기기
  Future<void> recordSent(String toId, String toName, Spot sp, {bool withPhoto = false}) async {
    final g = SentGift(id: newId('sent'), toId: toId, toName: toName, stickerId: sp.stickerId, title: sp.title, lat: sp.lat, lng: sp.lng, withPhoto: withPhoto, at: DateTime.now());
    sent.insert(0, g);
    await _db.saveSent(g);
    notifyListeners();
  }

  /// 나중에 가볼 곳: 아직 안 가 본 친구 스티커를 시별로
  Map<String, List<Spot>> get laterByCity {
    final out = <String, List<Spot>>{};
    for (final sp in spots) {
      if (!sp.isGift) continue;
      final city = Dongs.byCode(sp.dong)?.city ?? Dongs.at(sp.pos)?.city ?? '그 밖의 곳';
      out.putIfAbsent(city, () => []).add(sp);
    }
    return out;
  }

  Future<void> declineGift(Gift g) async {
    gifts.removeWhere((x) => x.id == g.id);
    notifyListeners();
    await Remote.closeGift(g);
  }

  // ── 그 자리에 가면 알림 (지오펜스) ──
  bool get geoAlertsLandmarks => GeoAlerts.lm;
  bool get geoAlertsDongs => GeoAlerts.dong;

  /// 켜기는 위치 "항상 허용"을 받아야 성공(true)
  Future<bool> setGeoAlerts({bool? landmarks, bool? dongs}) async {
    final ok = await GeoAlerts.set(this, _db, landmarks: landmarks, dongs: dongs);
    notifyListeners();
    return ok;
  }

  /// 랜드마크 근처 알림을 켤지 한 번만 물어봄 (kv `geo_ask`)
  Future<bool> shouldAskGeoAlerts() async => !GeoAlerts.lm && await _db.kv('geo_ask') == null;
  Future<void> markGeoAsked() => _db.setKv('geo_ask', '1');

  // ── 스티커 ──
  /// 보관함 묶음 순서·숨긴 묶음 (폰에만 저장)
  List<String> packOrder = [];
  Set<String> packHidden = {};

  Future<void> _loadPackPrefs() async {
    packOrder = (await _db.kv('pack_order'))?.split(',').where((x) => x.isNotEmpty).toList() ?? [];
    packHidden = (await _db.kv('pack_hidden'))?.split(',').where((x) => x.isNotEmpty).toSet() ?? {};
  }

  /// 보관함에 보일 묶음 순서 (저장한 순서 + 새로 생긴 묶음은 뒤에)
  List<Pack> get orderedPacks {
    final byId = {for (final p in packs) p.id: p};
    final out = <Pack>[for (final id in packOrder) if (byId.containsKey(id)) byId.remove(id)!];
    out.addAll(byId.values);
    return out;
  }

  Future<void> setPackPrefs(List<String> order, Set<String> hidden) async {
    packOrder = order;
    packHidden = hidden;
    await _db.setKv('pack_order', order.join(','));
    await _db.setKv('pack_hidden', hidden.join(','));
    notifyListeners();
  }

  /// 최근 붙인 스티커 (같은 건 한 번만)
  List<String> get recentStickers {
    final out = <String>[];
    for (final sp in spots) {
      if (sp.isGift || out.contains(sp.stickerId)) continue;
      out.add(sp.stickerId);
      if (out.length >= 12) break;
    }
    return out;
  }

  /// 상점에서 무료 묶음 받기 (데모라 결제 없음)
  Future<void> downloadPack(Pack p) => own(p.stickers);

  bool hasPack(Pack p) => p.stickers.every(owned.contains);

  Future<void> own(Iterable<String> ids) async {
    owned.addAll(ids);
    await _db.addMarks('owned', ids);
    notifyListeners();
    Remote.addMarks('owned', ids);
  }
}

/// 화면 어디서나 AppStore를 꺼내 쓰기 위한 통로. 값이 바뀌면 다시 그린다.
class StoreScope extends InheritedNotifier<AppStore> {
  const StoreScope({super.key, required AppStore store, required super.child}) : super(notifier: store);

  static AppStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;

  /// 다시 그리지 않고 꺼내기 (버튼 눌렀을 때 등)
  static AppStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
