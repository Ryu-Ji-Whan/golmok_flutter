import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/cartoon_map.dart';
import '../widgets/map_layers.dart';
import '../widgets/photo.dart';
import '../widgets/ui.dart';
import 'landmark.dart';
import 'spot_detail.dart';

/// 시 하나에 모인 기록
class CityGroup {
  CityGroup(this.city, this.spots);
  final String city;
  final List<Spot> spots; // 최근 것 먼저
  int get photoCount => spots.fold(0, (n, s) => n + s.photos.length);
  int get dongCount => spots.map((s) => s.dong).whereType<String>().toSet().length;
}

List<CityGroup> cityGroups(AppStore s) {
  final g = [for (final e in s.spotsByCity.entries) CityGroup(e.key, e.value)];
  g.sort((a, b) => b.spots.first.createdAt.compareTo(a.spots.first.createdAt));
  return g;
}

/// 탭 ② 추억 앨범: 전국 지도에서 스티커를 붙인 시를 모아 보고, 시를 누르면 그 시의 앨범(시간 순)
class AlbumTab extends StatefulWidget {
  const AlbumTab({super.key, required this.active});
  final bool active;

  @override
  State<AlbumTab> createState() => _AlbumTabState();
}

class _AlbumTabState extends State<AlbumTab> {
  final _map = MapHandle();

  @override
  void didUpdateWidget(AlbumTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _sync();
  }

  Future<void> _ready() async {
    await _map.setFog(false);
    await _sync();
  }

  Future<void> _sync() async {
    if (!_map.ready) return;
    final s = StoreScope.read(context);
    final groups = cityGroups(s);
    final items = <Map<String, Object>>[];
    final pts = <LatLng>[];
    for (final g in groups) {
      final dongs = Dongs.all.where((d) => d.city == g.city).toList();
      if (dongs.isEmpty) continue; // '그 밖의 곳'
      final rings = [for (final d in dongs) ...d.ringsLngLat()];
      // 거품은 내가 붙인 스티커들 가운데에
      final lat = g.spots.fold<double>(0, (n, x) => n + x.lat) / g.spots.length;
      final lng = g.spots.fold<double>(0, (n, x) => n + x.lng) / g.spots.length;
      pts.add(LatLng(lat, lng));
      items.add({'id': g.city, 'name': cityShort(g.city), 'count': g.spots.length, 'sticker': g.spots.first.stickerId, 'lng': lng, 'lat': lat, 'rings': rings});
    }
    await _map.setCities(items);
    await _map.setLandmarks([
      for (final m in buildLandmarks(s))
        if (m['done'] == true) m,
    ]);
    if (pts.length >= 2) {
      await _map.fitTo(pts, maxZoom: 11);
    } else if (pts.length == 1) {
      await _map.goTo(pts.first, zoom: 10.5);
    } else {
      await _map.goTo(const LatLng(36.3, 127.8), zoom: 6.2);
    }
  }

  void _open(String city) {
    final g = cityGroups(StoreScope.read(context)).where((x) => x.city == city).firstOrNull;
    if (g != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => CityAlbumScreen(city: g.city)));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final groups = cityGroups(s);
    final done = landmarks.where((l) => s.landmarksDone.contains(l.id)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('추억 앨범')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(R.big),
          child: Container(
            height: 300,
            decoration: BoxDecoration(border: Border.all(color: C.ink, width: 2), borderRadius: BorderRadius.circular(R.big)),
            child: CartoonMap(
              handle: _map,
              onReady: _ready,
              onTap: (k, id) {
                if (k == 'city') {
                  _open(id);
                } else if (k == 'landmark') {
                  final l = landmarkById(id);
                  if (l != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandmarkScreen(landmark: l)));
                }
              },
            ),
          ),
        ),
        const SizedBox(height: 12),
        CardBox(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            Stat('${groups.where((g) => g.city != '그 밖의 곳').length}곳', '다녀온 시'),
            Stat('${s.spots.length}개', '스티커'),
            Stat('${groups.fold<int>(0, (n, g) => n + g.photoCount)}장', '사진'),
          ]),
        ),
        SectionTitle('시별 앨범 ${groups.length}'),
        if (groups.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Column(children: [
              const StickerImg('a02', size: 90),
              const SizedBox(height: 8),
              Text('아직 붙인 스티커가 없어요.\n동네 지도에서 해금한 동네에 스티커를 붙이면 여기 시별로 모여요.',
                  textAlign: TextAlign.center, style: TextStyle(color: C.muted, height: 1.6)),
            ]),
          )
        else
          for (final g in groups) _CityCard(g, onTap: () => _open(g.city)),
        if (done.isNotEmpty) ...[
          SectionTitle('모은 랜드마크 ${done.length}/${landmarks.length}'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final l in landmarks)
              GestureDetector(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandmarkScreen(landmark: l))),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: s.landmarksDone.contains(l.id) ? const Color(0xFFFFE9A8) : C.sand,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(s.landmarksDone.contains(l.id) ? '${l.emoji} ${l.name}' : '❔ ${l.name}',
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: s.landmarksDone.contains(l.id) ? C.ink : C.muted)),
                ),
              ),
          ]),
        ],
      ]),
    );
  }
}

class _CityCard extends StatelessWidget {
  const _CityCard(this.g, {required this.onTap});
  final CityGroup g;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photos = [for (final sp in g.spots) ...sp.photos].take(3).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CardBox(
        padding: const EdgeInsets.all(12),
        onTap: onTap,
        child: Row(children: [
          SizedBox(
            width: 84,
            height: 84,
            child: Stack(clipBehavior: Clip.none, children: [
              if (photos.isEmpty)
                Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(16)),
                  alignment: Alignment.center,
                  child: StickerImg(g.spots.first.stickerId, size: 64),
                )
              else
                for (var i = photos.length - 1; i >= 0; i--)
                  Positioned(
                    left: i * 6.0,
                    top: i * 4.0,
                    child: Transform.rotate(
                      angle: (i - 1) * 0.06,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), boxShadow: cardShadow),
                        child: ClipRRect(borderRadius: BorderRadius.circular(8), child: SpotPhoto(photos[i], width: 70, height: 70)),
                      ),
                    ),
                  ),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(cityShort(g.city), style: jua(24)),
              const SizedBox(height: 2),
              Text('스티커 ${g.spots.length} · 사진 ${g.photoCount} · 동네 ${g.dongCount}', style: TextStyle(fontSize: 12, color: C.muted)),
              Text('${formatDate(g.spots.last.createdAt)} ~ ${formatDate(g.spots.first.createdAt)}', style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          Icon(Icons.chevron_right, color: C.muted),
        ]),
      ),
    );
  }
}

/// 시 하나의 앨범: 붙인 스티커를 시간 순서로 쭉, 사진은 넘겨 보기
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
    final children = <Widget>[];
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
          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: children),
    );
  }
}

class _AlbumEntry extends StatefulWidget {
  const _AlbumEntry(this.sp);
  final Spot sp;

  @override
  State<_AlbumEntry> createState() => _AlbumEntryState();
}

class _AlbumEntryState extends State<_AlbumEntry> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final sp = widget.sp;
    final d = Dongs.byCode(sp.dong);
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
                height: 220,
                child: Stack(children: [
                  PageView.builder(
                    itemCount: sp.photos.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => SpotPhoto(sp.photos[i], width: double.infinity),
                  ),
                  if (sp.photos.length > 1)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: Pill('${_page + 1}/${sp.photos.length}', bg: Colors.black54, fg: Colors.white),
                    ),
                  Positioned(right: 8, bottom: 6, child: StickerImg(sp.stickerId, size: 58)),
                ]),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (sp.photos.isEmpty) ...[StickerImg(sp.stickerId, size: 52), const SizedBox(width: 10)],
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(sp.title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    [if (d != null) d.name, '${sp.createdAt.hour}:${sp.createdAt.minute.toString().padLeft(2, '0')}', if (sp.fromName != null) '${sp.fromName}님 추천']
                        .join(' · '),
                    style: TextStyle(fontSize: 12, color: C.muted),
                  ),
                  if (sp.memo.isNotEmpty) ...[
                    const SizedBox(height: 6),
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
