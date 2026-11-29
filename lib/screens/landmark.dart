import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;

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
                  child: Container(
                    width: photo != null ? 64 : 110,
                    height: photo != null ? 64 : 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: done ? const Color(0xFFF7C548) : C.white,
                      border: Border.all(color: C.ink, width: 3),
                    ),
                    alignment: Alignment.center,
                    child: Opacity(opacity: done ? 1 : 0.5, child: Text(l.emoji, style: TextStyle(fontSize: photo != null ? 32 : 56))),
                  ),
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
