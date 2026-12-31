import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/board.dart';
import '../data/geo.dart';
import '../data/models.dart';
import '../data/remote.dart';
import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/map_layers.dart';
import '../widgets/ui.dart';
import 'spot_detail.dart';

/// 동네 하나를 눌렀을 때: 칭호·내 땅 + 동네 순위(피라미드) + 1등 골목대장 + 붙인 스티커
/// [onMap]이 있으면 "지도에서 보기" 버튼 (도감에서 열 때)
Future<void> showDongSheet(BuildContext context, Dong d, {VoidCallback? onMap}) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        maxChildSize: 0.94,
        builder: (c, scroll) => DongPanel(dong: d, scroll: scroll, onMap: onMap),
      ),
    );

class DongPanel extends StatefulWidget {
  const DongPanel({super.key, required this.dong, this.scroll, this.onMap});
  final Dong dong;
  final ScrollController? scroll;
  final VoidCallback? onMap;

  @override
  State<DongPanel> createState() => _DongPanelState();
}

class _DongPanelState extends State<DongPanel> {
  Board? _board;
  bool _loading = true;
  bool? _hidden; // 순위에서 내 이름 숨기기 (profiles.hide_rank)
  bool _stickers = false; // 아래 탭: false = 동네 순위, true = 붙인 스티커

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = StoreScope.read(context);
    if (!Remote.signedIn) {
      setState(() => _loading = false);
      return;
    }
    await s.uploadScores(force: true); // 내 점수를 먼저 올리고 순위를 받는다
    final b = await Remote.dongBoard(widget.dong.code);
    final hidden = await Remote.hideRank();
    await s.refreshKings([widget.dong.code, ...s.kings.keys], force: true);
    if (!mounted) return;
    setState(() {
      _board = b;
      _hidden = hidden;
      _loading = false;
    });
  }

  Future<void> _setHidden(bool v) async {
    setState(() => _hidden = v);
    final ok = await Remote.setHideRank(v);
    if (!mounted) return;
    if (!ok) {
      setState(() => _hidden = !v);
      toast(context, '바꾸지 못했어요. 인터넷을 확인해 주세요');
      return;
    }
    await _load();
  }

  Future<void> _placeKing(AppStore s) async {
    final d = widget.dong;
    final mine = s.spots.where((x) => x.dong == d.code && !x.isGift).toList();
    if (mine.isEmpty) {
      toast(context, '${d.name}에 붙인 내 스티커가 있어야 랜드마크로 세울 수 있어요');
      return;
    }
    final pick = await showModalBottomSheet<Spot>(
      context: context,
      backgroundColor: C.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(16, 16, 16, 12), children: [
            Text('어떤 곳을 랜드마크로 세울까요?', style: jua(20), textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text('${d.name}를 보는 모든 사람의 지도에 이곳이 2주 동안 크게 보여요', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: C.muted)),
            const SizedBox(height: 10),
            for (final sp in mine)
              ListTile(
                leading: StickerImg(sp.stickerId, size: 40),
                title: Text(sp.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: Text(formatDate(sp.createdAt)),
                onTap: () => Navigator.pop(ctx, sp),
              ),
          ]),
        ),
      ),
    );
    if (pick == null || !mounted) return;
    final err = await s.claimKing(d.code, pick);
    if (!mounted) return;
    toast(context, err ?? '"${pick.title}"이(가) ${d.name}의 랜드마크가 됐어요! 👑');
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final d = widget.dong;
    final open = s.isUnlocked(d.code);
    final here = s.currentDong?.code == d.code;
    final king = s.kings[d.code];
    final st = s.statOf(d.code);
    final pad = const EdgeInsets.fromLTRB(20, 20, 20, 28);
    return ListView(controller: widget.scroll, padding: pad, children: [
      // 머리: 동 이름 + 칭호
      Row(children: [
        if (!open) ...[
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: C.sand, shape: BoxShape.circle, border: Border.all(color: C.ink, width: 2)),
            child: Icon(Icons.lock_rounded, size: 30, color: C.ink),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d.fullName, style: TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 2),
            Text(open ? titleOf(d.name, st.tierIndex) : d.name, style: jua(28)),
          ]),
        ),
        if (here) Pill('지금 여기', bg: C.peach, fg: C.orangeText),
      ]),
      if (widget.onMap != null) ...[
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(onPressed: widget.onMap, icon: const Icon(Icons.map_outlined, size: 18), label: const Text('지도에서 보기')),
        ),
      ],
      const SizedBox(height: 12),
      if (!open)
        CardBox(
          color: C.sand,
          shadow: false,
          child: Text(
            here
                ? '지금 ${d.name} 안에 있어요! 동네 지도 아래 "자물쇠 열기"를 누르면 바로 열려요.'
                : '아직 잠겨 있는 동네예요. ${d.name}에 직접 가서 골목대장을 켜면 자물쇠가 열려요.',
            style: const TextStyle(fontSize: 14, height: 1.6),
          ),
        )
      else
        _tierCard(d, st),
      const SizedBox(height: 14),
      // 1등 골목대장
      if (king != null) _kingCard(s, d, king),
      if (king != null) const SizedBox(height: 14),
      // 탭: 동네 순위 / 붙인 스티커
      if (open)
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('동네 순위'), icon: Icon(Icons.leaderboard_outlined)),
            ButtonSegment(value: true, label: Text('붙인 스티커'), icon: Icon(Icons.collections_outlined)),
          ],
          selected: {_stickers},
          onSelectionChanged: (v) => setState(() => _stickers = v.first),
          showSelectedIcon: false,
        ),
      const SizedBox(height: 12),
      if (open && _stickers) ..._stickerList(s, d) else ..._boardView(s, d),
    ]);
  }

  Widget _tierCard(Dong d, DongStat st) => CardBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            for (var i = 0; i < tiers.length; i++)
              Expanded(
                child: Column(children: [
                  Icon(i <= st.tierIndex ? Icons.star_rounded : Icons.star_outline_rounded, color: i <= st.tierIndex ? C.orange : C.line, size: 26),
                  Text(tiers[i].name,
                      style: TextStyle(fontSize: 12, fontWeight: i == st.tierIndex ? FontWeight.w800 : FontWeight.w500, color: i <= st.tierIndex ? C.ink : C.muted)),
                  Text(i == 0 ? '해금' : '내 땅 ${pctText(tiers[i].need)}', style: TextStyle(fontSize: 10, color: C.muted)),
                ]),
              ),
          ]),
          const SizedBox(height: 12),
          TierBar(st.progress, color: C.orange, bg: C.lineSoft),
          const SizedBox(height: 8),
          Text(
            st.next == null
                ? '최고 칭호예요! ${d.name}에 깃발·구름·왕관이 모두 걸렸어요.'
                : '스티커 하나마다 반경 ${territoryRadiusM.round()}m가 내 땅이 돼요. 겹치지 않게 약 ${st.remaining}개 더 붙이면 "${titleOf(d.name, st.tierIndex + 1)}"!',
            style: TextStyle(fontSize: 13, color: C.muted, height: 1.5),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(child: Stat(pctText(st.occupancy), '내 땅')),
            Expanded(child: Stat('${st.stickers}개', '붙인 스티커')),
            Expanded(child: Stat('${st.days}일', '들른 날')),
          ]),
        ]),
      );

  Widget _kingCard(AppStore s, Dong d, DongKing k) {
    final until = k.until;
    return CardBox(
      color: const Color(0xFFFFF3CC),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Text('👑', style: TextStyle(fontSize: 30)),
          const SizedBox(width: 8),
          Avatar(k.character, size: 36),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(k.isMe ? '내가 1등 골목대장!' : '${k.nickname}님이 1등 골목대장',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800, color: Color(0xFF5A3A06))),
              Text('지난 2주 1등${until == null ? '' : ' · ${until.month}월 ${until.day}일까지'}', style: const TextStyle(fontSize: 12, color: Color(0xFF7A5A20))),
            ]),
          ),
        ]),
        const SizedBox(height: 8),
        if (k.placed)
          Row(children: [
            StickerImg(k.sticker!, size: 34),
            const SizedBox(width: 8),
            Expanded(child: Text('랜드마크: ${k.title ?? ''}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: Color(0xFF5A3A06)))),
            if (k.isMe) TextButton(onPressed: () => _placeKing(s), child: const Text('바꾸기')),
            if (k.isMe)
              TextButton(
                onPressed: () async {
                  final ok = await s.unclaimKing(d.code);
                  if (mounted) toast(context, ok ? '랜드마크를 내렸어요' : '내리지 못했어요. 인터넷을 확인해 주세요');
                },
                child: const Text('내리기'),
              ),
          ])
        else if (k.isMe)
          FilledButton.icon(
            onPressed: () => _placeKing(s),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFFE0A92E), shape: const StadiumBorder()),
            icon: const Icon(Icons.place),
            label: const Text('내 스티커 하나를 랜드마크로 세우기'),
          )
        else
          const Text('아직 랜드마크를 세우지 않았어요', style: TextStyle(fontSize: 12, color: Color(0xFF7A5A20))),
      ]),
    );
  }

  List<Widget> _boardView(AppStore s, Dong d) {
    final p = boardPeriod(DateTime.now());
    final a = periodStart(p), b = periodEnd(p);
    final open = s.isUnlocked(d.code);
    final head = Row(children: [
      Text('이번 2주 순위', style: jua(20)),
      const SizedBox(width: 6),
      Text('${a.month}/${a.day}~${b.month}/${b.day}', style: TextStyle(fontSize: 12, color: C.muted)),
    ]);
    if (!Remote.signedIn) {
      return [head, const SizedBox(height: 8), Text('로그인하면 동네 사람들과 순위를 겨룰 수 있어요.', style: TextStyle(color: C.muted))];
    }
    if (_loading) return [head, const SizedBox(height: 24), Center(child: CircularProgressIndicator(color: C.forest))];
    final board = _board;
    if (board == null) {
      return [head, const SizedBox(height: 8), Text('순위를 불러오지 못했어요. 인터넷을 확인하고 다시 열어 주세요.', style: TextStyle(color: C.muted))];
    }
    final me = board.me;
    return [
      head,
      const SizedBox(height: 4),
      Text('2주 동안 1등을 하면 다음 2주 동안 "1등 골목대장"이 되어, 내 스티커 하나를 동네 랜드마크로 세울 수 있어요.',
          style: TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
      const SizedBox(height: 12),
      Pyramid(people: board.people, myRank: me?.rank, topPct: board.topPct),
      if (open) ...[
        const SizedBox(height: 12),
        _myScore(s, d),
      ],
      const SizedBox(height: 12),
      if (board.rows.isEmpty)
        Text('아직 이번 2주에 점수를 낸 사람이 없어요. 첫 번째가 되어 보세요!', style: TextStyle(color: C.muted))
      else
        for (final r in board.rows)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: r.isMe ? C.peach : C.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: r.isMe ? C.orange : C.line),
            ),
            child: Row(children: [
              SizedBox(width: 30, child: Text(r.rank == 1 ? '👑' : '${r.rank}', style: jua(18), textAlign: TextAlign.center)),
              const SizedBox(width: 6),
              Avatar(r.character, size: 32),
              const SizedBox(width: 8),
              Expanded(child: Text(r.isMe ? '${r.nickname} (나)' : r.nickname, style: const TextStyle(fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
              Text('${r.score}점', style: TextStyle(fontWeight: FontWeight.w800, color: C.forest)),
            ]),
          ),
      if (_hidden != null)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('다른 사람 순위에서 내 이름 숨기기'),
          subtitle: const Text('숨기면 나만 내 순위를 보고, 1등 골목대장도 될 수 없어요'),
          value: _hidden!,
          onChanged: _setHidden,
        ),
    ];
  }

  /// 내 점수가 어떻게 나왔는지
  Widget _myScore(AppStore s, Dong d) {
    final v = s.visitsInPeriod(d.code), st = s.streak.days, occ = s.statOf(d.code).occupancy, m = s.metersInPeriod(d.code);
    Widget row(String k, String v, String pts) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(children: [
            Expanded(child: Text(k, style: TextStyle(fontSize: 13, color: C.muted))),
            Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            SizedBox(width: 56, child: Text(pts, textAlign: TextAlign.right, style: TextStyle(fontSize: 13, color: C.orangeText, fontWeight: FontWeight.w800))),
          ]),
        );
    return CardBox(
      color: C.sand,
      shadow: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('내 점수 ${boardScore(visits: v, streak: st, occupancy: occ, meters: m)}점', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        row('2주 동안 들른 날 (×3)', '$v일', '+${v * 3}'),
        row('연속 출석 (×3)', '$st일', '+${st * 3}'),
        row('내 땅 (1%당 2점)', pctText(occ), '+${(occ * 2).round()}'),
        row('걸은 거리 (1km당 1점, 앱 켠 동안)', '${(m / 1000).toStringAsFixed(1)}km', '+${m ~/ 1000}'),
      ]),
    );
  }

  List<Widget> _stickerList(AppStore s, Dong d) {
    final mine = s.spots.where((x) => x.dong == d.code && !x.isGift).toList(); // 친구 스티커는 도감에 안 넣음
    final since = s.unlocked[d.code];
    return [
      if (since != null) Text('${formatDate(since)}에 해금했어요', style: TextStyle(fontSize: 12, color: C.muted)),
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
    ];
  }
}

/// 동네 순위 피라미드: 위에서부터 1등 / 상위 10% / 30% / 60% / 나머지. 내가 있는 층을 칠하고 옆에 표시
class Pyramid extends StatelessWidget {
  const Pyramid({super.key, required this.people, this.myRank, this.topPct});
  final int people;
  final int? myRank, topPct;

  static const labels = ['1등', '상위 10%', '상위 30%', '상위 60%', '그 밖'];

  int? get layer {
    final r = myRank, p = topPct;
    if (r == null || p == null) return null;
    if (r == 1) return 0;
    if (p <= 10) return 1;
    if (p <= 30) return 2;
    if (p <= 60) return 3;
    return 4;
  }

  @override
  Widget build(BuildContext context) {
    final my = layer;
    return CardBox(
      child: Column(children: [
        Text(
          my == null ? '아직 이번 2주 내 순위가 없어요' : (myRank == 1 ? '지금 1등이에요! 👑' : '나는 상위 $topPct%  (${people}명 중 $myRank등)'),
          style: jua(19, color: my == null ? C.muted : C.ink),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 190,
          child: CustomPaint(
            size: Size.infinite,
            painter: _PyramidPainter(my, C.orange, C.peach, C.sand, C.ink, C.white, C.muted),
          ),
        ),
        const SizedBox(height: 6),
        Text('이번 2주에 점수를 낸 사람 $people명', style: TextStyle(fontSize: 12, color: C.muted)),
      ]),
    );
  }
}

class _PyramidPainter extends CustomPainter {
  _PyramidPainter(this.my, this.hi, this.mid, this.low, this.ink, this.card, this.muted);
  final int? my;
  final Color hi, mid, low, ink, card, muted;

  @override
  void paint(Canvas canvas, Size size) {
    const n = 5;
    final pw = size.width * 0.62; // 피라미드 폭 (오른쪽은 "나" 표시 자리)
    final cx = pw / 2 + 4;
    final h = size.height / n;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = ink
      ..strokeJoin = StrokeJoin.round;
    for (var i = 0; i < n; i++) {
      final t = i / n, b = (i + 1) / n;
      final wt = pw * t, wb = pw * b;
      final path = Path()
        ..moveTo(cx - wt / 2, i * h)
        ..lineTo(cx + wt / 2, i * h)
        ..lineTo(cx + wb / 2, (i + 1) * h)
        ..lineTo(cx - wb / 2, (i + 1) * h)
        ..close();
      final fill = Paint()..color = i == my ? hi : (i == 0 ? const Color(0xFFF7C548) : Color.lerp(mid, low, i / (n - 1))!);
      canvas.drawPath(path, fill);
      canvas.drawPath(path, stroke);
      final tp = TextPainter(
        text: TextSpan(
          text: i == 0 ? '👑' : Pyramid.labels[i],
          style: TextStyle(fontSize: i == 0 ? 14 : 12, fontWeight: FontWeight.w800, color: i == my ? card : ink),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, i * h + h * (i == 0 ? 0.52 : 0.5) - tp.height / 2));
      if (i == 0) {
        final tl = TextPainter(text: TextSpan(text: '1등', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: muted)), textDirection: TextDirection.ltr)..layout();
        tl.paint(canvas, Offset(cx + pw * 0.14, h * 0.5 - tl.height / 2));
      }
    }
    final m = my;
    if (m != null) {
      // 내 층 옆: ◀ 나
      final y = m * h + h / 2;
      final x0 = cx + pw * ((m + 0.5) / n) / 2 + 8;
      final arrow = Path()
        ..moveTo(x0, y)
        ..lineTo(x0 + 10, y - 7)
        ..lineTo(x0 + 10, y + 7)
        ..close();
      canvas.drawPath(arrow, Paint()..color = hi);
      final tp = TextPainter(
        text: TextSpan(text: '나', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: hi)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(x0 + 14, y - tp.height / 2));
    }
  }

  @override
  bool shouldRepaint(_PyramidPainter old) => old.my != my || old.hi != hi || old.ink != ink;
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
    final top = list.isEmpty ? null : (list.toList()..sort((a, b) => s.statOf(b.code).occupancy.compareTo(s.statOf(a.code).occupancy))).first;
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
        // 도감에서 동네를 누르면 순위(리더보드)가 나오고, "지도에서 보기"로 그 동으로 간다
        onTap: () => showDongSheet(context, d, onMap: onPick == null
            ? null
            : () {
                Navigator.pop(context);
                onPick!(d);
              }),
        child: Row(children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(color: C.peach, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: s.kings[d.code]?.isMe == true ? const Text('👑', style: TextStyle(fontSize: 24)) : Text(tiers[st.tierIndex].name.substring(0, 1), style: jua(22, color: C.orangeText)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titleOf(d.name, st.tierIndex), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              Text('${cityShort(d.city)} ${d.gu} · 내 땅 ${pctText(st.occupancy)} · 스티커 ${st.stickers}', style: TextStyle(fontSize: 12, color: C.muted)),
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
