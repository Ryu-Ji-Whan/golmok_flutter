import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/photo.dart';
import '../widgets/ui.dart';
import 'record.dart';
import 'send_sticker.dart';

/// 저장된 기록: 사진 여러 장 넘겨 보기 + 친구에게 추천하기
class SpotDetailScreen extends StatefulWidget {
  const SpotDetailScreen({super.key, required this.spotId});
  final String spotId;

  @override
  State<SpotDetailScreen> createState() => _SpotDetailScreenState();
}

class _SpotDetailScreenState extends State<SpotDetailScreen> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final sp = s.spotById(widget.spotId);
    if (sp == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('지워진 기록이에요')));
    }
    final d = Dongs.byCode(sp.dong);
    final open = d != null && s.isUnlocked(d.code);
    return Scaffold(
      appBar: AppBar(
        title: const Text('저장된 기록'),
        actions: [
          IconButton(
            tooltip: '고치기',
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => RecordScreen(edit: sp))),
          ),
          IconButton(
            tooltip: '지우기',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await confirm(context, '이 기록을 지울까요?', '사진까지 함께 지워지고 되돌릴 수 없어요. 이미 받은 칭호와 스티커는 그대로예요.', ok: '지우기', danger: true)) {
                await s.deleteSpot(sp.id);
                nav.pop();
              }
            },
          ),
        ],
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(R.big),
          child: Container(
            height: 280,
            color: C.peach,
            child: sp.photos.isEmpty
                ? Center(child: StickerImg(sp.stickerId, size: 150))
                : Stack(children: [
                    PageView.builder(
                      itemCount: sp.photos.length,
                      onPageChanged: (i) => setState(() => _page = i),
                      itemBuilder: (_, i) => SpotPhoto(sp.photos[i], width: double.infinity),
                    ),
                    Positioned(right: 12, bottom: 12, child: StickerImg(sp.stickerId, size: 84)),
                    if (sp.photos.length > 1)
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 10,
                        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          for (var i = 0; i < sp.photos.length; i++)
                            Container(
                              width: i == _page ? 18 : 7,
                              height: 7,
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              decoration: BoxDecoration(color: i == _page ? Colors.white : Colors.white60, borderRadius: BorderRadius.circular(4)),
                            ),
                        ]),
                      ),
                  ]),
          ),
        ),
        const SizedBox(height: 16),
        Text(sp.title, style: jua(26)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Pill(formatDate(sp.createdAt), bg: C.sand, fg: C.muted),
          if (d != null) Pill(d.fullName),
          if (open) Pill(titleOf(d.name, s.statOf(d.code).tierIndex), bg: C.peach, fg: C.orangeText),
          if (sp.fromName != null) Pill('${sp.fromName}님이 추천한 곳', bg: C.peach, fg: C.orangeText),
          if (sp.photos.isNotEmpty) Pill('사진 ${sp.photos.length}장', bg: C.sand, fg: C.muted),
        ]),
        if (sp.memo.isNotEmpty) ...[
          const SizedBox(height: 14),
          CardBox(child: Text(sp.memo, style: const TextStyle(fontSize: 15, height: 1.6))),
        ],
        const SizedBox(height: 24),
        // 공유는 좁게: 정말 좋았던 곳을 아는 사람에게 스티커째(위치·장소 정보) 추천
        Material(
          color: C.orange,
          borderRadius: BorderRadius.circular(R.big),
          child: InkWell(
            borderRadius: BorderRadius.circular(R.big),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SendStickerScreen(spot: sp))),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
              child: Row(children: [
                Icon(Icons.send_rounded, color: C.white, size: 28),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('친구에게 추천하기', style: jua(24, color: C.white)),
                    Text('위치·장소 이름·메모·사진을 스티커 하나로 보내요', style: TextStyle(fontSize: 13, color: C.white.withValues(alpha: 0.9))),
                  ]),
                ),
                Icon(Icons.chevron_right, color: C.white, size: 28),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}
