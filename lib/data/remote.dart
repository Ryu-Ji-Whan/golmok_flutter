import 'dart:async';
import 'dart:convert';
import 'dart:io' show ContentType, HttpClient;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import 'geo.dart';
import 'models.dart';

/// 서버(Supabase)에서 받아 온 내 데이터 전체
class RemoteData {
  RemoteData({this.profile, required this.walks, required this.spots, required this.explored, required this.marks, required this.coupons});
  final Profile? profile;
  final List<Walk> walks;
  final List<Spot> spots;
  final Set<String> explored;
  final Map<String, Set<String>> marks;
  final List<Coupon> coupons;
}

/// 회원가입 결과: 바로 로그인됨 / 인증 메일을 확인해야 함
enum SignUpResult { signedIn, checkEmail }

/// 서버 피드 글 한 개
class RemoteFeedPost {
  RemoteFeedPost(this.id, this.nickname, this.character, this.area, this.sticker, this.title, this.memo, this.createdAt);
  final String id, nickname, character, area, sticker, title, memo;
  final DateTime createdAt;
}

/// 서버 리더보드 한 줄
class RemoteRank {
  RemoteRank(this.nickname, this.character, this.meters, {this.isMe = false});
  final String nickname, character;
  final int meters; // 이번 주 그 동네에서 걸은 거리
  final bool isMe;
}

/// 내가 걸은 동네 하나와 그 동네에서 내 순위
class MyArea {
  MyArea(this.area, this.meters, this.rank, this.people);
  final String area;
  final int meters, rank, people;
}

/// 동네 리더보드 한 줄 (3판, 2주 점수)
class BoardRow {
  BoardRow(this.rank, this.nickname, this.character, this.score, {this.isMe = false});
  final int rank, score;
  final String nickname, character;
  final bool isMe;
}

/// 동네 리더보드 (supabase/migrations/007_dong_board.sql)
class Board {
  Board(this.rows, this.people);
  final List<BoardRow> rows;

  /// 이번 2주에 점수가 있는 사람 수
  final int people;
  BoardRow? get me => rows.where((r) => r.isMe).firstOrNull;

  /// 내가 상위 몇 %인지 (1~100). 순위에 없으면 null
  int? get topPct {
    final m = me;
    if (m == null || people == 0) return null;
    return (m.rank / people * 100).ceil().clamp(1, 100);
  }
}

/// 한 동네의 1등 골목대장 (지난 2주 1등). 랜드마크를 세웠으면 자리도
class DongKing {
  DongKing({required this.dong, required this.nickname, required this.character, required this.isMe, this.title, this.sticker, this.pos, this.until});
  final String dong, nickname, character;
  final bool isMe;
  final String? title, sticker;
  final LatLng? pos;
  final DateTime? until;
  bool get placed => pos != null && sticker != null;
}

/// 친구 한 명. state: friend(친구) / sent(내가 요청함) / received(나에게 요청함)
class Friend {
  Friend(this.id, this.nickname, this.character, this.state);
  final String id, nickname, character, state;
  bool get isFriend => state == 'friend';
}

/// 친구가 나에게 보낸 스티커 기록 (받기 전)
class Gift {
  Gift({required this.id, required this.fromName, required this.fromCharacter, required this.lat, required this.lng,
      required this.stickerId, required this.title, required this.memo, this.photo, required this.madeAt});
  final String id, fromName, fromCharacter, stickerId, title, memo;
  final double lat, lng;

  /// 서버 저장소(gifts) 안 경로. 없으면 null
  final String? photo;
  final DateTime madeAt;
  LatLng get pos => LatLng(lat, lng);
}

/// 친구 요청 결과
enum FriendRequestResult { sent, accepted, already, self, tooMany, failed }

String _iso(DateTime t) => t.toUtc().toIso8601String();
DateTime _dt(Object? v) => DateTime.parse(v as String).toLocal();
DateTime? _dtOrNull(Object? v) => v == null ? null : _dt(v);

/// 서버와 주고받는 일. 로그인 안 했거나 인터넷이 없으면 조용히 건너뛴다(폰 DB가 먼저 저장하므로).
class Remote {
  static bool _ready = false;

  static Future<void> init() async {
    if (!supabaseConfigured) return;
    try {
      await Supabase.initialize(url: supabaseUrl, anonKey: supabaseAnonKey);
      _ready = true;
    } catch (_) {
      _ready = false;
    }
  }

  static bool get available => _ready;
  static SupabaseClient get _c => Supabase.instance.client;
  static User? get user => _ready ? _c.auth.currentUser : null;
  static bool get signedIn => user != null;
  static String? get email => user?.email;

  // ── 아이디 로그인 · 회원가입 ──
  /// 아이디 규칙: 영어 소문자·숫자·밑줄 4~20자 (서버 supabase/migrations/002_username_login.sql 과 같음)
  static final usernamePattern = RegExp(r'^[a-z0-9_]{4,20}$');

  /// 아이디 · 비밀번호 · 이메일로 가입한다. 이메일로 인증 메일이 간다.
  /// 성공: (signedIn: 바로 로그인됨 / checkEmail: 인증 메일 확인 필요, null), 실패: (null, 보여 줄 문장)
  static Future<(SignUpResult?, String?)> signUp({required String username, required String email, required String password}) async {
    if (!_ready) return (null, '서버 연결 설정이 아직 없어요');
    try {
      // 인증 메일 링크를 누르면 GitHub Pages의 "인증 완료" 화면이 열린다 (docs/auth/index.html)
      final r = await _c.auth.signUp(
        email: email,
        password: password,
        data: {'username': username.toLowerCase()},
        emailRedirectTo: emailConfirmedUrl,
      );
      // 이미 가입한 이메일이면 Supabase는 오류 대신 빈 계정을 돌려준다
      if (r.user != null && (r.user!.identities?.isEmpty ?? false)) {
        return (null, '이미 가입한 이메일이에요. 아이디로 로그인해 주세요');
      }
      return (r.session == null ? SignUpResult.checkEmail : SignUpResult.signedIn, null);
    } on AuthException catch (e) {
      // 아이디가 겹치면 서버 트리거가 막아서 "Database error saving new user"가 온다
      if (e.message.toLowerCase().contains('database error')) return (null, '이미 쓰고 있는 아이디예요');
      return (null, _authMessage(e.message));
    } catch (_) {
      return (null, '인터넷 연결을 확인해 주세요');
    }
  }

  /// 아이디(또는 이메일) + 비밀번호로 로그인. 성공하면 null, 실패하면 보여 줄 문장
  static Future<String?> signIn(String id, String password) async {
    if (!_ready) return '서버 연결 설정이 아직 없어요';
    final login = id.trim();
    try {
      if (login.contains('@')) {
        await _c.auth.signInWithPassword(email: login, password: password);
        return null;
      }
      // 아이디 로그인은 서버 함수가 대신 해 준다 (이메일을 앱에 내보내지 않으려고)
      // functions.invoke는 공개 키를 Authorization 헤더에도 넣는데, 새 방식 키(sb_publishable_)는
      // 그 자리에서 거절된다. 그래서 apikey 헤더만 붙여 직접 부른다.
      final data = await _callFunction('login-with-username', {'username': login.toLowerCase(), 'password': password});
      if (data == null) return '아이디 로그인 서버에 연결하지 못했어요. 인터넷을 확인해 주세요';
      if (data['ok'] == true && data['refresh_token'] is String) {
        await _c.auth.setSession(data['refresh_token'] as String);
        return null;
      }
      final err = data['error'];
      if (err == 'email_not_confirmed') return '이메일 인증을 먼저 마쳐 주세요. 가입할 때 받은 메일의 링크를 눌러 주세요';
      if (err == 'too_many') return '로그인 시도가 너무 많아요. 잠시 뒤에 다시 해 주세요';
      return '아이디나 비밀번호가 맞지 않아요';
    } on AuthException catch (e) {
      return _authMessage(e.message);
    } catch (_) {
      return '인터넷 연결을 확인해 주세요';
    }
  }

  /// Edge Function을 apikey 헤더만 붙여 부른다. JSON 답(Map)을 돌려주고, 실패하면 null.
  static Future<Map<String, dynamic>?> _callFunction(String name, Map<String, Object?> body) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.postUrl(Uri.parse('$supabaseUrl/functions/v1/$name'));
      req.headers.set('apikey', supabaseAnonKey);
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode(body)));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final text = await res.transform(utf8.decoder).join();
      final v = jsonDecode(text);
      return v is Map<String, dynamic> ? v : null;
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  /// 회원가입 화면에서 아이디 중복 확인. 확인할 수 없으면 false.
  static Future<bool> usernameTaken(String name) async {
    if (!_ready) return false;
    try {
      return await _c.rpc('username_taken', params: {'name': name.toLowerCase()}) == true;
    } catch (_) {
      return false;
    }
  }

  /// 인증 메일 다시 보내기. 성공하면 null
  static Future<String?> resendConfirmation(String email) async {
    if (!_ready) return '서버 연결 설정이 아직 없어요';
    try {
      await _c.auth.resend(type: OtpType.signup, email: email, emailRedirectTo: emailConfirmedUrl);
      return null;
    } on AuthException catch (e) {
      return _authMessage(e.message);
    } catch (_) {
      return '인터넷 연결을 확인해 주세요';
    }
  }

  /// 비밀번호 찾기 메일 보내기. 성공하면 null, 실패하면 보여 줄 문장.
  /// 메일 링크를 누르면 웹페이지(docs/auth/index.html)가 열려서 새 비밀번호를 정하고 아이디도 알려 준다.
  /// 앱의 기본 방식(PKCE)으로 보내면 메일을 연 그 폰의 앱에서만 링크가 통하므로,
  /// 인증 서버에 직접 요청해서 어느 기기·브라우저에서 열어도 되는 링크로 받는다.
  /// 가입하지 않은 이메일이어도 서버는 똑같이 성공으로 답한다 (가입 여부를 숨김).
  static Future<String?> sendPasswordReset(String email) async {
    if (!_ready) return '서버 연결 설정이 아직 없어요';
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final uri = Uri.parse('$supabaseUrl/auth/v1/recover').replace(queryParameters: {'redirect_to': emailConfirmedUrl});
      final req = await client.postUrl(uri);
      req.headers.set('apikey', supabaseAnonKey);
      req.headers.contentType = ContentType.json;
      req.add(utf8.encode(jsonEncode({'email': email.trim()})));
      final res = await req.close().timeout(const Duration(seconds: 15));
      final text = await res.transform(utf8.decoder).join();
      if (res.statusCode == 200) return null;
      if (res.statusCode == 429 || text.toLowerCase().contains('rate limit')) {
        return '메일을 너무 자주 보냈어요. 1시간쯤 뒤에 다시 해 주세요';
      }
      return '메일을 보내지 못했어요. 이메일 주소를 확인해 주세요';
    } catch (_) {
      return '인터넷 연결을 확인해 주세요';
    } finally {
      client.close();
    }
  }

  /// 카카오·구글 로그인 뒤 앱으로 돌아오는 주소. Supabase 대시보드 Redirect URLs에도 같은 값을 등록한다.
  static const redirectUrl = 'golmok://login-callback';

  /// 이메일 인증 링크를 누르면 열리는 페이지. Supabase Redirect URLs에도 등록한다.
  static const emailConfirmedUrl = 'https://ryu-ji-whan.github.io/golmok_flutter/auth/';

  /// 카카오·구글 로그인 화면(브라우저)을 연다. 로그인이 끝나면 [authChanges]로 signedIn이 온다.
  static Future<String?> signInWithProvider(OAuthProvider provider) async {
    if (!_ready) return '서버 연결 설정이 아직 없어요';
    try {
      // 카카오톡 앱·브라우저에 이미 로그인돼 있으면 바로 넘어가도록 바깥 브라우저로 연다
      final opened = await _c.auth.signInWithOAuth(provider, redirectTo: redirectUrl, authScreenLaunchMode: LaunchMode.externalApplication);
      return opened ? null : '로그인 화면을 열지 못했어요';
    } on AuthException catch (e) {
      return _authMessage(e.message);
    } catch (_) {
      return '인터넷 연결을 확인해 주세요';
    }
  }

  static Stream<AuthState>? get authChanges => _ready ? _c.auth.onAuthStateChange : null;

  /// 소셜 계정에 들어 있는 이름 (닉네임 칸을 미리 채울 때)
  static String? get displayName {
    final m = user?.userMetadata;
    if (m == null) return null;
    for (final k in ['nickname', 'name', 'full_name', 'preferred_username']) {
      final v = m[k];
      if (v is String && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  static Future<void> signOut() async {
    await flushExplored();
    if (!signedIn) return;
    try {
      await _c.auth.signOut();
    } catch (_) {}
  }

  static String _authMessage(String m) {
    final s = m.toLowerCase();
    if (s.contains('invalid login')) return '아이디나 비밀번호가 맞지 않아요';
    if (s.contains('not confirmed')) return '이메일 인증을 먼저 마쳐 주세요. 가입할 때 받은 메일의 링크를 눌러 주세요';
    if (s.contains('rate limit') || s.contains('security purposes')) return '잠시 뒤에 다시 해 주세요 (메일·로그인 횟수 제한)';
    if (s.contains('already registered') || s.contains('already been registered')) return '이미 가입한 이메일이에요. 아이디로 로그인해 주세요';
    if (s.contains('password')) return '비밀번호는 6자 이상으로 해 주세요';
    if (s.contains('email')) return '이메일 주소를 확인해 주세요';
    return m;
  }

  /// 서버에서 닉네임이 이미 쓰이는지. 확인할 수 없으면 false.
  static Future<bool> nicknameTaken(String name) async {
    if (!_ready) return false;
    try {
      final r = await _c.rpc('nickname_taken', params: {'name': name});
      return r == true;
    } catch (_) {
      return false;
    }
  }

  // ── 올리기 (실패해도 앱은 계속) ──
  static Future<void> _try(Future<void> Function() f) async {
    if (!signedIn) return;
    try {
      await f();
    } catch (_) {}
  }

  /// 닉네임이 겹치면 '이미 쓰고 있는 닉네임이에요', 성공·오프라인이면 null
  static Future<String?> saveProfile(Profile p) async {
    if (!signedIn) return null;
    try {
      await _c.from('profiles').upsert({
        'user_id': user!.id,
        'nickname': p.nickname,
        'character_id': p.characterId,
        'area_name': p.areaName,
        'provider': p.provider,
        'marketing': p.marketing,
        'joined_at': _iso(p.joinedAt),
      });
      return null;
    } on PostgrestException catch (e) {
      if (e.code == '23505') return '이미 쓰고 있는 닉네임이에요';
      return null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> saveWalk(Walk w) => _try(() => _c.from('walks').upsert({
        'id': w.id,
        'started_at': _iso(w.startedAt),
        'ended_at': w.endedAt == null ? null : _iso(w.endedAt!),
        'distance_m': w.distanceM,
        'new_cells': w.newCells,
        'path': w.path.map((p) => p.toLngLat()).toList(),
      }));

  static Future<void> saveSpot(Spot s) => _try(() => _c.from('spots').upsert({
        'id': s.id,
        'walk_id': s.walkId,
        'lat': s.lat,
        'lng': s.lng,
        'sticker_id': s.stickerId,
        'title': s.title,
        'memo': s.memo,
        'photo': s.photo,
        'visibility': s.visibility.name,
        'shared': s.shared,
        'created_at': _iso(s.createdAt),
        // 받은 기록일 때만 보낸다 (005 수정 전 서버에서도 일반 기록은 그대로 올라가게)
        if (s.fromName != null) 'from_name': s.fromName,
      }));

  static Future<void> deleteSpot(String id) => _try(() => _c.from('spots').delete().eq('id', id));

  static Future<void> addMarks(String kind, Iterable<String> ids) {
    final rows = [for (final id in ids) {'kind': kind, 'id': id}];
    if (rows.isEmpty) return Future.value();
    return _try(() => _c.from('marks').upsert(rows, ignoreDuplicates: true));
  }

  static Future<void> saveCoupon(Coupon c) => _try(() => _c.from('coupons').upsert({
        'id': c.id,
        'store_id': c.storeId,
        'title': c.title,
        'issued_at': _iso(c.issuedAt),
        'used_at': c.usedAt == null ? null : _iso(c.usedAt!),
      }));

  // 밝힌 칸은 걸을 때마다 생기므로 모아 뒀다가 20초마다 한 번에 올린다.
  // 칸 → 그 칸을 밝힐 때 있던 동네 (모르면 null)
  static final Map<String, String?> _pendingCells = {};
  static Timer? _flushTimer;

  static void addExplored(Iterable<String> cells, {String? area}) {
    if (!signedIn) return;
    for (final c in cells) {
      _pendingCells[c] = area ?? _pendingCells[c];
    }
    _flushTimer ??= Timer(const Duration(seconds: 20), flushExplored);
  }

  /// 동네를 모른 채 올린(또는 올릴) 칸에 동네 이름 채우기
  static void tagCells(Iterable<String> cells, String area) => addExplored(cells, area: area);

  // "동네|날짜" → 아직 서버에 안 보낸 걸은 거리(m)
  static final Map<String, double> _pendingMeters = {};

  /// 산책 중 걸은 거리를 동네·날짜별로 모아 둔다 (20초마다 서버에 더함)
  static void addAreaMeters(String area, double meters) {
    if (!signedIn || meters <= 0) return;
    final d = DateTime.now();
    final day = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final k = '$area|$day';
    _pendingMeters[k] = (_pendingMeters[k] ?? 0) + meters;
    _flushTimer ??= Timer(const Duration(seconds: 20), flushExplored);
  }

  static Future<void> _flushMeters() async {
    if (_pendingMeters.isEmpty || !signedIn) return;
    final items = Map<String, double>.from(_pendingMeters);
    _pendingMeters.clear();
    for (final e in items.entries) {
      final i = e.key.lastIndexOf('|');
      try {
        await _c.rpc('add_area_meters', params: {'area_name': e.key.substring(0, i), 'on_day': e.key.substring(i + 1), 'add_m': e.value});
      } catch (_) {
        // 실패하면 다음에 다시 보낸다
        _pendingMeters[e.key] = (_pendingMeters[e.key] ?? 0) + e.value;
      }
    }
  }

  static Future<void> flushExplored() async {
    _flushTimer?.cancel();
    _flushTimer = null;
    await _flushMeters();
    if (_pendingCells.isEmpty) return;
    final tagged = [for (final e in _pendingCells.entries) if (e.value != null) {'cell': e.key, 'area': e.value}];
    final plain = [for (final e in _pendingCells.entries) if (e.value == null) {'cell': e.key}];
    _pendingCells.clear();
    // 동네를 아는 칸은 동네 이름까지 덮어쓰고, 모르는 칸은 새로 생길 때만 넣는다 (있던 동네 이름을 지우지 않게)
    if (tagged.isNotEmpty) await _try(() => _c.from('explored').upsert(tagged, onConflict: 'user_id,cell'));
    if (plain.isNotEmpty) await _try(() => _c.from('explored').upsert(plain, onConflict: 'user_id,cell', ignoreDuplicates: true));
  }

  /// 서버의 내 밝힌 칸을 통째로 바꾼다 (칸 크기를 바꿀 때)
  static Future<void> replaceExplored(Set<String> cells) => _try(() async {
        await _c.from('explored').delete().eq('user_id', user!.id);
        final list = cells.toList();
        for (var i = 0; i < list.length; i += 500) {
          await _c.from('explored').upsert([for (final c in list.skip(i).take(500)) {'cell': c}], ignoreDuplicates: true);
        }
      });

  /// 처음 로그인할 때 이 폰에 있던 기록을 한꺼번에 올린다.
  static Future<void> uploadAll({
    required List<Walk> walks,
    required List<Spot> spots,
    required Set<String> explored,
    required Map<String, Set<String>> marks,
    required List<Coupon> coupons,
  }) async {
    for (final w in walks) {
      await saveWalk(w);
    }
    for (final s in spots) {
      await saveSpot(s);
    }
    final cells = explored.toList();
    for (var i = 0; i < cells.length; i += 500) {
      final chunk = [for (final c in cells.skip(i).take(500)) {'cell': c}];
      await _try(() => _c.from('explored').upsert(chunk, ignoreDuplicates: true));
    }
    for (final e in marks.entries) {
      await addMarks(e.key, e.value);
    }
    for (final c in coupons) {
      await saveCoupon(c);
    }
  }

  // ── 받아 오기 ──
  static Future<List<Map<String, dynamic>>> _all(String table, {String order = 'id'}) async {
    // Supabase는 한 번에 최대 1000줄을 주므로 나눠서 받는다.
    final out = <Map<String, dynamic>>[];
    for (var from = 0;; from += 1000) {
      final page = await _c.from(table).select().order(order).range(from, from + 999);
      out.addAll(page);
      if (page.length < 1000) break;
    }
    return out;
  }

  /// 내 서버 데이터 전체. 실패하면 null.
  static Future<RemoteData?> fetchAll() async {
    if (!signedIn) return null;
    try {
      final uid = user!.id;
      final prof = await _c.from('profiles').select().eq('user_id', uid).maybeSingle();
      final walks = await _all('walks', order: 'started_at');
      final spots = await _all('spots', order: 'created_at');
      final cells = await _all('explored', order: 'cell');
      final marks = await _all('marks', order: 'id');
      final coupons = await _all('coupons', order: 'issued_at');
      final markMap = <String, Set<String>>{};
      for (final m in marks) {
        markMap.putIfAbsent(m['kind'] as String, () => {}).add(m['id'] as String);
      }
      return RemoteData(
        profile: prof == null
            ? null
            : Profile(
                nickname: prof['nickname'] as String,
                characterId: prof['character_id'] as String,
                areaName: prof['area_name'] as String,
                provider: prof['provider'] as String,
                marketing: prof['marketing'] as bool,
                joinedAt: _dt(prof['joined_at']),
              ),
        walks: [
          for (final w in walks.reversed)
            Walk(
              id: w['id'] as String,
              startedAt: _dt(w['started_at']),
              endedAt: _dtOrNull(w['ended_at']),
              distanceM: (w['distance_m'] as num).toDouble(),
              newCells: w['new_cells'] as int,
              path: [
                for (final p in (w['path'] as List))
                  LatLng(((p as List)[1] as num).toDouble(), (p[0] as num).toDouble()),
              ],
            ),
        ],
        spots: [
          for (final s in spots.reversed)
            Spot(
              id: s['id'] as String,
              walkId: s['walk_id'] as String?,
              lat: (s['lat'] as num).toDouble(),
              lng: (s['lng'] as num).toDouble(),
              stickerId: s['sticker_id'] as String,
              title: s['title'] as String,
              memo: s['memo'] as String,
              photo: s['photo'] as String?,
              visibility: SpotVisibility.values.firstWhere((v) => v.name == s['visibility'], orElse: () => SpotVisibility.all),
              shared: s['shared'] as bool,
              createdAt: _dt(s['created_at']),
              fromName: s['from_name'] as String?,
            ),
        ],
        explored: {for (final c in cells) c['cell'] as String},
        marks: markMap,
        coupons: [
          for (final c in coupons.reversed)
            Coupon(
              id: c['id'] as String,
              storeId: c['store_id'] as String,
              title: c['title'] as String,
              issuedAt: _dt(c['issued_at']),
              usedAt: _dtOrNull(c['used_at']),
            ),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  /// 골목 피드. 로그인 안 했으면 [], 서버에서 못 받으면 null
  static Future<List<RemoteFeedPost>?> feed() async {
    if (!signedIn) return [];
    try {
      final rows = await _c.from('public_feed').select();
      final out = <RemoteFeedPost>[];
      for (final r in rows) {
        // 한 줄이 이상해도 나머지 글은 보여 준다
        try {
          out.add(RemoteFeedPost(
            r['id'] as String,
            (r['nickname'] as String?) ?? '이웃',
            (r['character_id'] as String?) ?? 'a00',
            (r['area_name'] as String?) ?? '',
            (r['sticker_id'] as String?) ?? 'a00',
            (r['title'] as String?) ?? '',
            (r['memo'] as String?) ?? '',
            r['created_at'] == null ? DateTime.now() : _dt(r['created_at']),
          ));
        } catch (_) {}
      }
      return out;
    } catch (e) {
      debugPrint('feed: $e');
      return null;
    }
  }

  /// 한 동네의 이번 주 순위 (그 동네에서 걸은 거리). 실패하면 null
  static Future<List<RemoteRank>?> areaLeaderboard(String area) async {
    if (!signedIn) return null;
    try {
      final rows = await _c.rpc('area_leaderboard', params: {'area_name': area, 'period_days': 7});
      return [
        for (final r in rows as List)
          RemoteRank(r['nickname'] as String, r['character_id'] as String, (r['meters'] as num).toInt(), isMe: r['is_me'] == true),
      ];
    } catch (_) {
      return null;
    }
  }

  /// 내가 이번 주 걸은 동네들과 동네마다 내 순위. 실패하면 null
  static Future<List<MyArea>?> myAreas() async {
    if (!signedIn) return null;
    try {
      final rows = await _c.rpc('my_areas', params: {'period_days': 7});
      return [
        for (final r in rows as List)
          MyArea(r['area'] as String, (r['meters'] as num).toInt(), (r['rank'] as num).toInt(), (r['people'] as num).toInt()),
      ];
    } catch (_) {
      return null;
    }
  }

  // ── 동네 리더보드 (supabase/migrations/007_dong_board.sql) ──
  /// 내 2주 점수 올리기 (점수 계산은 서버도 같은 식으로 다시 함)
  static Future<void> saveDongScore(String dong, {required int visits, required int streak, required double occupancy, required int meters}) =>
      _try(() => _c.rpc('save_dong_score', params: {'dong_code': dong, 'v': visits, 'st': streak, 'occ': occupancy, 'm': meters}));

  /// 한 동네 이번 2주 순위. 로그인 안 했거나 실패하면 null
  static Future<Board?> dongBoard(String dong) async {
    if (!signedIn) return null;
    try {
      final rows = await _c.rpc('dong_board', params: {'dong_code': dong}) as List;
      final list = [
        for (final r in rows)
          BoardRow((r['rank'] as num).toInt(), r['nickname'] as String, r['character_id'] as String, (r['score'] as num).toInt(), isMe: r['is_me'] == true),
      ];
      return Board(list, rows.isEmpty ? 0 : (rows.first['people'] as num).toInt());
    } catch (e) {
      debugPrint('dongBoard: $e');
      return null;
    }
  }

  /// 동네들의 1등 골목대장. 실패하면 null
  static Future<List<DongKing>?> dongKings(Iterable<String> dongs) async {
    if (!signedIn) return null;
    final list = dongs.toSet().take(200).toList();
    if (list.isEmpty) return const [];
    try {
      final rows = await _c.rpc('dong_kings_of', params: {'dong_codes': list}) as List;
      return [
        for (final r in rows)
          DongKing(
            dong: r['dong'] as String,
            nickname: r['nickname'] as String,
            character: r['character_id'] as String,
            isMe: r['is_me'] == true,
            title: r['title'] as String?,
            sticker: r['sticker_id'] as String?,
            pos: r['lat'] == null || r['lng'] == null ? null : LatLng((r['lat'] as num).toDouble(), (r['lng'] as num).toDouble()),
            until: r['until_day'] == null ? null : DateTime.tryParse(r['until_day'] as String),
          ),
      ];
    } catch (e) {
      debugPrint('dongKings: $e');
      return null;
    }
  }

  /// 1등 골목대장 랜드마크 내리기
  static Future<bool> unclaimKing(String dong) async {
    if (!signedIn) return false;
    try {
      await _c.rpc('unclaim_king', params: {'dong_code': dong});
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 1등 골목대장이 내 스티커 하나를 랜드마크로. 성공하면 null, 아니면 이유
  static Future<String?> claimKing(String dong, String spotId) async {
    if (!signedIn) return '로그인이 필요해요';
    try {
      final r = await _c.rpc('claim_king', params: {'dong_code': dong, 'spot': spotId});
      return r as String?;
    } catch (e) {
      debugPrint('claimKing: $e');
      return '서버에 연결하지 못했어요. 잠시 뒤 다시 해 주세요';
    }
  }

  /// 리더보드에 내 이름 숨기기
  static Future<bool> setHideRank(bool hide) async {
    if (!signedIn) return false;
    try {
      await _c.from('profiles').update({'hide_rank': hide}).eq('user_id', user!.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool?> hideRank() async {
    if (!signedIn) return null;
    try {
      final r = await _c.from('profiles').select('hide_rank').eq('user_id', user!.id).maybeSingle();
      return r?['hide_rank'] == true;
    } catch (_) {
      return null;
    }
  }

  // ── 친구 (supabase/migrations/005_friends_gifts.sql) ──
  /// 아이디 또는 닉네임으로 한 사람 찾기. 없으면 null, 서버 오류면 예외
  static Future<Friend?> findFriend(String q) async {
    final rows = await _c.rpc('find_friend', params: {'q': q.trim()}) as List;
    if (rows.isEmpty) return null;
    final r = rows.first as Map<String, dynamic>;
    return Friend(r['user_id'] as String, r['nickname'] as String, r['character_id'] as String, '');
  }

  static Future<FriendRequestResult> requestFriend(String userId) async {
    try {
      final r = await _c.rpc('request_friend', params: {'target': userId});
      return switch (r) {
        'sent' => FriendRequestResult.sent,
        'accepted' => FriendRequestResult.accepted,
        'already' => FriendRequestResult.already,
        'self' => FriendRequestResult.self,
        'too_many' => FriendRequestResult.tooMany,
        _ => FriendRequestResult.failed,
      };
    } catch (_) {
      return FriendRequestResult.failed;
    }
  }

  static Future<bool> answerFriend(String userId, bool ok) async {
    try {
      await _c.rpc('answer_friend', params: {'other': userId, 'ok': ok});
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> removeFriend(String userId) async {
    try {
      await _c.rpc('remove_friend', params: {'other': userId});
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 친구·요청 목록. 로그인 안 했거나 실패하면 null
  static Future<List<Friend>?> friends() async {
    if (!signedIn) return null;
    try {
      final rows = await _c.rpc('my_friends') as List;
      return [
        for (final r in rows)
          Friend(r['user_id'] as String, r['nickname'] as String, r['character_id'] as String, r['state'] as String),
      ];
    } catch (_) {
      return null;
    }
  }

  // ── 스티커 보내기 ──
  /// 친구에게 기록 하나를 보낸다. [photoBytes]가 있으면 사진도 올린다. 성공하면 null, 실패하면 보여 줄 문장
  static Future<String?> sendGift({
    required String toUser,
    required Spot spot,
    List<int>? photoBytes,
    String photoExt = '.jpg',
  }) async {
    if (!signedIn) return '로그인하면 친구에게 보낼 수 있어요';
    String? path;
    try {
      if (photoBytes != null) {
        path = '$toUser/${DateTime.now().millisecondsSinceEpoch}_${spot.id.hashCode.abs()}$photoExt';
        await _c.storage.from('gifts').uploadBinary(
              path,
              Uint8List.fromList(photoBytes),
              fileOptions: FileOptions(contentType: photoExt == '.png' ? 'image/png' : 'image/jpeg'),
            );
      }
      await _c.from('gifts').insert({
        'to_user': toUser,
        'lat': spot.lat,
        'lng': spot.lng,
        'sticker_id': spot.stickerId,
        'title': spot.title,
        'memo': spot.memo,
        'photo': path,
        'made_at': _iso(spot.createdAt),
      });
      return null;
    } on StorageException catch (e) {
      if (e.statusCode == '413') return '사진이 너무 커요';
      return '사진을 올리지 못했어요. 친구 사이인지 확인해 주세요';
    } on PostgrestException catch (_) {
      if (path != null) await _removeGiftPhoto(path);
      return '보내지 못했어요. 친구 사이인지 확인해 주세요';
    } catch (_) {
      if (path != null) await _removeGiftPhoto(path);
      return '인터넷 연결을 확인해 주세요';
    }
  }

  /// 나에게 온 스티커들. 로그인 안 했거나 실패하면 빈 목록
  static Future<List<Gift>> gifts() async {
    if (!signedIn) return [];
    try {
      final rows = await _c.rpc('my_gifts') as List;
      return [
        for (final r in rows)
          Gift(
            id: r['id'] as String,
            fromName: r['from_nickname'] as String,
            fromCharacter: r['from_character'] as String,
            lat: (r['lat'] as num).toDouble(),
            lng: (r['lng'] as num).toDouble(),
            stickerId: r['sticker_id'] as String,
            title: r['title'] as String,
            memo: (r['memo'] as String?) ?? '',
            photo: r['photo'] as String?,
            madeAt: _dt(r['made_at']),
          ),
      ];
    } catch (_) {
      return [];
    }
  }

  /// 받은 스티커 사진 받기. 없거나 실패하면 null
  static Future<Uint8List?> giftPhoto(String path) async {
    try {
      return await _c.storage.from('gifts').download(path);
    } catch (_) {
      return null;
    }
  }

  /// 받기·거절이 끝난 스티커를 서버에서 지운다 (사진 포함)
  static Future<bool> closeGift(Gift g) async {
    try {
      if (g.photo != null) await _removeGiftPhoto(g.photo!);
      await _c.from('gifts').delete().eq('id', g.id);
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _removeGiftPhoto(String path) async {
    try {
      await _c.storage.from('gifts').remove([path]);
    } catch (_) {}
  }
}
