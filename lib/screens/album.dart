import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/photo.dart';
import '../widgets/ui.dart';
import 'landmark.dart';
import 'spot_detail.dart';

/// 시 하나에 모인 내 기록 (친구에게 받은 스티커는 빼고)
class CityGroup {
  CityGroup(this.city, this.spots);
  final String city;
  final List<Spot> spots; // 최근 것 먼저
  int get photoCount => spots.fold(0, (n, s) => n + s.photos.length);
  int get dongCount => spots.map((s) => s.dong).whereType<String>().toSet().length;
  Region? get region => regionOfCity(city);
  List<String> get photos => [for (final sp in spots) ...sp.photos];
}

List<CityGroup> cityGroups(AppStore s) {
  final g = [for (final e in s.spotsByCity.entries) CityGroup(e.key, e.value)];
  g.sort((a, b) => b.spots.first.createdAt.compareTo(a.spots.first.createdAt));
  return g;
}

/// 전국 권역 지도 그림(assets/images/korea-regions.webp, tool/build_korea_regions.py)의 좌표 계산
class _KoreaProj {
  _KoreaProj(this.imgW, this.ox, this.oy);
  final double imgW, ox, oy;
  static const _w = 1001.0, _h = 1089.0, _k = 191.0;
  static final _cos = math.cos(36.3 * math.pi / 180);
  double get scale => imgW / _w;
  double get imgH => _h * scale;
  Offset of(LatLng p) => Offset((p.lng - 124.5) * _k * _cos * scale + ox, (38.7 - p.lat) * _k * scale + oy);
}

/// 탭 ② 추억 앨범: 큼직한 8권역 전국 지도 + 다녀온 시 거품 + 획득한 랜드마크
class AlbumTab extends StatelessWidget {
  const AlbumTab({super.key, required this.active});
  final bool active;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final groups = cityGroups(s);
    final top = MediaQuery.of(context).padding.top;
    final done = landmarks.where((l) => s.landmarksDone.contains(l.id)).length;
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(
          height: 560 + top,
          child: Stack(children: [
            Positioned.fill(child: _KoreaMap(groups: groups, top: top + 44)),
            Positioned(
              left: 16,
              top: top + 10,
              child: _Pill(
                label: '📔 추억 앨범',
                strong: true,
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CityListScreen())),
              ),
            ),
            Positioned(
              right: 16,
              top: top + 10,
              child: _Pill(
                label: '🏯 랜드마크 $done/${landmarks.length}',
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LandmarkBookScreen())),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          child: Column(children: [
            CardBox(
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                Stat('${groups.where((g) => g.city != '그 밖의 곳').length}곳', '다녀온 시'),
                Stat('${groups.fold<int>(0, (n, g) => n + g.spots.length)}개', '내 스티커'),
                Stat('$done/${landmarks.length}', '랜드마크'),
              ]),
            ),
            const SizedBox(height: 12),
            OutlineButton('📔 시별 앨범 보기 (${groups.length}곳)',
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CityListScreen()))),
            if (groups.isEmpty) ...[
              const SizedBox(height: 12),
              Text('아직 붙인 스티커가 없어요. 동네 지도에서 해금한 동네에 스티커를 붙이면 여기 시별로 모여요.',
                  textAlign: TextAlign.center, style: TextStyle(color: C.muted, height: 1.6)),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.onTap, this.strong = false});
  final String label;
  final VoidCallback onTap;
  final bool strong;

  @override
  Widget build(BuildContext context) => Material(
        color: C.white,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: strong ? 9 : 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              border: strong ? Border.all(color: C.forest, width: 2) : null,
              boxShadow: cardShadow,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(label, style: TextStyle(fontSize: strong ? 16 : 13, fontWeight: FontWeight.w800, color: C.forest)),
              Text(' ›', style: TextStyle(fontSize: strong ? 16 : 13, fontWeight: FontWeight.w800, color: C.orange)),
            ]),
          ),
        ),
      );
}

/// 전국 지도 + 시 거품 + 랜드마크. 두 손가락으로 크게 볼 수 있다
class _KoreaMap extends StatelessWidget {
  const _KoreaMap({required this.groups, required this.top});
  final List<CityGroup> groups;
  final double top;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      final imgW = w * 1.28;
      final pj = _KoreaProj(imgW, (w - imgW) / 2 + 15, top);
      // 시 거품: 그 시에 붙인 내 스티커들의 가운데. 겹치면 위로 비켜 선다
      final placed = <Rect>[];
      final bubbles = <Widget>[];
      final lines = <(Offset, Offset)>[];
      final sorted = groups.where((g) => g.city != '그 밖의 곳').toList()
        ..sort((a, b) => a.spots.first.lat.compareTo(b.spots.first.lat));
      for (final g in sorted) {
        final lat = g.spots.fold<double>(0, (n, x) => n + x.lat) / g.spots.length;
        final lng = g.spots.fold<double>(0, (n, x) => n + x.lng) / g.spots.length;
        final pt = pj.of(LatLng(lat, lng));
        const bw = 104.0, bh = 40.0;
        var r = Rect.fromLTWH((pt.dx - bw / 2).clamp(4, w - bw - 4), pt.dy - bh - 14, bw, bh);
        var tries = 0;
        while (placed.any((p) => p.overlaps(r.inflate(3))) && tries++ < 8) {
          r = r.translate(0, -(bh + 6));
        }
        placed.add(r);
        lines.add((pt, r.bottomCenter));
        bubbles.add(Positioned.fromRect(
          rect: r,
          child: GestureDetector(
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CityAlbumScreen(city: g.city))),
            child: Container(
              padding: const EdgeInsets.fromLTRB(4, 2, 8, 2),
              decoration: BoxDecoration(
                color: C.white,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0xFF24322C), width: 2.5),
                boxShadow: const [BoxShadow(color: Color(0x4D24322C), offset: Offset(2, 3))],
              ),
              child: Row(children: [
                StickerImg(g.spots.first.stickerId, size: 28),
                const SizedBox(width: 3),
                Expanded(
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(cityShort(g.city), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, height: 1.1, color: Color(0xFF24322C))),
                    Text('스티커 ${g.spots.length}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700, height: 1.1, color: Color(0xFFA4500B))),
                  ]),
                ),
              ]),
            ),
          ),
        ));
      }
      final lms = [
        for (final l in landmarks)
          if (s.landmarksDone.contains(l.id)) l,
      ];
      return InteractiveViewer(
        maxScale: 4,
        child: Container(
          color: const Color(0xFFCFE9F5),
          child: Stack(clipBehavior: Clip.hardEdge, children: [
            Positioned(left: pj.ox, top: pj.oy, width: imgW, height: pj.imgH, child: Image.asset('assets/images/korea-regions.webp', fit: BoxFit.fill)),
            for (final rg in regions)
              if (_labelAt[rg.id] != null)
                Positioned(
                  left: pj.of(_labelAt[rg.id]!).dx - 20,
                  top: pj.of(_labelAt[rg.id]!).dy - 10,
                  child: Text(rg.name, style: jua(15, color: const Color(0x7324322C))),
                ),
            for (final l in lms)
              Positioned(
                left: pj.of(l.pos).dx - 23,
                top: pj.of(l.pos).dy - 44,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandmarkScreen(landmark: l))),
                  child: Column(children: [
                    Image.asset(l.image, width: 46, height: 46),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      decoration: BoxDecoration(color: const Color(0xFFFFE9A8), borderRadius: BorderRadius.circular(999), border: Border.all(color: const Color(0xFF24322C), width: 1.5)),
                      child: Text(l.name, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Color(0xFF24322C))),
                    ),
                  ]),
                ),
              ),
            Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _Leaders(lines)))),
            ...bubbles,
          ]),
        ),
      );
    });
  }

  static const _labelAt = {
    'gyeonggi': LatLng(37.75, 127.35),
    'gangwon': LatLng(37.25, 128.55),
    'chung': LatLng(36.55, 127.0),
    'jeolla': LatLng(35.15, 126.95),
    'gbuk': LatLng(36.3, 128.75),
    'gnam': LatLng(35.4, 128.15),
    'jeju': LatLng(33.25, 126.2),
  };
}

/// 거품과 실제 자리를 잇는 점선 + 자리 점
class _Leaders extends CustomPainter {
  _Leaders(this.lines);
  final List<(Offset, Offset)> lines;

  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = const Color(0xFF24322C)
      ..strokeWidth = 2;
    for (final (a, b) in lines) {
      final d = b - a;
      final len = d.distance;
      for (var t = 0.0; t < len; t += 6) {
        canvas.drawLine(a + d * (t / len), a + d * (math.min(t + 3, len) / len), ink);
      }
      canvas.drawCircle(a, 5, Paint()..color = const Color(0xFFF39A45));
      canvas.drawCircle(a, 5, ink..style = PaintingStyle.stroke);
      ink.style = PaintingStyle.fill;
    }
  }

  @override
  bool shouldRepaint(covariant _Leaders old) => true;
}

/// 시별 앨범: 다녀온 시마다 하나씩. 표지 바탕은 권역 색, 위에 내 사진과 그 시에 붙인 스티커
class CityListScreen extends StatelessWidget {
  const CityListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = cityGroups(StoreScope.of(context));
    return Scaffold(
      appBar: AppBar(title: const Text('시별 앨범')),
      body: groups.isEmpty
          ? Center(child: Text('아직 앨범이 없어요', style: TextStyle(color: C.muted)))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              for (final g in groups) _CityCard(g),
            ]),
    );
  }
}

class _CityCard extends StatelessWidget {
  const _CityCard(this.g);
  final CityGroup g;

  @override
  Widget build(BuildContext context) {
    final rg = g.region;
    final bg = Color(rg?.color ?? 0xFFF2EEE4);
    final dark = Color(rg?.dark ?? 0xFF5E6A63);
    final photos = g.photos.take(2).toList();
    final st = <String>[];
    for (final sp in g.spots) {
      if (!st.contains(sp.stickerId)) st.add(sp.stickerId);
      if (st.length == 3) break;
    }
    const stickerAt = [Offset(0.58, 0.06), Offset(0.7, 0.45), Offset(0.84, 0.04)];
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: C.white,
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => CityAlbumScreen(city: g.city))),
          child: Column(children: [
            SizedBox(
              height: 150,
              child: LayoutBuilder(builder: (context, b) {
                final w = b.maxWidth;
                return Container(
                  color: bg,
                  child: Stack(children: [
                    for (var i = 0; i < 2; i++)
                      Positioned(
                        left: 14 + i * 92.0,
                        top: 18 + i * 6.0,
                        child: Transform.rotate(
                          angle: i == 0 ? -0.09 : 0.07,
                          child: Container(
                            width: 104,
                            height: 104,
                            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: const [BoxShadow(color: Color(0x4024322C), blurRadius: 10, offset: Offset(2, 4))]),
                            padding: const EdgeInsets.all(5),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: i < photos.length
                                  ? SpotPhoto(photos[i], width: 94, height: 94)
                                  : Container(color: C.sand, alignment: Alignment.center, child: StickerImg(g.spots.first.stickerId, size: 60)),
                            ),
                          ),
                        ),
                      ),
                    for (var i = 0; i < st.length; i++)
                      Positioned(left: w * stickerAt[i].dx, top: 150 * stickerAt[i].dy, child: Transform.rotate(angle: (i - 1) * 0.12, child: StickerImg(st[i], size: 58))),
                    if (rg != null) Positioned(right: 14, bottom: 8, child: Text(rg.name, style: jua(30, color: dark.withValues(alpha: 0.6)))),
                  ]),
                );
              }),
            ),
            Container(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: bg, width: 4))),
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(cityShort(g.city), style: jua(26)),
                      if (rg != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
                          decoration: BoxDecoration(color: dark, borderRadius: BorderRadius.circular(999)),
                          child: Text(rg.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
                        ),
                      ],
                    ]),
                    Text('${formatDate(g.spots.last.createdAt)} ~ ${formatDate(g.spots.first.createdAt)} · 내 스티커 ${g.spots.length} · 사진 ${g.photoCount}',
                        style: TextStyle(fontSize: 12, color: C.muted)),
                  ]),
                ),
                if (g.photoCount > 0)
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PhotoPlayScreen(city: g.city))),
                    style: FilledButton.styleFrom(backgroundColor: C.forest, shape: const StadiumBorder(), visualDensity: VisualDensity.compact),
                    child: const Text('▶ 이어 보기'),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

/// 시 하나의 앨범: 붙인 스티커를 시간 순서로 쭉
class CityAlbumScreen extends StatefulWidget {
  const CityAlbumScreen({super.key, required this.city});
  final String city;

  @override
  State<CityAlbumScreen> createState() => _CityAlbumScreenState();
}

class _CityAlbumScreenState extends State<CityAlbumScreen> {
  bool _oldFirst = true;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final list = [...?s.spotsByCity[widget.city]];
    list.sort((a, b) => _oldFirst ? a.createdAt.compareTo(b.createdAt) : b.createdAt.compareTo(a.createdAt));
    final photos = list.fold<int>(0, (n, x) => n + x.photos.length);
    final dongs = list.map((x) => x.dong).whereType<String>().toSet().length;
    final lms = landmarks.where((l) => s.landmarksDone.contains(l.id) && Dongs.at(l.pos)?.city == widget.city).length;
    final children = <Widget>[
      CardBox(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Stat('${list.length}', '내 스티커'),
          Stat('$photos장', '사진'),
          Stat('$dongs곳', '동네'),
          Stat('$lms', '랜드마크'),
        ]),
      ),
    ];
    String? lastDay;
    for (final sp in list) {
      final day = formatDate(sp.createdAt);
      if (day != lastDay) {
        lastDay = day;
        children.add(Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Row(children: [
            Container(width: 12, height: 12, decoration: BoxDecoration(color: C.orange, shape: BoxShape.circle, border: Border.all(color: C.ink, width: 2))),
            const SizedBox(width: 8),
            Text(day, style: jua(20)),
          ]),
        ));
      }
      children.add(_AlbumEntry(sp));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('${cityShort(widget.city)} 앨범'),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _oldFirst = !_oldFirst),
            icon: Icon(Icons.swap_vert, color: C.forest),
            label: Text(_oldFirst ? '처음부터' : '최근부터', style: TextStyle(color: C.forest, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: list.isEmpty
          ? Center(child: Text('기록이 없어요', style: TextStyle(color: C.muted)))
          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 100), children: children),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: photos == 0
          ? null
          : Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: PrimaryButton('▶ 사진 이어 보기 ($photos장)',
                  onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PhotoPlayScreen(city: widget.city)))),
            ),
    );
  }
}

class _AlbumEntry extends StatelessWidget {
  const _AlbumEntry(this.sp);
  final Spot sp;

  @override
  Widget build(BuildContext context) {
    final d = Dongs.byCode(sp.dong);
    final t = sp.createdAt;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: CardBox(
        padding: EdgeInsets.zero,
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpotDetailScreen(spotId: sp.id))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (sp.photos.isNotEmpty)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(R.card)),
              child: SizedBox(
                height: 150,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: sp.photos.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 3),
                  itemBuilder: (_, i) => SpotPhoto(sp.photos[i], width: i == 0 ? 220 : 150, height: 150),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              StickerImg(sp.stickerId, size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sp.title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  Text(
                    [if (d != null) d.name, '${t.hour}:${t.minute.toString().padLeft(2, '0')}', if (sp.photos.isNotEmpty) '사진 ${sp.photos.length}', if (sp.via != null) '추천: ${sp.via}']
                        .join(' · '),
                    style: TextStyle(fontSize: 12, color: C.muted),
                  ),
                  if (sp.memo.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(sp.memo, style: const TextStyle(fontSize: 14, height: 1.5)),
                  ],
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// 사진 이어 보기: 그 시에서 찍은 사진을 시간 순서대로 전체 화면으로. 장소가 바뀌어도 계속 넘어간다
class PhotoPlayScreen extends StatefulWidget {
  const PhotoPlayScreen({super.key, required this.city});
  final String city;

  @override
  State<PhotoPlayScreen> createState() => _PhotoPlayScreenState();
}

class _PhotoPlayScreenState extends State<PhotoPlayScreen> {
  late final List<(Spot, String)> _items = () {
    final list = [...?StoreScope.read(context).spotsByCity[widget.city]]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return [
      for (final sp in list)
        for (final ph in sp.photos) (sp, ph),
    ];
  }();
  final _page = PageController();
  int _i = 0;
  Timer? _auto;

  @override
  void dispose() {
    _auto?.cancel();
    _page.dispose();
    super.dispose();
  }

  void _go(int d) {
    final n = (_i + d).clamp(0, _items.length - 1);
    _page.animateToPage(n, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
  }

  void _toggleAuto() {
    if (_auto != null) {
      _auto!.cancel();
      setState(() => _auto = null);
      return;
    }
    setState(() => _auto = Timer.periodic(const Duration(seconds: 3), (_) {
          if (_i >= _items.length - 1) {
            _toggleAuto();
          } else {
            _go(1);
          }
        }));
  }

  @override
  Widget build(BuildContext context) {
    if (_items.isEmpty) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('사진이 없어요')));
    }
    final (sp, _) = _items[_i];
    final d = Dongs.byCode(sp.dong);
    final placeChanged = _i > 0 && _items[_i - 1].$1.id != sp.id;
    final top = MediaQuery.of(context).padding.top;
    return Scaffold(
      backgroundColor: const Color(0xFF111111),
      body: Stack(children: [
        PageView.builder(
          controller: _page,
          itemCount: _items.length,
          onPageChanged: (i) => setState(() => _i = i),
          itemBuilder: (_, i) => Center(child: SpotPhoto(_items[i].$2, width: double.infinity, fit: BoxFit.contain)),
        ),
        // 화면 왼쪽·오른쪽을 누르면 이전·다음
        Positioned(left: 0, top: top + 90, bottom: 170, width: 90, child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: () => _go(-1))),
        Positioned(right: 0, top: top + 90, bottom: 170, width: 90, child: GestureDetector(behavior: HitTestBehavior.translucent, onTap: () => _go(1))),
        Positioned(
          left: 12,
          right: 12,
          top: top + 8,
          child: Column(children: [
            Row(children: [
              for (var k = 0; k < _items.length; k++)
                Expanded(
                  child: Container(
                    height: 3,
                    margin: const EdgeInsets.symmetric(horizontal: 1.5),
                    decoration: BoxDecoration(color: k <= _i ? Colors.white : Colors.white30, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Text('${cityShort(widget.city)} · ${_i + 1}/${_items.length}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
              const Spacer(),
              IconButton(
                tooltip: _auto == null ? '자동 넘기기' : '멈추기',
                onPressed: _toggleAuto,
                icon: Icon(_auto == null ? Icons.play_arrow_rounded : Icons.pause_rounded, color: Colors.white),
              ),
              IconButton(tooltip: '닫기', onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
            ]),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            padding: EdgeInsets.fromLTRB(18, 50, 18, MediaQuery.of(context).padding.bottom + 24),
            decoration: const BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Color(0xC0000000)])),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              if (placeChanged)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: const Color(0xFFF39A45), borderRadius: BorderRadius.circular(999)),
                  child: const Text('📍 다음 장소', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Color(0xFF24322C))),
                ),
              Row(children: [
                StickerImg(sp.stickerId, size: 52),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sp.title, style: jua(22, color: Colors.white)),
                    Text('${formatDate(sp.createdAt)}${d != null ? ' · ${d.name}' : ''}', style: const TextStyle(fontSize: 12, color: Colors.white70)),
                  ]),
                ),
              ]),
            ]),
          ),
        ),
      ]),
    );
  }
}
