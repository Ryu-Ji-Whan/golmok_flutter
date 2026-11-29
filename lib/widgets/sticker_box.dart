import 'package:flutter/material.dart';

import '../data/content.dart';
import '../data/stickers.dart';
import '../data/store.dart';
import '../screens/shop.dart';
import '../theme.dart';
import 'ui.dart';

/// 스티커 보관함 (카카오톡 이모티콘 창처럼)
/// - 위: 묶음 아이콘 줄. 옆으로 밀리고, 맨 오른쪽 🏪 상점은 고정
/// - 아래: 고른 묶음의 스티커. 아직 없는 스티커는 자물쇠 + 얻는 방법
/// [onPick]이 있으면 스티커를 고를 수 있다 (스티커 붙이기 화면). 없으면 구경만 (프로필)
class StickerBox extends StatefulWidget {
  const StickerBox({super.key, this.selected, this.onPick});
  final String? selected;
  final ValueChanged<String>? onPick;

  @override
  State<StickerBox> createState() => _StickerBoxState();
}

class _StickerBoxState extends State<StickerBox> {
  String? _tab; // 'recent' 또는 묶음 id

  List<String> _tabs(AppStore s) => [
        if (s.recentStickers.isNotEmpty) 'recent',
        for (final p in s.orderedPacks)
          if (!s.packHidden.contains(p.id)) p.id,
      ];

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final tabs = _tabs(s);
    final cur = tabs.contains(_tab) ? _tab! : (tabs.isEmpty ? 'starter' : tabs.first);
    final pack = cur == 'recent' ? null : packById(cur);
    final items = pack?.stickers ?? s.recentStickers;
    final owned = items.where(s.owned.contains).length;
    return Column(children: [
      SizedBox(
        height: 56,
        child: Stack(children: [
          ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(10, 6, 70, 6),
            children: [
              for (final t in tabs) _tabButton(t, t == cur),
              _iconTab(Icons.settings_outlined, '묶음 관리', () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const PackManageScreen()))),
            ],
          ),
          // 맨 오른쪽 상점: 고정 (아이콘 줄이 그 밑으로 흐려지며 지나감)
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            child: Container(
              width: 70,
              padding: const EdgeInsets.only(left: 14),
              decoration: BoxDecoration(gradient: LinearGradient(colors: [C.white.withValues(alpha: 0), C.white], stops: const [0, 0.3])),
              child: InkWell(
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopScreen())),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.storefront_rounded, color: C.forest, size: 24),
                  Text('상점', style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: C.orangeText)),
                ]),
              ),
            ),
          ),
        ]),
      ),
      Divider(height: 1, color: C.lineSoft),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
        child: Row(children: [
          Text(pack?.name ?? '최근 쓴 스티커', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.muted)),
          const SizedBox(width: 6),
          if (pack != null) Text('$owned/${items.length}', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.orangeText)),
        ]),
      ),
      GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        children: [for (final id in items) _item(s, id, pack)],
      ),
    ]);
  }

  Widget _tabButton(String t, bool on) {
    final pack = packById(t);
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: on ? C.sand : Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: on ? BorderSide(color: C.line, width: 2) : BorderSide.none),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => setState(() => _tab = t),
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: t == 'recent'
                  ? Icon(Icons.schedule, color: C.muted)
                  : Stack(clipBehavior: Clip.none, children: [
                      StickerImg(pack!.stickers.first, size: 34),
                      if (pack.isNew)
                        Positioned(right: -4, top: -2, child: Container(width: 8, height: 8, decoration: const BoxDecoration(color: Color(0xFFE4572E), shape: BoxShape.circle))),
                    ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _iconTab(IconData icon, String tip, VoidCallback onTap) => IconButton(tooltip: tip, onPressed: onTap, icon: Icon(icon, color: C.muted));

  Widget _item(AppStore s, String id, Pack? pack) {
    final mine = s.owned.contains(id);
    final sel = widget.selected == id;
    if (!mine) {
      final how = switch (pack?.kind) {
        PackKind.free => '상점에서 받기',
        PackKind.legend => '골목대장 되면',
        _ => '칭호 오르면',
      };
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => pack?.kind == PackKind.free
            ? Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ShopScreen()))
            : toast(context, pack?.howToGet ?? '아직 잠긴 스티커예요'),
        child: Container(
          decoration: BoxDecoration(color: C.sand, borderRadius: BorderRadius.circular(14)),
          child: Stack(alignment: Alignment.center, children: [
            Opacity(opacity: 0.15, child: Padding(padding: const EdgeInsets.all(8), child: StickerImg(id))),
            Icon(Icons.lock_rounded, size: 18, color: C.muted),
            Positioned(bottom: 4, left: 2, right: 2, child: Text(how, textAlign: TextAlign.center, style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: C.orangeText))),
          ]),
        ),
      );
    }
    return Material(
      color: sel ? C.peach : Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: sel ? BorderSide(color: C.orange, width: 2.5) : BorderSide.none),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => widget.onPick != null ? widget.onPick!(id) : toast(context, stickerOf(id).name),
        child: Padding(padding: const EdgeInsets.all(6), child: StickerImg(id)),
      ),
    );
  }
}

/// 스티커 묶음 관리: 체크를 끄면 아이콘 줄에서 숨기고, 끌어서 순서를 바꾼다
class PackManageScreen extends StatefulWidget {
  const PackManageScreen({super.key});

  @override
  State<PackManageScreen> createState() => _PackManageScreenState();
}

class _PackManageScreenState extends State<PackManageScreen> {
  late final AppStore _s = StoreScope.read(context);
  late final List<Pack> _order = List.of(_s.orderedPacks);
  late final Set<String> _hidden = Set.of(_s.packHidden);

  Future<void> _done() async {
    await _s.setPackPrefs([for (final p in _order) p.id], _hidden);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
          title: const Text('스티커 묶음 관리'),
          actions: [TextButton(onPressed: _done, child: Text('완료', style: TextStyle(color: C.forest, fontWeight: FontWeight.w800)))],
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text('체크를 끄면 보관함 아이콘 줄에서 숨겨요. ≡를 잡고 끌면 순서가 바뀌어요', style: TextStyle(fontSize: 13, color: C.muted)),
          ),
          Expanded(
            child: ReorderableListView.builder(
              buildDefaultDragHandles: false,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _order.length,
              onReorder: (a, b) => setState(() {
                if (b > a) b--;
                _order.insert(b, _order.removeAt(a));
              }),
              itemBuilder: (_, i) {
                final p = _order[i];
                final on = !_hidden.contains(p.id);
                return Container(
                  key: ValueKey(p.id),
                  decoration: BoxDecoration(color: C.white, border: Border(bottom: BorderSide(color: C.lineSoft))),
                  child: ListTile(
                    leading: Row(mainAxisSize: MainAxisSize.min, children: [
                      Checkbox(
                        value: on,
                        activeColor: C.forest,
                        onChanged: (v) => setState(() => v == true ? _hidden.remove(p.id) : _hidden.add(p.id)),
                      ),
                      StickerImg(p.stickers.first, size: 38),
                    ]),
                    title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                    subtitle: Text('${p.stickers.length}개'),
                    trailing: ReorderableDragStartListener(index: i, child: Icon(Icons.drag_handle, color: C.muted)),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}
