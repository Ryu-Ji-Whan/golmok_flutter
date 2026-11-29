import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/map_layers.dart';
import '../widgets/photo.dart';
import '../widgets/ui.dart';
import 'celebrate.dart';

/// 랜드마크 미션: 그 근처에서 랜드마크가 다 보이게 사진을 찍으면 내 지도에 랜드마크가 생긴다.
/// 지금은 "근처(GPS) + 그 자리에서 카메라로 찍은 사진"으로 인정한다. 사진 속에 랜드마크가 정말 있는지는 아직 확인하지 않는다.
class LandmarkScreen extends StatefulWidget {
  const LandmarkScreen({super.key, required this.landmark});
  final Landmark landmark;

  @override
  State<LandmarkScreen> createState() => _LandmarkScreenState();
}

class _LandmarkScreenState extends State<LandmarkScreen> {
  bool _busy = false;

  Future<void> _shoot() async {
    final s = StoreScope.read(context);
    final l = widget.landmark;
    setState(() => _busy = true);
    final r = await s.locate();
    if (!mounted) return;
    if (r != LocateResult.ok || s.lastPos == null) {
      setState(() => _busy = false);
      toast(context, '위치를 켜야 미션을 확인할 수 있어요');
      return;
    }
    final d = distanceM(s.lastPos!, l.pos);
    if (d > l.radiusM) {
      setState(() => _busy = false);
      toast(context, '${l.name}에서 ${formatDistance(d)} 떨어져 있어요. ${formatDistance(l.radiusM)} 안으로 가서 찍어 주세요');
      return;
    }
    String? photo;
    try {
      photo = await Photos.pick(ImageSource.camera);
    } on PhotoError catch (e) {
      if (mounted) toast(context, e.message);
    }
    if (!mounted) return;
    if (photo == null) {
      setState(() => _busy = false);
      return;
    }
    await s.completeLandmark(l, photo);
    if (!mounted) return;
    setState(() => _busy = false);
    await showCelebrations(context);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final l = widget.landmark;
    final done = s.landmarksDone.contains(l.id);
    final photo = s.landmarkPhotos[l.id];
    final dist = s.lastPos == null ? null : distanceM(s.lastPos!, l.pos);
    return Scaffold(
      appBar: AppBar(title: const Text('랜드마크 미션')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(R.big),
          child: Container(
            height: 230,
            color: done ? const Color(0xFFFFE9A8) : C.sand,
            child: Stack(fit: StackFit.expand, children: [
              if (photo != null) SpotPhoto(photo),
              Align(
                alignment: photo != null ? Alignment.bottomRight : Alignment.center,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: _LmArt(l, done: done, size: photo != null ? 80 : 160),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 16),
        Text(l.name, style: jua(28)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          Pill(done ? '미션 성공' : '미션 진행 전', bg: done ? C.peach : C.sand, fg: done ? C.orangeText : C.muted),
          if (dist != null) Pill('여기서 ${formatDistance(dist)}'),
        ]),
        const SizedBox(height: 14),
        CardBox(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('미션', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(l.hint, style: const TextStyle(fontSize: 15, height: 1.5)),
            const SizedBox(height: 8),
            Text('${eulReul(l.name)} 중심으로 ${formatDistance(l.radiusM)} 안에서 카메라로 찍어야 인정돼요. 성공하면 내 지도에 ${iGa(l.name)} 금빛으로 표시돼요.',
                style: TextStyle(fontSize: 13, color: C.muted, height: 1.5)),
          ]),
        ),
        const SizedBox(height: 24),
        if (!done)
          PrimaryButton(_busy ? '확인 중…' : '사진 찍어서 미션 깨기', icon: Icons.photo_camera, onPressed: _busy ? null : _shoot)
        else
          OutlineButton('다시 찍기', icon: Icons.photo_camera_outlined, onPressed: _busy ? null : _shoot),
      ]),
    );
  }
}

/// 랜드마크 입체 그림 (아직이면 회색)
class _LmArt extends StatelessWidget {
  const _LmArt(this.l, {required this.done, this.size = 80});
  final Landmark l;
  final bool done;
  final double size;

  @override
  Widget build(BuildContext context) {
    final img = Image.asset(l.image, width: size, height: size);
    if (done) return img;
    return Opacity(
      opacity: 0.5,
      child: ColorFiltered(colorFilter: const ColorFilter.matrix(<double>[0.33, 0.33, 0.33, 0, 20, 0.33, 0.33, 0.33, 0, 20, 0.33, 0.33, 0.33, 0, 20, 0, 0, 0, 1, 0]), child: img),
    );
  }
}

/// 랜드마크 도감: 랜드마크는 계속 늘어나므로 목록은 따로. 획득한 것만 지도에 선다
class LandmarkBookScreen extends StatefulWidget {
  const LandmarkBookScreen({super.key});

  @override
  State<LandmarkBookScreen> createState() => _LandmarkBookScreenState();
}

class _LandmarkBookScreenState extends State<LandmarkBookScreen> {
  String _filter = 'all'; // all / done / 권역 id

  static const _chips = [
    ('all', '전체'),
    ('done', '획득'),
    ('seoul', '서울'),
    ('gyeonggi', '경기·인천'),
    ('gangwon', '강원'),
    ('chung', '충청'),
    ('jeolla', '전라'),
    ('gyeong', '경상'),
    ('jeju', '제주'),
  ];

  String _regionOf(Landmark l) {
    final d = Dongs.at(l.pos);
    final r = d == null ? '' : regionOfCode(d.code).id;
    return r == 'gbuk' || r == 'gnam' ? 'gyeong' : r;
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final here = s.lastPos;
    double dist(Landmark l) => here == null ? 0 : distanceM(here, l.pos);
    final all = [...landmarks]..sort((a, b) {
        final da = s.landmarksDone.contains(a.id), db = s.landmarksDone.contains(b.id);
        if (da != db) return da ? -1 : 1;
        return dist(a).compareTo(dist(b));
      });
    final list = all.where((l) => switch (_filter) {
          'all' => true,
          'done' => s.landmarksDone.contains(l.id),
          _ => _regionOf(l) == _filter,
        });
    final done = s.landmarksDone.length;
    final todo = all.where((l) => !s.landmarksDone.contains(l.id)).toList()..sort((a, b) => dist(a).compareTo(dist(b)));
    final near = here == null || todo.isEmpty ? null : todo.first;
    return Scaffold(
      appBar: AppBar(title: const Text('랜드마크 도감')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        CardBox(
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('모은 랜드마크', style: TextStyle(fontSize: 12, color: C.muted)),
                Text.rich(TextSpan(children: [
                  TextSpan(text: '$done ', style: jua(30, color: C.forest)),
                  TextSpan(text: '/ ${landmarks.length}', style: jua(18, color: C.muted)),
                ])),
                const SizedBox(height: 6),
                TierBar(done / landmarks.length, color: C.orange, bg: C.lineSoft),
              ]),
            ),
            const SizedBox(width: 12),
            Image.asset('assets/images/lm/hwaseong.webp', width: 64, height: 64),
          ]),
        ),
        if (near != null) ...[
          const SizedBox(height: 10),
          InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandmarkScreen(landmark: near))),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                _LmArt(near, done: false, size: 60),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('가장 가까운 미션 · ${near.name}', style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text('여기서 ${formatDistance(dist(near))} · ${formatDistance(near.radiusM)} 안에서 찍으면 획득',
                        style: TextStyle(fontSize: 12, color: C.orangeText)),
                  ]),
                ),
              ]),
            ),
          ),
        ],
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (id, label) in _chips)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(id == 'done' ? '$label $done' : label),
                  selected: _filter == id,
                  selectedColor: C.forest,
                  showCheckmark: false,
                  labelStyle: TextStyle(color: _filter == id ? C.white : C.muted, fontWeight: FontWeight.w700),
                  backgroundColor: C.white,
                  onSelected: (_) => setState(() => _filter = id),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 6),
        Text('랜드마크는 계속 늘어나요 · 획득한 것만 지도에 서요', style: TextStyle(fontSize: 12, color: C.muted)),
        const SizedBox(height: 10),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.78,
          children: [
            for (final l in list)
              CardBox(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandmarkScreen(landmark: l))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(
                    height: 92,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: s.landmarksDone.contains(l.id) ? null : C.sand,
                      gradient: s.landmarksDone.contains(l.id) ? const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFFFF4D6), Color(0xFFFFE9A8)]) : null,
                    ),
                    alignment: Alignment.bottomCenter,
                    child: _LmArt(l, done: s.landmarksDone.contains(l.id), size: 86),
                  ),
                  const SizedBox(height: 8),
                  Text(l.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                  Text(l.area, style: TextStyle(fontSize: 12, color: C.muted)),
                  const SizedBox(height: 4),
                  Text(
                    s.landmarksDone.contains(l.id) ? '✅ 획득' : (here == null ? '📸 미션' : '📸 여기서 ${formatDistance(dist(l))}'),
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: s.landmarksDone.contains(l.id) ? C.forest : C.orangeText),
                  ),
                ]),
              ),
          ],
        ),
      ]),
    );
  }
}
