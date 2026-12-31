import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../data/geo.dart';
import '../data/store.dart';
import '../theme.dart';

/// 지도 테마 (assets/map/cartoon_map.html 의 THEMES 와 같은 이름)
class MapTheme {
  const MapTheme(this.id, this.name, this.desc, this.colors);
  final String id, name, desc;

  /// 고르는 화면에 보여 줄 대표 색 (바탕, 건물, 길, 포인트)
  final List<Color> colors;
}

/// 3판(2026-12-31 사용자 결정): 기본·밤 산책·레트로·보물 지도 4가지만 (연필·수채화·벚꽃은 뺌)
const mapThemes = [
  MapTheme('pastel', '골목 파스텔', '기본 만화풍. 굵은 외곽선과 건물 그림자', [Color(0xFFFFF9ED), Color(0xFFFDE3CC), Color(0xFFFFE19A), Color(0xFF24322C)]),
  MapTheme('night', '밤 산책', '창문마다 불이 켜진 밤 골목, 가로등 길, 반짝이는 별', [Color(0xFF1B2140), Color(0xFF2C3358), Color(0xFFFFE6A3), Color(0xFFFFD46B)]),
  MapTheme('retro', '레트로 게임', '각진 길, 화면 격자와 주사선, 게임기 테두리', [Color(0xFFB9D77A), Color(0xFFF4D35E), Color(0xFFEE964B), Color(0xFF16210F)]),
  MapTheme('treasure', '보물 지도', '누런 종이에 그을린 테두리, 점선 길, 나침반', [Color(0xFFEFDCAE), Color(0xFFE6CF9C), Color(0xFF4A2E17), Color(0xFFA8321E)]),
];

/// 지도에 올릴 스티커 하나
class MapMark {
  const MapMark({required this.id, required this.pos, required this.sticker, required this.kind, this.label = '', this.from});
  final String id;
  final LatLng pos;
  final String sticker;

  /// spot(내 기록) / gift(친구가 보낸 스티커: 점선 테두리 + From 말풍선)
  final String kind;
  final String label;

  /// 친구가 보낸 스티커면 보낸 사람 닉네임
  final String? from;

  Map<String, Object> toJson() => {'id': id, 'lng': pos.lng, 'lat': pos.lat, 'sticker': sticker, 'kind': kind, 'label': label, if (from != null) 'from': from!};
}

/// 지도에 그릴 동네 하나
class MapRegion {
  const MapRegion({required this.id, required this.name, required this.rings, required this.center, this.open = false, this.clear = 0, this.tier, this.here = false, this.label = '', this.pct});
  final String id, name, label;
  final List<List<List<double>>> rings;
  final LatLng center;
  final bool open, here;
  final double clear;

  /// 칭호 단계 0~3 (해금한 동). 단계가 오를수록 동 안에 깃발·구름·왕관 장식이 늘어난다 (3판)
  final int? tier;

  /// 내 땅 점유율 글자 (이름표에 칭호와 함께 나옴)
  final String? pct;

  Map<String, Object> toJson() => {
        'id': id,
        'name': name,
        'label': label,
        'rings': rings,
        'center': center.toLngLat(),
        'open': open,
        'clear': clear,
        if (tier != null) 'tier': tier!,
        if (pct != null) 'pct': pct!,
        'here': here,
      };
}

/// 친구 방 지도에 그릴 경로 하나
class MapTrack {
  const MapTrack(this.path, this.color, {this.name = ''});
  final List<LatLng> path;
  final Color color;
  final String name;

  Map<String, Object> toJson() => {
        'coords': path.map((p) => p.toLngLat()).toList(),
        'color': '#${(color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        'name': name,
      };
}

/// 지도에 명령을 보내는 손잡이. 화면이 갖고 있다가 CartoonMap에 넘긴다.
class MapHandle {
  WebViewController? _c;
  bool ready = false;

  Future<void> _js(String fn, List<Object?> args) async {
    final c = _c;
    if (c == null || !ready) return;
    final a = args.map(jsonEncode).join(',');
    try {
      await c.runJavaScript('window.$fn($a)');
    } catch (_) {}
  }

  Future<void> goTo(LatLng p, {double? zoom}) => _js('goTo', [p.lng, p.lat, zoom]);
  Future<void> setFog(bool on) => _js('setFog', [on]);
  /// 동네들 (해금한 동 + 근처 잠긴 동). 안개·경계선·자물쇠·이름표를 그린다
  Future<void> setRegions(List<MapRegion> regions) => _js('setRegions', [regions.map((r) => r.toJson()).toList()]);

  /// 획득한 랜드마크 (입체 그림)
  Future<void> setLandmarks(List<Map<String, Object>> items) => _js('setLandmarks', [items]);

  /// 1등 골목대장이 세운 랜드마크 [{id: 동코드, name: 닉네임, title, sticker, lng, lat, me}]
  Future<void> setKings(List<Map<String, Object>> items) => _js('setKings', [items]);

  /// 내 땅(와드): 해금한 동은 흐리게 두고 스티커마다 반경 [radiusM] 원 안만 밝힌다. [on]이 false면 해금한 동을 다 맑게
  Future<void> setTerritory(bool on, List<LatLng> points, double radiusM) =>
      _js('setTerritory', [on, points.map((p) => p.toLngLat()).toList(), radiusM]);

  /// 날씨 효과 {kind: clear/clouds/fog/rain/snow/storm, amount: 0~1}, null이면 끔
  Future<void> setWeather(Map<String, Object>? w) => _js('setWeather', [w]);

  /// 랜드마크가 반짝 나타나는 효과
  Future<void> popLandmark(String id) => _js('popLandmark', [id]);

  /// 추억 앨범 지도: 도 칠하기 + 도·시 개수 거품 + 랜드마크 (확대 정도에 따라, 겹치면 숨김)
  Future<void> setAlbum(Map<String, Object> data) => _js('setAlbum', [data]);

  /// 추억 앨범: 스티커를 붙인 시들
  Future<void> setCities(List<Map<String, Object>> items) => _js('setCities', [items]);
  Future<void> setPath(List<LatLng> path) => _js('setPath', [path.map((p) => p.toLngLat()).toList()]);
  Future<void> setOldPaths(List<List<LatLng>> paths) =>
      _js('setOldPaths', [paths.map((path) => path.map((p) => p.toLngLat()).toList()).toList()]);
  Future<void> setMe(LatLng p) => _js('setMe', [p.lng, p.lat]);
  Future<void> setMarks(List<MapMark> marks) => _js('setSpots', [marks.map((m) => m.toJson()).toList()]);
  Future<void> setWobble(bool on) => _js('setWobble', [on]);

  /// 스티커 붙일 자리 표시 (null이면 지움)
  Future<void> setPick(LatLng? p) => _js('setPick', [p?.lng, p?.lat]);

  /// 지도 테마 바꾸기 (지도를 새로 그림, 표시하던 것은 그대로)
  Future<void> setTheme(String id) => _js('setTheme', [id]);

  /// 기록 스티커를 도장처럼 콩 찍기. [fly]면 화면 위에서 날아와 붙는다 (친구에게 받은 스티커)
  Future<void> stamp(String spotId, {bool fly = false}) => _js('stamp', [spotId, fly]);

  /// 친구 방: 사람마다 색이 다른 경로와 이름표
  Future<void> setTracks(List<MapTrack> tracks) => _js('setTracks', [tracks.map((t) => t.toJson()).toList()]);

  /// 점들이 한 화면에 다 들어오게 확대 (점 하나면 그 자리로 크게)
  Future<void> fitTo(List<LatLng> points, {double? maxZoom}) =>
      points.isEmpty ? Future.value() : _js('fitTo', [points.map((p) => p.toLngLat()).toList(), maxZoom]);
}

/// 만화풍 지도 (assets/map/cartoon_map.html 을 WebView로 띄운다)
class CartoonMap extends StatefulWidget {
  const CartoonMap({super.key, required this.handle, this.onReady, this.onTap, this.onEvent, this.theme});
  final MapHandle handle;

  /// 정하면 이 테마로 그린다 (테마 고르는 화면의 미리보기). 없으면 설정한 테마
  final String? theme;
  final VoidCallback? onReady;

  /// 지도 위 스티커를 눌렀을 때 (kind, id)
  final void Function(String kind, String id)? onTap;

  /// 그 밖의 지도 소식 (move, mapTap, decoTap, decoMove …) 전체
  final void Function(Map<String, dynamic> msg)? onEvent;

  @override
  State<CartoonMap> createState() => _CartoonMapState();
}

class _CartoonMapState extends State<CartoonMap> {
  late final WebViewController _c;
  bool _ready = false;
  bool _booted = false;
  String _theme = 'pastel';

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(C.cream)
      ..addJavaScriptChannel('Golmok', onMessageReceived: _onMessage)
      ..setNavigationDelegate(NavigationDelegate(onPageFinished: (_) => _boot()))
      ..loadFlutterAsset('assets/map/cartoon_map.html');
    widget.handle._c = _c;
  }

  /// 페이지가 열리면 고른 테마로 지도를 만든다
  Future<void> _boot() async {
    _booted = true;
    try {
      await _c.runJavaScript('window.boot(${jsonEncode(_theme)})');
    } catch (_) {}
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _follow();
  }

  @override
  void didUpdateWidget(CartoonMap old) {
    super.didUpdateWidget(old);
    _follow();
  }

  /// 설정한 테마(또는 미리보기 테마)가 바뀌면 지도에도 알린다
  void _follow() {
    final want = widget.theme ?? StoreScope.of(context).effectiveTheme;
    if (want == _theme) return;
    _theme = want;
    if (_booted) _c.runJavaScript('window.setTheme(${jsonEncode(want)})').catchError((_) {});
  }

  void _onMessage(JavaScriptMessage m) {
    final Map<String, dynamic> msg;
    try {
      msg = jsonDecode(m.message) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (msg['type']) {
      case 'ready':
        widget.handle.ready = true;
        if (mounted) setState(() => _ready = true);
        widget.onReady?.call();
      case 'tap':
        widget.onTap?.call(msg['kind'] as String, msg['id'] as String);
      case 'stamped':
        HapticFeedback.mediumImpact(); // 스티커가 콩 붙을 때 폰이 톡
        widget.onEvent?.call(msg);
      default:
        widget.onEvent?.call(msg);
    }
  }

  @override
  void dispose() {
    widget.handle.ready = false;
    widget.handle._c = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: WebViewWidget(
            controller: _c,
            gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
          ),
        ),
        if (!_ready)
          Positioned.fill(
            child: ColoredBox(
              color: C.cream,
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  CircularProgressIndicator(color: C.forest),
                  const SizedBox(height: 12),
                  Text('골목 지도를 그리는 중이에요', style: jua(18, color: C.forest)),
                ]),
              ),
            ),
          ),
      ]);
}
