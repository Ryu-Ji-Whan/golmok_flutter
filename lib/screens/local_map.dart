import 'package:flutter/material.dart';

import '../data/dongs.dart';
import '../data/geo.dart';
import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/cartoon_map.dart';
import '../widgets/map_layers.dart';
import '../widgets/ui.dart';
import 'celebrate.dart';
import 'dong_book.dart';
import 'gift_receive.dart';
import 'landmark.dart';
import 'profile.dart';
import 'record.dart';
import 'streak_sheet.dart';
import 'spot_detail.dart';

/// 지도에서 무언가를 눌렀을 때 (스티커·동네·랜드마크)
void openMark(BuildContext context, String kind, String id) {
  switch (kind) {
    case 'spot' || 'gift':
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => SpotDetailScreen(spotId: id)));
    case 'dong':
      final d = Dongs.byCode(id);
      if (d != null) showDongSheet(context, d);
    case 'landmark':
      final l = landmarkById(id);
      if (l != null) Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandmarkScreen(landmark: l)));
    case 'king':
      final d = Dongs.byCode(id);
      if (d != null) showDongSheet(context, d);
  }
}

/// 기록 화면을 열고, 저장하고 돌아오면 지도에 스티커를 콩 찍는다. [at]이 없으면 지금 있는 자리. 저장했으면 true
Future<bool> recordAt(BuildContext context, MapHandle map, {LatLng? at}) async {
  final saved = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => RecordScreen(at: at)));
  if (saved != true || !context.mounted) return false;
  final s = StoreScope.read(context);
  if (s.spots.isEmpty) return true;
  await syncLocalMap(map, s);
  await Future<void>.delayed(const Duration(milliseconds: 250));
  await map.stamp(s.spots.first.id);
  await Future<void>.delayed(const Duration(milliseconds: 700));
  if (context.mounted) await showCelebrations(context);
  return true;
}

/// 고른 자리에 붙일지 묻는 카드
class PickCard extends StatelessWidget {
  const PickCard({super.key, required this.onCancel, required this.onOk, required this.dongName});
  final VoidCallback onCancel, onOk;
  final String dongName;

  @override
  Widget build(BuildContext context) => CardBox(
        padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
        child: Row(children: [
          Icon(Icons.add_location_alt, color: C.orange),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              const Text('이 자리에 스티커를 붙일까요?', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              Text('내가 해금한 $dongName', style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          TextButton(onPressed: onCancel, child: Text('취소', style: TextStyle(color: C.muted))),
          FilledButton(
            onPressed: onOk,
            style: FilledButton.styleFrom(backgroundColor: C.orange, shape: const StadiumBorder()),
            child: const Text('붙이기'),
          ),
        ]),
      );
}

/// 탭 ① 동네 지도: 동네 자물쇠를 열고(해금), 해금한 동네에 스티커를 붙여 나만의 지도를 꾸민다
class LocalMapTab extends StatefulWidget {
  const LocalMapTab({super.key, required this.active});
  final bool active;

  @override
  State<LocalMapTab> createState() => _LocalMapTabState();
}

class _LocalMapTabState extends State<LocalMapTab> with WidgetsBindingObserver {
  final _map = MapHandle();
  LatLng? _pick;
  LatLng? _view; // 지도 가운데 (근처 잠긴 동네를 그리려고)
  bool _locating = false;

  /// 숨긴 랜드마크 미션 (그 반경을 벗어났다 다시 오면 또 보임)
  String? _lmHidden;
  bool _unlocking = false;
  String? _drawnFor; // 마지막으로 지도에 올린 상태 (같으면 다시 안 보냄)
  AppStore? _store;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await _locate(first: true);
      if (mounted && widget.active) StoreScope.read(context).startTracking();
    });
  }

  // 앱을 내렸다가 다시 열면: 지금 동네를 다시 확인 (새 동네면 자물쇠가 열리고, 아니면 들른 날 +1)
  // 걸은 거리는 앱이 화면에 있고 동네 지도 탭일 때만 센다 (배터리)
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = StoreScope.read(context);
    if (state == AppLifecycleState.resumed) {
      _locate(first: true).then((_) {
        if (mounted && widget.active) s.startTracking();
      });
    } else if (state == AppLifecycleState.paused) {
      s.stopTracking();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = StoreScope.read(context);
    if (_store != s) {
      _store?.removeListener(_onStore);
      _store = s..addListener(_onStore);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _store?.removeListener(_onStore);
    _store?.stopTracking();
    super.dispose();
  }

  @override
  void didUpdateWidget(LocalMapTab old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _sync(force: true);
      StoreScope.read(context).startTracking();
    } else if (!widget.active && old.active) {
      StoreScope.read(context).stopTracking();
    }
  }

  /// 기록·해금 상태가 바뀌면 지도에 다시 올린다. 걷는 동안 내 위치 점은 따로 따라간다
  LatLng? _meAt;
  void _onStore() {
    final p = StoreScope.read(context).center;
    if (_map.ready && p != _meAt) {
      _meAt = p;
      _map.setMe(p);
    }
    _sync();
  }

  String _signature(AppStore s) =>
      '${s.spots.length}|${s.spots.isEmpty ? '' : s.spots.first.id}|${s.spots.isEmpty ? '' : s.spots.last.id}|${s.unlocked.length}|${s.visits.length}|${s.landmarksDone.length}|${s.currentDong?.code}|${_view?.lat.toStringAsFixed(3)},${_view?.lng.toStringAsFixed(3)}'
      '|${s.territoryOn}|${s.weatherOn}|${s.weather?.kind}|${s.weather?.amount}|${buildKings(s)}';

  Future<void> _sync({bool force = false}) async {
    if (!_map.ready || !mounted) return;
    final s = StoreScope.read(context);
    final sig = _signature(s);
    if (!force && sig == _drawnFor) return;
    _drawnFor = sig;
    final regions = buildRegions(s, around: _view);
    await _map.setRegions(regions);
    await _map.setMarks(buildMarks(s));
    await _map.setLandmarks(buildLandmarks(s));
    await _map.setKings(buildKings(s));
    await _map.setMe(s.center);
    await syncEffects(_map, s);
    s.refreshKings(regions.map((r) => r.id)); // 지도에 보이는 동네의 1등 골목대장 (바뀌면 다시 그림)
  }

  Future<void> _ready() async {
    final s = StoreScope.read(context);
    await _sync(force: true);
    await _map.goTo(s.center, zoom: 15.2);
  }

  /// 내 위치를 잡고, 처음 들어온 동네면 자물쇠를 연다
  Future<void> _locate({bool first = false}) async {
    if (_locating) return;
    setState(() => _locating = true);
    final s = StoreScope.read(context);
    final r = await s.locate();
    if (!mounted) return;
    setState(() => _locating = false);
    if (r != LocateResult.ok) {
      if (!first) toast(context, '위치를 켜면 지금 있는 동네를 해금할 수 있어요');
      return;
    }
    _view = s.center;
    await _sync(force: true);
    await _map.goTo(s.center, zoom: 15.2);
    // 앱을 켜고 들어오면: 지금 서 있는 동네가 잠겨 있으면 자물쇠가 열린다
    final d = s.currentDong;
    if (d != null && !s.isUnlocked(d.code)) {
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) await _unlock();
    } else if (mounted) {
      await showCelebrations(context); // 들른 날이 늘어서 칭호가 올랐을 수도
    }
    if (mounted) await _askGeoAlerts();
  }

  /// 랜드마크 근처 알림을 켤지 한 번만 물어본다 (나중에 프로필에서 바꿀 수 있음)
  Future<void> _askGeoAlerts() async {
    final s = StoreScope.read(context);
    if (!await s.shouldAskGeoAlerts() || !mounted) return;
    await s.markGeoAsked();
    final yes = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: C.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('📸', style: TextStyle(fontSize: 40)),
            const SizedBox(height: 6),
            Text('랜드마크 근처에 가면 알려 드릴까요?', style: jua(20), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text('앱이 꺼져 있어도 미션을 깰 수 있는 곳 가까이 가면 알림이 와요.\n위치를 "항상 허용"으로 바꿔 주셔야 해요.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: C.muted, height: 1.5)),
            const SizedBox(height: 16),
            PrimaryButton('좋아요, 알려 주세요', onPressed: () => Navigator.pop(ctx, true)),
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('나중에 (프로필에서 켤 수 있어요)', style: TextStyle(color: C.muted))),
          ]),
        ),
      ),
    );
    if (yes != true || !mounted) return;
    final ok = await s.setGeoAlerts(landmarks: true);
    if (mounted) toast(context, ok ? '랜드마크 근처에 가면 알려 드릴게요' : '위치 "항상 허용"과 알림 허용이 있어야 켜져요. 프로필에서 다시 켤 수 있어요');
  }

  Future<void> _unlock() async {
    if (_unlocking) return;
    _unlocking = true;
    final s = StoreScope.read(context);
    final d = s.currentDong;
    if (d == null) {
      _unlocking = false;
      return;
    }
    await _map.fitTo([for (final r in d.rings) ...r], maxZoom: 16);
    await s.unlockHere();
    await _sync(force: true);
    if (mounted) await showCelebrations(context);
    _unlocking = false;
  }

  void _onMapEvent(Map<String, dynamic> msg) {
    if (msg['type'] == 'move') {
      // 지도를 멀리 옮기면 그 근처 잠긴 동네도 그린다
      final p = LatLng((msg['lat'] as num).toDouble(), (msg['lng'] as num).toDouble());
      if (_view == null || distanceM(_view!, p) > 900) {
        _view = p;
        _sync();
      }
      return;
    }
    if (msg['type'] != 'mapTap' || msg['lat'] == null) return;
    final p = LatLng((msg['lat'] as num).toDouble(), (msg['lng'] as num).toDouble());
    final s = StoreScope.read(context);
    final d = Dongs.at(p);
    if (d == null || !s.isUnlocked(d.code)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(d == null ? '여기는 동네 밖이에요' : '${iGa(d.name)} 아직 잠겨 있어요. 직접 가서 앱을 켜면 열려요'),
          duration: const Duration(seconds: 2),
        ));
      setState(() => _pick = null);
      _map.setPick(null);
      return;
    }
    setState(() => _pick = p);
    _map.setPick(p);
  }

  Future<void> _record({LatLng? at}) async {
    setState(() => _pick = null);
    await _map.setPick(null);
    if (!mounted) return;
    await recordAt(context, _map, at: at);
  }

  void _openBook() => Navigator.of(context).push(MaterialPageRoute(
        builder: (c) => DongBookScreen(onPick: (d) {
          Navigator.pop(c);
          _view = d.center;
          _map.fitTo([for (final r in d.rings) ...r], maxZoom: 16.5);
        }),
      ));

  /// 미션 버튼 ×: 잠깐 숨기기 / 오늘 하루 보지 않기
  Future<void> _hideMission(String id) async {
    final s = StoreScope.of(context);
    final pick = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: C.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('랜드마크 미션 숨기기', style: jua(19)),
            const SizedBox(height: 4),
            Text('숨겨도 랜드마크 도감에서 언제든 할 수 있어요', style: TextStyle(fontSize: 13, color: C.muted)),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(Icons.visibility_off_outlined, color: C.forest),
              title: const Text('이번만 숨기기'),
              subtitle: const Text('이 근처를 벗어났다 다시 오면 또 보여요'),
              onTap: () => Navigator.pop(ctx, 'once'),
            ),
            ListTile(
              leading: Icon(Icons.today_outlined, color: C.forest),
              title: const Text('오늘 하루 보지 않기'),
              subtitle: const Text('내일부터 다시 보여요'),
              onTap: () => Navigator.pop(ctx, 'today'),
            ),
          ]),
        ),
      ),
    );
    if (!mounted || pick == null) return;
    if (pick == 'today') {
      await s.hideMissionsToday();
    } else {
      setState(() => _lmHidden = id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final p = s.profile;
    final here = s.currentDong;
    final hereOpen = here != null && s.isUnlocked(here.code);
    final st = hereOpen ? s.statOf(here.code) : null;
    final hereName = here?.name ?? '';
    final near = s.landmarkHere();
    if (near?.id != _lmHidden) _lmHidden = null; // 반경을 벗어나면 숨김 풀림
    // 이미 깬 랜드마크·숨긴 미션은 버튼을 안 띄움 (랜드마크 도감에서는 언제든 볼 수 있음)
    final lm = near == null || s.landmarksDone.contains(near.id) || near.id == _lmHidden || s.missionsHiddenToday ? null : near;
    final top = MediaQuery.of(context).padding.top;
    return Stack(children: [
      Positioned.fill(
        child: CartoonMap(handle: _map, onReady: _ready, onTap: (k, id) => openMark(context, k, id), onEvent: _onMapEvent),
      ),
      // 위: 프로필 + 지금 동네 칭호
      Positioned(
        left: 16,
        right: 16,
        top: top + 10,
        child: Column(children: [
          Row(children: [
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ProfileScreen())),
              child: Container(
                padding: const EdgeInsets.fromLTRB(4, 4, 14, 4),
                decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(999), boxShadow: cardShadow),
                child: Row(children: [
                  Avatar(p?.characterId ?? 'a00', size: 36),
                  const SizedBox(width: 8),
                  Text(p?.nickname ?? '손님', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                ]),
              ),
            ),
            const Spacer(),
            _StreakChip(days: s.streak.days, shield: s.streak.shieldReady, onTap: () => showStreakSheet(context)),
            const SizedBox(width: 8),
            _RoundBtn(icon: Icons.menu_book_rounded, label: '도감 ${s.unlocked.length}', onTap: _openBook),
          ]),
          const SizedBox(height: 10),
          if (st != null)
            GestureDetector(
              onTap: () => showDongSheet(context, here),
              child: Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 12, 12),
                decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(R.big), boxShadow: cardShadow),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Flexible(child: Text(titleOf(hereName, st.tierIndex), style: jua(22), overflow: TextOverflow.ellipsis)),
                        const SizedBox(width: 6),
                        Pill('내 땅 ${pctText(st.occupancy)}', bg: C.peach, fg: C.orangeText),
                        if (s.kings[here!.code]?.isMe == true) ...[const SizedBox(width: 4), const Text('👑', style: TextStyle(fontSize: 18))],
                      ]),
                      const SizedBox(height: 6),
                      TierBar(st.progress, color: C.orange, bg: C.lineSoft),
                      const SizedBox(height: 4),
                      Text(
                        st.next == null
                            ? '최고 칭호! 눌러서 동네 순위를 볼 수 있어요'
                            : '내 땅 ${pctText(st.next!.need)}이면 "${titleOf(hereName, st.tierIndex + 1)}" (스티커 약 ${st.remaining}개)',
                        style: TextStyle(fontSize: 12, color: C.muted),
                      ),
                    ]),
                  ),
                  Icon(Icons.chevron_right, color: C.muted),
                ]),
              ),
            ),
          // 친구가 보낸 스티커가 있으면
          if (s.gifts.isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GiftReceiveScreen())),
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 8, 16, 8),
                decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(999), boxShadow: cardShadow),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  StickerImg(s.gifts.first.stickerId, size: 30),
                  const SizedBox(width: 8),
                  Text(s.gifts.length == 1 ? '${s.gifts.first.fromName}님이 장소를 추천했어요' : '친구가 추천한 장소 ${s.gifts.length}개',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.white)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right, color: C.white, size: 20),
                ]),
              ),
            ),
          ],
        ]),
      ),
      // 오른쪽: 랜드마크 미션(근처일 때) + 내 위치
      Positioned(
        right: 16,
        bottom: 96,
        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (lm != null) ...[
            _RoundBtn(
              icon: Icons.photo_camera,
              label: '${lm.name} 미션',
              color: const Color(0xFFF7C548),
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => LandmarkScreen(landmark: lm))),
              onClose: () => _hideMission(lm.id),
            ),
            const SizedBox(height: 10),
          ],
          _RoundBtn(
            icon: s.territoryOn ? Icons.flag : Icons.flag_outlined,
            label: s.territoryOn ? '내 땅 끄기' : '내 땅 보기',
            color: s.territoryOn ? const Color(0xFFFFE19A) : null,
            onTap: () => s.setTerritoryOn(!s.territoryOn),
          ),
          const SizedBox(height: 10),
          FloatingActionButton.small(
            heroTag: 'locate',
            backgroundColor: C.white,
            foregroundColor: C.forest,
            onPressed: _locating ? null : () => _locate(),
            tooltip: '내 위치',
            child: _locating ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: C.forest)) : const Icon(Icons.my_location),
          ),
        ]),
      ),
      // 아래: 해금 / 스티커 붙이기
      Positioned(
        left: 16,
        right: 16,
        bottom: 16,
        child: _pick != null
            ? PickCard(
                dongName: Dongs.at(_pick!)?.name ?? '동네',
                onCancel: () {
                  setState(() => _pick = null);
                  _map.setPick(null);
                },
                onOk: () => _record(at: _pick),
              )
            : here != null && !hereOpen
                ? _LockedCard(name: here.name, busy: _unlocking, onUnlock: _unlock)
                : hereOpen
                    ? PrimaryButton('여기 스티커 붙이기', icon: Icons.add_location_alt_outlined, onPressed: () => _record())
                    : CardBox(
                        child: Text(
                          s.lastPos == null ? '위치를 켜면 지금 있는 동네의 자물쇠를 열 수 있어요' : '지금 있는 곳의 동네를 찾지 못했어요',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: C.muted),
                        ),
                      ),
      ),
    ]);
  }
}

/// 지금 서 있는 동네가 잠겨 있을 때
class _LockedCard extends StatelessWidget {
  const _LockedCard({required this.name, required this.onUnlock, required this.busy});
  final String name;
  final VoidCallback onUnlock;
  final bool busy;

  @override
  Widget build(BuildContext context) => CardBox(
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Row(children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: const Color(0xFFFFE19A), shape: BoxShape.circle, border: Border.all(color: C.ink, width: 2)),
            child: Icon(Icons.lock_rounded, color: C.ink),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('$name 잠겨 있어요', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              Text('지금 여기 있으니 바로 열 수 있어요', style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          FilledButton(
            onPressed: busy ? null : onUnlock,
            style: FilledButton.styleFrom(backgroundColor: C.orange, shape: const StadiumBorder()),
            child: const Text('자물쇠 열기'),
          ),
        ]),
      );
}

/// 지도 위 흰 알약 버튼
class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.label, required this.onTap, this.color, this.onClose});
  final IconData icon;
  final VoidCallback? onClose;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
        color: color ?? C.white,
        borderRadius: BorderRadius.circular(999),
        elevation: 0,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), boxShadow: cardShadow),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: C.forest),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.forest)),
              if (onClose != null) ...[
                const SizedBox(width: 4),
                // 숨기기 (×)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onClose,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 4),
                    child: Icon(Icons.close_rounded, size: 18, color: C.forest.withValues(alpha: 0.7)),
                  ),
                ),
              ],
            ]),
          ),
        ),
      );
}

/// 위 줄 연속 출석 표시 (🔥 n일, 방패가 남았으면 🛡)
class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.days, required this.shield, required this.onTap});
  final int days;
  final bool shield;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: C.white,
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(999), boxShadow: cardShadow),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Text('🔥', style: TextStyle(fontSize: 15)),
              const SizedBox(width: 3),
              Text('$days일', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.forest)),
              if (shield) ...[const SizedBox(width: 3), const Text('🛡️', style: TextStyle(fontSize: 13))],
            ]),
          ),
        ),
      );
}
