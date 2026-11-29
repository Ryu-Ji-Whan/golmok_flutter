import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/models.dart';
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
    if (sp.isGift) return FriendSpotScreen(spot: sp);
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
          if (sp.via != null) Pill('🎁 추천: ${sp.via} · 직접 다녀왔어요', bg: C.peach, fg: C.orangeText),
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

/// 친구가 보낸 스티커: 친구 사진·글을 보고, 그 자리 50m 안에 가면 "내 스티커"로 만든다.
/// 친구 스티커는 내 도감·칭호 점수·추억 앨범에 들어가지 않는다.
class FriendSpotScreen extends StatefulWidget {
  const FriendSpotScreen({super.key, required this.spot});
  final Spot spot;

  @override
  State<FriendSpotScreen> createState() => _FriendSpotScreenState();
}

/// 내 스티커로 만들 수 있는 거리
const makeMineM = 50.0;

class _FriendSpotScreenState extends State<FriendSpotScreen> {
  int _page = 0;

  Future<void> _makeMine() async {
    final s = StoreScope.read(context);
    final sp = widget.spot;
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: C.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
      builder: (c) => _MakeMineSheet(spot: sp, store: s, onGo: () async {
        Navigator.pop(c);
        final nav = Navigator.of(context);
        // 가까이 왔는데 동네가 잠겨 있으면 먼저 연다 (그 동 안에 서 있으니까)
        final here = s.currentDong;
        if (here != null && !s.isUnlocked(here.code)) await s.unlockHere();
        final saved = await nav.push<bool>(MaterialPageRoute(builder: (_) => RecordScreen(at: sp.pos, title: sp.title, via: sp.fromName)));
        if (saved == true) {
          await s.deleteSpot(sp.id); // 친구 스티커는 내 스티커로 바뀐다
          if (mounted) nav.pop();
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final sp = widget.spot;
    final d = Dongs.byCode(sp.dong);
    return Scaffold(
      appBar: AppBar(
        title: const Text('친구가 보낸 스티커'),
        actions: [
          IconButton(
            tooltip: '지우기',
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final nav = Navigator.of(context);
              if (await confirm(context, '받은 스티커를 지울까요?', '${sp.fromName}님이 보낸 사진과 글이 지워져요.', ok: '지우기', danger: true)) {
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
            child: Stack(children: [
              if (sp.photos.isEmpty)
                Center(child: Opacity(opacity: 0.6, child: StickerImg(sp.stickerId, size: 140)))
              else
                PageView.builder(
                  itemCount: sp.photos.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => SpotPhoto(sp.photos[i], width: double.infinity),
                ),
              if (sp.photos.length > 1)
                Positioned(right: 10, top: 10, child: Pill('${_page + 1}/${sp.photos.length}', bg: Colors.black54, fg: Colors.white)),
              if (sp.photos.isNotEmpty) Positioned(right: 12, bottom: 12, child: _GiftBadge(sp.stickerId, size: 78)),
            ]),
          ),
        ),
        const SizedBox(height: 14),
        Align(
          alignment: Alignment.centerLeft,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
            decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(14), border: Border.all(color: C.ink, width: 2)),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: 'From. ', style: TextStyle(fontWeight: FontWeight.w800, color: C.orangeText)),
              TextSpan(text: sp.fromName, style: TextStyle(fontWeight: FontWeight.w800, color: C.ink)),
            ])),
          ),
        ),
        const SizedBox(height: 10),
        Text(sp.title, style: jua(26)),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: [
          Pill('${formatDate(sp.createdAt)} 받음', bg: C.sand, fg: C.muted),
          if (d != null) Pill(d.fullName),
          if (sp.photos.isNotEmpty) Pill('사진 ${sp.photos.length}장', bg: C.peach, fg: C.orangeText),
        ]),
        if (sp.memo.isNotEmpty) ...[
          const SizedBox(height: 14),
          CardBox(child: Text(sp.memo, style: const TextStyle(fontSize: 15, height: 1.6))),
        ],
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: C.sand, borderRadius: BorderRadius.circular(16)),
          child: Text.rich(TextSpan(style: TextStyle(fontSize: 13, color: C.muted, height: 1.55), children: [
            const TextSpan(text: '💡 친구가 보낸 스티커는 '),
            TextSpan(text: '내 도감·칭호 점수와 추억 앨범에 들어가지 않아요.', style: TextStyle(fontWeight: FontWeight.w800, color: C.ink)),
            const TextSpan(text: ' 직접 가서 내 스티커로 만들면 그때부터 내 기록이 돼요.'),
          ])),
        ),
        const SizedBox(height: 24),
        PrimaryButton('직접 가서 내 스티커로 만들기', icon: Icons.place, color: C.orange, onPressed: _makeMine),
      ]),
    );
  }
}

/// 친구 스티커 표시 (반투명 + 주황 점 테두리)
class _GiftBadge extends StatelessWidget {
  const _GiftBadge(this.sticker, {this.size = 60});
  final String sticker;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DotRing(),
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: 0.6)),
          alignment: Alignment.center,
          child: Opacity(opacity: 0.6, child: StickerImg(sticker, size: size * 0.66)),
        ),
      );
}

class _DotRing extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final c = Offset(r, r);
    final p = Paint()..color = const Color(0xFFF39A45);
    const n = 22;
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * i / n;
      canvas.drawCircle(c + Offset(math.cos(a), math.sin(a)) * (r - 2), 2.6, p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// "직접 가서 내 스티커로 만들기": 지금 거리를 재서 50m 안이면 켜진다
class _MakeMineSheet extends StatefulWidget {
  const _MakeMineSheet({required this.spot, required this.store, required this.onGo});
  final Spot spot;
  final AppStore store;
  final VoidCallback onGo;

  @override
  State<_MakeMineSheet> createState() => _MakeMineSheetState();
}

class _MakeMineSheetState extends State<_MakeMineSheet> {
  double? _dist;
  bool _busy = true;

  @override
  void initState() {
    super.initState();
    _measure();
  }

  Future<void> _measure() async {
    setState(() => _busy = true);
    await widget.store.locate();
    final p = widget.store.lastPos;
    if (!mounted) return;
    setState(() {
      _busy = false;
      _dist = p == null ? null : distanceM(p, widget.spot.pos);
    });
  }

  @override
  Widget build(BuildContext context) {
    final d = _dist;
    final near = d != null && d <= makeMineM;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('직접 가서 내 스티커로 만들기', style: jua(22)),
          const SizedBox(height: 4),
          Text('이 자리 ${makeMineM.round()}m 안에 가면 버튼이 켜져요. 내 사진을 찍고 내 스티커를 고르면, 친구 스티커가 내 스티커로 바뀌고 "추천: ${widget.spot.fromName}" 꼬리표가 남아요.',
              style: TextStyle(fontSize: 13, color: C.muted, height: 1.6)),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: near ? C.peach : C.mint, borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              Text(near ? '🎉' : '🚶', style: const TextStyle(fontSize: 22)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _busy ? '거리 재는 중…' : d == null ? '위치를 켜야 거리를 잴 수 있어요' : near ? '도착했어요! (${formatDistance(d)})' : '여기서 ${formatDistance(d)}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton(tooltip: '다시 재기', onPressed: _busy ? null : _measure, icon: Icon(Icons.refresh, color: C.forest)),
            ]),
          ),
          const SizedBox(height: 14),
          PrimaryButton(near ? '내 사진 찍고 스티커 고르기' : '${makeMineM.round()}m 안으로 가면 켜져요', color: C.orange, onPressed: near ? widget.onGo : null),
        ]),
      ),
    );
  }
}
