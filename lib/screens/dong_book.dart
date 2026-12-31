import 'dart:math' as math;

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

  /// 동네 순위 (3판 디자인, 2026-12-31 사용자 선택 "A + 상세는 C"):
  /// 위 3명 시상대 → 내 순위 카드(누르면 내 점수 대시보드) → 다음 목표 → 나머지 목록
  List<Widget> _boardView(AppStore s, Dong d) {
    final p = boardPeriod(DateTime.now());
    final a = periodStart(p), b = periodEnd(p);
    final left = b.difference(kstDay(DateTime.now())).inDays + 1;
    final open = s.isUnlocked(d.code);
    final head = Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Text('이번 2주 순위', style: jua(21)),
      const SizedBox(width: 6),
      Padding(
        padding: const EdgeInsets.only(bottom: 3),
        child: Text('${a.month}/${a.day}~${b.month}/${b.day} · $left일 남음', style: TextStyle(fontSize: 12, color: C.muted)),
      ),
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
    final myScore = me?.score ?? (open ? s.scoreOf(d.code) : 0);
    final rest = board.rows.where((r) => r.rank > 3).toList();
    return [
      head,
      const SizedBox(height: 2),
      Text('2주 동안 1등을 하면 다음 2주 동안 "1등 골목대장"이 되어 내 스티커 하나를 동네 랜드마크로 세울 수 있어요.',
          style: TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
      const SizedBox(height: 14),
      if (board.rows.isEmpty)
        CardBox(child: Text('아직 이번 2주에 점수를 낸 사람이 없어요. 첫 번째 골목대장이 되어 보세요!', textAlign: TextAlign.center, style: TextStyle(color: C.muted)))
      else
        _Podium(rows: board.rows.where((r) => r.rank <= 3).toList()),
      _MyRankCard(
        rank: me?.rank,
        people: board.people,
        topPct: board.topPct,
        score: myScore,
        character: s.profile?.characterId ?? 'a00',
        onTap: open ? () => showScoreDetail(context, d, board) : null,
      ),
      const SizedBox(height: 8),
      _goals(board),
      const SizedBox(height: 10),
      for (final r in rest) _RankRow(r),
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

  /// 다음 목표: 바로 위 순위까지 / 1등까지 몇 점
  Widget _goals(Board board) {
    final me = board.me;
    final first = board.rows.isEmpty ? null : board.rows.first;
    final chips = <String>[];
    if (me == null) {
      chips.add('🗺️ 스티커를 붙이고 동네에 들르면 점수가 생겨요');
    } else if (me.rank == 1) {
      final second = board.rows.where((r) => r.rank == 2).firstOrNull;
      chips.add(second == null ? '👑 지금 1등이에요!' : '👑 1등! 2등과 ${me.score - second.score}점 차이');
    } else {
      final above = board.rows.where((r) => r.rank < me.rank).lastOrNull;
      if (above != null && above.rank != 1) chips.add('${above.rank == 2 ? '🥈' : above.rank == 3 ? '🥉' : '⬆️'} ${above.rank}등까지 ${above.score - me.score + 1}점');
      if (first != null) chips.add('👑 1등까지 ${first.score - me.score + 1}점');
    }
    return Row(children: [
      for (var i = 0; i < chips.length; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(14)),
            child: Text(chips[i], textAlign: TextAlign.center, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: C.orangeText)),
          ),
        ),
      ],
    ]);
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

const _gold = Color(0xFFF7C548);

/// 위 3명 시상대 (2등 · 1등 · 3등 순서, 1등은 왕관)
class _Podium extends StatelessWidget {
  const _Podium({required this.rows});
  final List<BoardRow> rows;

  @override
  Widget build(BuildContext context) {
    BoardRow? at(int r) => rows.where((x) => x.rank == r).firstOrNull;
    Widget col(int r, double h, Color block) {
      final x = at(r);
      final first = r == 1;
      return Expanded(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (first) const Text('👑', style: TextStyle(fontSize: 22, height: 1)),
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: first ? const Color(0xFFB07A00) : C.ink, width: 2),
              boxShadow: first ? [BoxShadow(color: _gold.withValues(alpha: 0.6), spreadRadius: 4)] : null,
            ),
            child: x == null
                ? CircleAvatar(radius: first ? 26 : 21, backgroundColor: C.sand, child: Text('?', style: TextStyle(color: C.muted)))
                : Avatar(x.character, size: first ? 52 : 42),
          ),
          const SizedBox(height: 4),
          Text(x == null ? '비어 있음' : (x.isMe ? '${x.nickname} (나)' : x.nickname),
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: x == null ? C.muted : C.ink)),
          Text(x == null ? '' : '${x.score}점', style: TextStyle(fontSize: 11, color: C.muted)),
          const SizedBox(height: 4),
          Container(
            height: h,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            alignment: Alignment.topCenter,
            padding: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: block,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
              border: Border(top: BorderSide(color: C.ink, width: 2.5), left: BorderSide(color: C.ink, width: 2.5), right: BorderSide(color: C.ink, width: 2.5)),
            ),
            child: Text('$r', style: jua(22, color: const Color(0xFF24322C))),
          ),
        ]),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        col(2, 52, const Color(0xFFE6ECF1)),
        col(1, 78, _gold),
        col(3, 38, const Color(0xFFF3D2B3)),
      ]),
    );
  }
}

/// 내 순위 카드 (초록). 누르면 내 점수 대시보드
class _MyRankCard extends StatelessWidget {
  const _MyRankCard({required this.rank, required this.people, required this.topPct, required this.score, required this.character, this.onTap});
  final int? rank, topPct;
  final int people, score;
  final String character;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0E5A3C),
        borderRadius: BorderRadius.circular(R.big),
        child: InkWell(
          borderRadius: BorderRadius.circular(R.big),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
            child: Row(children: [
              Avatar(character, size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('내 순위', style: TextStyle(fontSize: 11, color: Color(0xDDFFFFFF))),
                  rank == null
                      ? Text('아직 순위 없음', style: jua(22, color: Colors.white))
                      : Text.rich(TextSpan(children: [
                          TextSpan(text: '$rank등', style: jua(30, color: Colors.white)),
                          TextSpan(text: '  / $people명 · 상위 $topPct%', style: const TextStyle(fontSize: 12, color: Colors.white)),
                        ])),
                ]),
              ),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                const Text('내 점수', style: TextStyle(fontSize: 11, color: Color(0xDDFFFFFF))),
                Text('$score', style: jua(24, color: Colors.white)),
                if (onTap != null) const Text('자세히 ›', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFFFFD46B))),
              ]),
            ]),
          ),
        ),
      );
}

/// 4등부터 목록 한 줄
class _RankRow extends StatelessWidget {
  const _RankRow(this.r);
  final BoardRow r;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: r.isMe ? C.peach : null,
          borderRadius: BorderRadius.circular(12),
          border: r.isMe ? null : Border(bottom: BorderSide(color: C.line)),
        ),
        child: Row(children: [
          SizedBox(width: 26, child: Text('${r.rank}', textAlign: TextAlign.center, style: jua(17))),
          const SizedBox(width: 6),
          Avatar(r.character, size: 30),
          const SizedBox(width: 8),
          Expanded(child: Text(r.isMe ? '${r.nickname} (나)' : r.nickname, overflow: TextOverflow.ellipsis, style: TextStyle(fontWeight: r.isMe ? FontWeight.w800 : FontWeight.w500))),
          Text('${r.score}', style: TextStyle(fontWeight: FontWeight.w800, color: C.forest)),
        ]),
      );
}

/// 내 점수 대시보드 (상세): 상위 % 원 그래프 + 점수 내역 색 막대 + 위 사람들과 점수 막대 비교
Future<void> showScoreDetail(BuildContext context, Dong d, Board board) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: C.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.94,
        builder: (c, scroll) => _ScoreDetail(dong: d, board: board, scroll: scroll),
      ),
    );

class _ScoreDetail extends StatelessWidget {
  const _ScoreDetail({required this.dong, required this.board, this.scroll});
  final Dong dong;
  final Board board;
  final ScrollController? scroll;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final code = dong.code;
    final v = s.visitsInPeriod(code), st = s.streak.days, occ = s.statOf(code).occupancy, m = s.metersInPeriod(code);
    final parts = [
      ('들른 날', '$v일 × 3', v * 3, const Color(0xFFF39A45)),
      ('연속 출석', '$st일 × 3', st * 3, const Color(0xFFEE7C8B)),
      ('내 땅', '${pctText(occ)} × 2', (occ * 2).round(), const Color(0xFF2F8A61)),
      ('걸은 거리', '${(m / 1000).toStringAsFixed(1)}km × 1', m ~/ 1000, const Color(0xFF4FA8D8)),
    ];
    final total = parts.fold<int>(0, (a, x) => a + x.$3);
    final me = board.me;
    final first = board.rows.isEmpty ? null : board.rows.first;
    final top = board.rows.where((r) => r.rank <= 3 || r.isMe).toList();
    final maxScore = [total, for (final r in top) r.score].fold<int>(1, math.max);
    final left = periodEnd(boardPeriod(DateTime.now())).difference(kstDay(DateTime.now())).inDays + 1;
    return ListView(controller: scroll, padding: const EdgeInsets.fromLTRB(18, 18, 18, 28), children: [
      Text('내 점수 자세히', style: jua(22)),
      const SizedBox(height: 10),
      // 초록 큰 카드: 원 그래프(상위 %) + 순위
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(R.big),
          gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF0E5A3C), Color(0xFF2F8A61)]),
        ),
        child: Row(children: [
          SizedBox(
            width: 88,
            height: 88,
            child: CustomPaint(
              painter: _RingPainter(me == null || board.topPct == null ? 0 : 1 - (board.topPct! - 1) / 100),
              child: Center(
                child: Text(me == null ? '-' : '상위\n${board.topPct}%', textAlign: TextAlign.center, style: jua(17, color: Colors.white).copyWith(height: 1.1)),
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${dong.name} 이번 2주', style: const TextStyle(fontSize: 12, color: Color(0xDDFFFFFF))),
              Text(me == null ? '아직 순위 없음' : '${me.rank}등 / ${board.people}명', style: jua(26, color: Colors.white)),
              Text('$total점 · $left일 남음', style: const TextStyle(fontSize: 12, color: Color(0xDDFFFFFF))),
              if (me != null && first != null && me.rank != 1) ...[
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0x2EFFFFFF), borderRadius: BorderRadius.circular(999)),
                  child: Text('👑 1등까지 ${first.score - me.score + 1}점', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ],
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 14),
      // 점수 내역: 색 막대 + 항목
      CardBox(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('내 점수 $total', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              height: 16,
              child: total == 0
                  ? ColoredBox(color: C.sand)
                  : Row(children: [
                      for (final x in parts)
                        if (x.$3 > 0) Expanded(flex: x.$3, child: ColoredBox(color: x.$4)),
                    ]),
            ),
          ),
          const SizedBox(height: 10),
          for (final x in parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: x.$4, borderRadius: BorderRadius.circular(3))),
                const SizedBox(width: 8),
                Expanded(child: Text(x.$1, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
                Text(x.$2, style: TextStyle(fontSize: 12, color: C.muted)),
                SizedBox(width: 48, child: Text('+${x.$3}', textAlign: TextAlign.right, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.orangeText))),
              ]),
            ),
          const SizedBox(height: 6),
          Text('걸은 거리는 앱을 켜 두고 동네 지도를 보는 동안만 세요. 연속 출석은 어느 동네에서든 같이 들어가요.', style: TextStyle(fontSize: 11, color: C.muted, height: 1.5)),
        ]),
      ),
      const SizedBox(height: 14),
      Text('위 사람들과 비교', style: jua(18)),
      const SizedBox(height: 6),
      for (final r in top)
        Padding(
          padding: const EdgeInsets.only(bottom: 7),
          child: Row(children: [
            Avatar(r.character, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: LayoutBuilder(builder: (_, c) {
                final w = c.maxWidth * (r.score / maxScore).clamp(0.08, 1.0);
                return Stack(children: [
                  Container(height: 24, decoration: BoxDecoration(color: C.sand, borderRadius: BorderRadius.circular(12))),
                  Container(
                    height: 24,
                    width: w,
                    decoration: BoxDecoration(color: r.isMe ? C.orange : (r.rank == 1 ? _gold : C.peach), borderRadius: BorderRadius.circular(12)),
                  ),
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 9),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Text('${r.rank == 1 ? '👑 ' : ''}${r.isMe ? '${r.nickname} (나)' : r.nickname}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: r.isMe ? Colors.white : const Color(0xFF24322C))),
                      ),
                    ),
                  ),
                ]);
              }),
            ),
            SizedBox(width: 40, child: Text('${r.score}', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w800, color: C.forest))),
          ]),
        ),
    ]);
  }
}

/// 상위 % 원 그래프 (흰 반투명 바탕 + 노란 호)
class _RingPainter extends CustomPainter {
  _RingPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2 - 6;
    final c = size.center(Offset.zero);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = const Color(0x33FFFFFF);
    canvas.drawCircle(c, r, bg);
    if (v <= 0) return;
    final fg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFFFFD46B);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r), -math.pi / 2, 2 * math.pi * v.clamp(0.0, 1.0), false, fg);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.v != v;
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
