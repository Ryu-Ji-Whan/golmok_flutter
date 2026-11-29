import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/heading.dart';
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
    // 폰이 랜드마크 쪽을 향하는지 확인 (아주 가까우면 방향이 흔들려서 건너뜀)
    if (d > 25) {
      final aimed = await showModalBottomSheet<bool>(
        context: context,
        isDismissible: true,
        backgroundColor: C.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
        builder: (_) => _AimSheet(landmark: l, from: s.lastPos!),
      );
      if (!mounted) return;
      if (aimed != true) {
        setState(() => _busy = false);
        return;
      }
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

  static final _chips = [
    ('all', '전체'),
    ('done', '획득'),
    for (final r in regions) (r.id, r.name),
  ];

  String _regionOf(Landmark l) {
    final d = Dongs.at(l.pos);
    return d == null ? '' : regionOfCode(d.code).id;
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

/// 찍기 전 조준: 폰(카메라)이 랜드마크 쪽을 향하는지 나침반으로 확인. ±35° 안에 0.6초 머물면 찍기 버튼이 켜진다
class _AimSheet extends StatefulWidget {
  const _AimSheet({required this.landmark, required this.from});
  final Landmark landmark;
  final LatLng from;

  @override
  State<_AimSheet> createState() => _AimSheetState();
}

class _AimSheetState extends State<_AimSheet> {
  static const tolerance = 35.0;
  StreamSubscription<double>? _sub;
  double? _heading;
  DateTime? _alignedSince;
  bool _noSensor = false;
  Timer? _wait;

  late final double _bearing = bearingTo(widget.from, widget.landmark.pos);

  @override
  void initState() {
    super.initState();
    _sub = Heading.stream().listen((h) {
      if (!mounted) return;
      final ok = angleDiff(_bearing, h).abs() <= tolerance;
      setState(() {
        _heading = h;
        if (ok) {
          _alignedSince ??= DateTime.now();
        } else {
          _alignedSince = null;
        }
      });
    });
    // 3초 안에 방향을 못 읽으면 (나침반 없는 폰) 방향 확인 없이 찍게 한다
    _wait = Timer(const Duration(seconds: 3), () {
      if (mounted && _heading == null) setState(() => _noSensor = true);
    });
  }

  @override
  void dispose() {
    _wait?.cancel();
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final h = _heading;
    final diff = h == null ? null : angleDiff(_bearing, h);
    final aligned = _alignedSince != null && DateTime.now().difference(_alignedSince!) > const Duration(milliseconds: 600);
    final ready = aligned || _noSensor;
    final l = widget.landmark;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('${l.name} 쪽으로 폰을 들어 주세요', textAlign: TextAlign.center, style: jua(22)),
          const SizedBox(height: 6),
          Text('카메라가 랜드마크를 향하면 찍기 버튼이 켜져요', style: TextStyle(fontSize: 13, color: C.muted)),
          const SizedBox(height: 18),
          SizedBox(
            width: 150,
            height: 150,
            child: Stack(alignment: Alignment.center, children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: ready ? C.mint : C.sand,
                  border: Border.all(color: ready ? C.leaf : C.line, width: 3),
                ),
              ),
              // 화살표: 랜드마크가 있는 쪽 (위 = 지금 카메라 방향)
              if (diff != null)
                Transform.rotate(
                  angle: diff * math.pi / 180,
                  child: Icon(Icons.navigation_rounded, size: 84, color: ready ? C.forest : C.orange),
                )
              else
                Icon(_noSensor ? Icons.explore_off_outlined : Icons.explore_outlined, size: 64, color: C.muted),
              Positioned(bottom: 10, child: Image.asset(l.image, width: 40, height: 40)),
            ]),
          ),
          const SizedBox(height: 12),
          Text(
            _noSensor
                ? '이 폰은 방향을 읽을 수 없어서 방향 확인 없이 찍어요'
                : diff == null
                    ? '방향을 읽는 중…'
                    : ready
                        ? '좋아요! 지금 방향으로 찍어 주세요'
                        : (diff > 0 ? '오른쪽으로 ${diff.round()}° 돌아 주세요' : '왼쪽으로 ${(-diff).round()}° 돌아 주세요'),
            style: TextStyle(fontWeight: FontWeight.w700, color: ready ? C.forest : C.orangeText),
          ),
          const SizedBox(height: 16),
          PrimaryButton(ready ? '이 방향으로 찍기' : '랜드마크 쪽을 향해 주세요', icon: Icons.photo_camera, color: C.orange,
              onPressed: ready ? () => Navigator.pop(context, true) : null),
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('그만두기', style: TextStyle(color: C.muted))),
        ]),
      ),
    );
  }
}
