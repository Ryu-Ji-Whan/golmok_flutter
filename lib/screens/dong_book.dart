import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/map_layers.dart';
import '../widgets/ui.dart';
import 'spot_detail.dart';

/// 동네 하나를 눌렀을 때: 잠겼으면 여는 방법, 열렸으면 칭호·진행·붙인 스티커
Future<void> showDongSheet(BuildContext context, Dong d) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.55,
        maxChildSize: 0.9,
        builder: (c, scroll) => DongPanel(dong: d, scroll: scroll),
      ),
    );

class DongPanel extends StatelessWidget {
  const DongPanel({super.key, required this.dong, this.scroll});
  final Dong dong;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final d = dong;
    final open = s.isUnlocked(d.code);
    final here = s.currentDong?.code == d.code;
    if (!open) {
      return ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 20, 20, 28), children: [
        Row(children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: C.sand, shape: BoxShape.circle, border: Border.all(color: C.ink, width: 2)),
            child: Icon(Icons.lock_rounded, size: 34, color: C.ink),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: jua(26)),
              Text(d.fullName, style: TextStyle(fontSize: 13, color: C.muted)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        CardBox(
          color: C.sand,
          shadow: false,
          child: Text(
            here
                ? '지금 ${d.name} 안에 있어요! 동네 지도 아래 "자물쇠 열기"를 누르면 바로 열려요.'
                : '아직 잠겨 있는 동네예요. ${d.name}에 직접 가서 골목대장을 켜면 자물쇠가 열리고 흐린 지도가 나타나요.',
            style: const TextStyle(fontSize: 14, height: 1.6),
          ),
        ),
      ]);
    }
    final st = s.statOf(d.code);
    final mine = s.spots.where((x) => x.dong == d.code && !x.isGift).toList(); // 친구 스티커는 도감에 안 넣음
    final since = s.unlocked[d.code];
    return ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(20, 20, 20, 28), children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.fullName, style: TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 2),
            Text(titleOf(d.name, st.tierIndex), style: jua(28)),
          ]),
        ),
        if (here) Pill('지금 여기', bg: C.peach, fg: C.orangeText),
      ]),
      const SizedBox(height: 14),
      CardBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            for (var i = 0; i < tiers.length; i++) ...[
              Expanded(
                child: Column(children: [
                  Icon(i <= st.tierIndex ? Icons.star_rounded : Icons.star_outline_rounded, color: i <= st.tierIndex ? C.orange : C.line, size: 26),
                  Text(tiers[i].name,
                      style: TextStyle(fontSize: 12, fontWeight: i == st.tierIndex ? FontWeight.w800 : FontWeight.w500, color: i <= st.tierIndex ? C.ink : C.muted)),
                ]),
              ),
            ],
          ]),
          const SizedBox(height: 12),
          TierBar(st.progress, color: C.orange, bg: C.lineSoft),
          const SizedBox(height: 8),
          Text(
            st.next == null
                ? '최고 칭호예요! ${d.name}의 지도가 활짝 맑아졌어요.'
                : '"${titleOf(d.name, st.tierIndex + 1)}"까지 ${st.remaining}점 남았어요 (스티커 1개 = 1점, 들른 날 하루 = 1점)',
            style: TextStyle(fontSize: 13, color: C.muted, height: 1.5),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      Row(children: [
        Expanded(child: CardBox(child: Stat('${st.stickers}개', '붙인 스티커'))),
        const SizedBox(width: 8),
        Expanded(child: CardBox(child: Stat('${st.days}일', '들른 날'))),
        const SizedBox(width: 8),
        Expanded(child: CardBox(child: Stat('${(st.clarity * 100).round()}%', '지도 선명도'))),
      ]),
      if (since != null) ...[
        const SizedBox(height: 8),
        Text('${formatDate(since)}에 해금했어요', style: TextStyle(fontSize: 12, color: C.muted)),
      ],
      SectionTitle('${d.name}에 붙인 스티커 ${mine.length}'),
      if (mine.isEmpty)
        Text('아직 없어요. 마음에 드는 곳에 스티커를 붙여 보세요.', style: TextStyle(color: C.muted))
      else
        for (final sp in mine)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: CardBox(
              padding: const EdgeInsets.all(10),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpotDetailScreen(spotId: sp.id))),
              child: Row(children: [
                StickerImg(sp.stickerId, size: 44),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(sp.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(formatDate(sp.createdAt), style: TextStyle(fontSize: 12, color: C.muted)),
                  ]),
                ),
                if (sp.photos.isNotEmpty) Pill('사진 ${sp.photos.length}', bg: C.sand, fg: C.muted),
                Icon(Icons.chevron_right, color: C.muted),
              ]),
            ),
          ),
    ]);
  }
}

/// 내 동네 도감: 해금한 동네와 칭호 모아 보기
class DongBookScreen extends StatelessWidget {
  const DongBookScreen({super.key, this.onPick});

  /// 동네를 고르면 (지도에서 그 동으로 가기)
  final void Function(Dong d)? onPick;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final list = s.unlockedDongs;
    final top = list.isEmpty ? null : (list.toList()..sort((a, b) => s.statOf(b.code).points.compareTo(s.statOf(a.code).points))).first;
    return Scaffold(
      appBar: AppBar(title: const Text('내 동네 도감')),
      body: list.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.lock_rounded, size: 64, color: C.line),
                  const SizedBox(height: 12),
                  Text('아직 해금한 동네가 없어요.\n동네 지도에서 지금 있는 동네의 자물쇠를 열어 보세요.',
                      textAlign: TextAlign.center, style: TextStyle(color: C.muted, height: 1.6)),
                ]),
              ),
            )
          : ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              CardBox(
                color: C.forest,
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('대표 칭호', style: TextStyle(fontSize: 12, color: C.mint)),
                      Text(titleOf(top!.name, s.statOf(top.code).tierIndex), style: jua(26, color: C.white)),
                    ]),
                  ),
                  Stat('${list.length}곳', '해금한 동네', light: true),
                ]),
              ),
              const SizedBox(height: 12),
              for (final d in list) _row(context, s, d),
              const SizedBox(height: 12),
              Text('동 경계: ${Dongs.source}', style: TextStyle(fontSize: 11, color: C.muted)),
            ]),
    );
  }

  Widget _row(BuildContext context, AppStore s, Dong d) {
    final st = s.statOf(d.code);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: CardBox(
        padding: const EdgeInsets.all(14),
        onTap: () => onPick != null ? onPick!(d) : showDongSheet(context, d),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: C.peach, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(tiers[st.tierIndex].name.substring(0, 1), style: jua(22, color: C.orangeText)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titleOf(d.name, st.tierIndex), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('${cityShort(d.city)} ${d.gu} · 스티커 ${st.stickers} · ${st.days}일', style: TextStyle(fontSize: 12, color: C.muted)),
              const SizedBox(height: 6),
              TierBar(st.progress, color: C.orange, bg: C.lineSoft, height: 6),
            ]),
          ),
          const SizedBox(width: 6),
          Icon(Icons.chevron_right, color: C.muted),
        ]),
      ),
    );
  }
}
