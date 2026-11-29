import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/ui.dart';
import 'spot_detail.dart';

/// 나중에 가볼 곳: 친구에게 받았지만 아직 내 스티커로 만들지 않은 곳을 시별로 모아 본다
class LaterScreen extends StatelessWidget {
  const LaterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final groups = s.laterByCity.entries.toList()..sort((a, b) => b.value.length.compareTo(a.value.length));
    final total = groups.fold<int>(0, (n, e) => n + e.value.length);
    return Scaffold(
      appBar: AppBar(title: const Text('나중에 가볼 곳')),
      body: total == 0
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('친구가 추천한 곳이 아직 없어요.\n친구가 스티커를 보내면 직접 가 보기 전까지 여기 모여요.',
                    textAlign: TextAlign.center, style: TextStyle(color: C.muted, height: 1.6)),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
              Text('친구가 추천한 곳 $total곳 · 직접 가서 내 스티커로 만들면 여기서 빠지고 내 앨범에 들어가요',
                  style: TextStyle(fontSize: 13, color: C.muted, height: 1.5)),
              for (final e in groups) ...[
                _CityHead(e.key, e.value.length),
                for (final sp in e.value) LaterTile(sp),
              ],
            ]),
    );
  }
}

class _CityHead extends StatelessWidget {
  const _CityHead(this.city, this.count);
  final String city;
  final int count;

  @override
  Widget build(BuildContext context) {
    final rg = regionOfCity(city);
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 18, 2, 8),
      child: Row(children: [
        Text(cityShort(city), style: jua(22)),
        if (rg != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
            decoration: BoxDecoration(color: Color(rg.dark), borderRadius: BorderRadius.circular(999)),
            child: Text(rg.name, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: Colors.white)),
          ),
        ],
        const Spacer(),
        Text('$count곳', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.orangeText)),
      ]),
    );
  }
}

/// 친구 스티커 한 줄 (반투명 + 점선, From, 거리)
class LaterTile extends StatelessWidget {
  const LaterTile(this.sp, {super.key, this.showFrom = true});
  final Spot sp;
  final bool showFrom;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final d = Dongs.byCode(sp.dong);
    final here = s.lastPos;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardBox(
        padding: const EdgeInsets.all(10),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpotDetailScreen(spotId: sp.id))),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: C.orange, width: 2.5), color: C.cream),
            alignment: Alignment.center,
            child: Opacity(opacity: 0.6, child: StickerImg(sp.stickerId, size: 36)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(sp.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              Text(
                [if (showFrom) 'From. ${sp.fromName}', if (d != null) d.name, if (here != null) '여기서 ${formatDistance(distanceM(here, sp.pos))}'].join(' · '),
                style: TextStyle(fontSize: 12, color: C.muted),
              ),
            ]),
          ),
          if (sp.photos.isNotEmpty) Pill('사진 ${sp.photos.length}', bg: C.sand, fg: C.muted),
          Icon(Icons.chevron_right, color: C.muted),
        ]),
      ),
    );
  }
}
