import 'package:flutter/material.dart';

import '../data/content.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/ui.dart';

/// 스티커 상점 (데모 버전: 결제 없이 무료로 받기만)
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  int _filter = 0; // 0 전체 / 1 새로 나옴 / 2 받은 묶음 / 3 칭호로 얻기

  Future<void> _get(Pack p) async {
    await StoreScope.read(context).downloadPack(p);
    if (mounted) toast(context, '${p.name} 묶음이 보관함에 들어갔어요! 🎉');
  }

  void _open(Pack p) {
    final s = StoreScope.read(context);
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.name, style: jua(24)),
            Text(p.desc, style: TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: [
                for (final id in p.stickers)
                  Container(
                    decoration: BoxDecoration(color: C.cream, borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.all(6),
                    child: Opacity(opacity: s.owned.contains(id) || p.kind == PackKind.free ? 1 : 0.35, child: StickerImg(id)),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            if (p.kind == PackKind.free && !s.hasPack(p))
              PrimaryButton('무료로 받기', icon: Icons.download_rounded, color: C.orange, onPressed: () {
                Navigator.pop(c);
                _get(p);
              })
            else
              PrimaryButton(s.hasPack(p) ? '이미 받았어요' : (p.howToGet ?? '칭호를 올리면 열려요'), onPressed: null),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final list = packs.where((p) => p.kind != PackKind.starter && p.kind != PackKind.welcome).where((p) => switch (_filter) {
          1 => p.isNew,
          2 => s.hasPack(p),
          3 => p.kind == PackKind.earn || p.kind == PackKind.legend,
          _ => true,
        });
    final freeCount = packs.where((p) => p.kind == PackKind.free).fold<int>(0, (n, p) => n + p.stickers.length);
    return Scaffold(
      appBar: AppBar(title: const Text('스티커 상점')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFFDE7D3), Color(0xFFFFE19A)]),
            borderRadius: BorderRadius.circular(R.big),
          ),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('새 스티커 $freeCount종 · 모두 무료', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: C.orangeText)),
                Text('골목 가게 · 동네 순간', style: jua(24, color: C.ink)),
                Text('빵집·책방·분식집, 노을·벚꽃·눈 오는 골목', style: TextStyle(fontSize: 12, color: C.muted)),
              ]),
            ),
            const StickerImg('shop_cafe', size: 84),
          ]),
        ),
        const SizedBox(height: 12),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(children: [
            for (final (i, label) in [(0, '전체'), (1, '새로 나옴'), (2, '받은 묶음'), (3, '칭호로 얻기')])
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  label: Text(label),
                  selected: _filter == i,
                  selectedColor: C.forest,
                  labelStyle: TextStyle(color: _filter == i ? C.white : C.muted, fontWeight: FontWeight.w700),
                  backgroundColor: C.white,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filter = i),
                ),
              ),
          ]),
        ),
        for (final p in list) _card(s, p),
        const SizedBox(height: 12),
        Text('데모 버전이라 결제 없이 모두 무료로 받아요. 칭호로 얻는 스티커는 동네 칭호를 올리면 하나씩 열려요.',
            style: TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
      ]),
    );
  }

  Widget _card(AppStore s, Pack p) {
    final have = s.hasPack(p);
    final got = p.stickers.where(s.owned.contains).length;
    final Widget button;
    if (p.kind == PackKind.free) {
      button = have
          ? Pill('받음 ✓', bg: C.sand, fg: C.muted)
          : FilledButton(
              onPressed: () => _get(p),
              style: FilledButton.styleFrom(backgroundColor: C.orange, shape: const StadiumBorder(), visualDensity: VisualDensity.compact),
              child: const Text('받기'),
            );
    } else {
      button = have ? Pill('모두 열림 ✓', bg: C.sand, fg: C.muted) : Pill('칭호로 얻기', bg: C.mint, fg: C.forest);
    }
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: CardBox(
        padding: const EdgeInsets.all(12),
        onTap: () => _open(p),
        child: Row(children: [
          Container(
            width: 76,
            height: 76,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: C.cream, borderRadius: BorderRadius.circular(14)),
            child: GridView.count(
              crossAxisCount: 2,
              physics: const NeverScrollableScrollPhysics(),
              children: [for (final id in p.stickers.take(4)) StickerImg(id)],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(p.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800))),
                if (p.isNew) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(color: const Color(0xFFE4572E), borderRadius: BorderRadius.circular(6)),
                    child: const Text('NEW', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ],
              ]),
              Text(p.kind == PackKind.free ? p.desc : '${p.desc} · $got개 열림', style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          button,
        ]),
      ),
    );
  }
}
