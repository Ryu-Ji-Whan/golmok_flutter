import 'package:flutter/material.dart';

import '../data/content.dart';
import '../data/geo.dart';
import '../data/remote.dart';
import '../data/stickers.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/area_picker.dart';
import '../widgets/cartoon_map.dart' show mapThemes;
import '../widgets/sticker_box.dart';
import '../widgets/ui.dart';
import 'dong_book.dart';
import '../data/reminders.dart';
import 'friends.dart';
import 'later.dart';
import 'map_theme.dart';

/// 부록 · 프로필·설정 (로그아웃·초기화)
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _rename(BuildContext context, AppStore s) async {
    final ctrl = TextEditingController(text: s.profile?.nickname ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.white,
        title: const Text('닉네임 바꾸기'),
        content: TextField(controller: ctrl, maxLength: 10, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('취소')),
          TextButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('저장')),
        ],
      ),
    );
    if (name == null || name.length < 2) return;
    final err = await s.updateProfile(nickname: name);
    if (err != null && context.mounted) toast(context, err);
  }

  void _pickCharacter(BuildContext context, AppStore s) => showModalBottomSheet<void>(
        context: context,
        backgroundColor: C.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(R.sheet))),
        builder: (c) => Padding(
          padding: const EdgeInsets.all(20),
          child: GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            children: [
              for (final ch in characters)
                InkWell(
                  borderRadius: BorderRadius.circular(R.card),
                  onTap: () {
                    s.updateProfile(characterId: ch.id);
                    Navigator.pop(c);
                  },
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    StickerImg(ch.id, size: 64),
                    Text(ch.name, style: const TextStyle(fontSize: 12)),
                  ]),
                ),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final p = s.profile;
    final guest = p?.isGuest ?? true;
    return Scaffold(
      appBar: AppBar(title: const Text('프로필')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
        CardBox(
          child: Row(children: [
            GestureDetector(onTap: guest ? null : () => _pickCharacter(context, s), child: Avatar(p?.characterId ?? 'a00', size: 72)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p?.nickname ?? '손님', style: jua(24)),
                InkWell(
                  onTap: guest || p == null
                      ? null
                      : () async {
                          final area = await Navigator.of(context).push<String>(
                              MaterialPageRoute(builder: (_) => AreaPickerScreen(current: p.areaName)));
                          if (area != null) await s.updateProfile(areaName: area);
                        },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Flexible(child: Text(p?.areaName ?? '동네 미설정', style: TextStyle(fontSize: 13, color: C.muted))),
                      if (!guest) Text('  바꾸기 ›', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.leaf)),
                    ]),
                  ),
                ),
                Text('가입 ${p == null ? '-' : formatDate(p.joinedAt)}', style: TextStyle(fontSize: 12, color: C.muted)),
                Text(Remote.signedIn ? '${Remote.email ?? ({'kakao': '카카오 계정', 'google': 'Google 계정'}[p?.provider] ?? '내 계정')} · 서버에 저장 중' : '이 폰에만 저장 중',
                    style: TextStyle(fontSize: 12, color: Remote.signedIn ? C.leafText : C.muted)),
              ]),
            ),
            if (!guest) IconButton(tooltip: '닉네임 바꾸기', onPressed: () => _rename(context, s), icon: const Icon(Icons.edit_outlined)),
          ]),
        ),
        const SizedBox(height: 12),
        CardBox(
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            Stat('${s.unlocked.length}곳', '해금한 동네'),
            Stat('${s.spots.where((x) => !x.isGift).length}개', '내 스티커'),
            Stat('${s.landmarksDone.length}개', '랜드마크'),
          ]),
        ),
        const SizedBox(height: 12),
        _MenuRow(
          icon: Icons.people_alt_outlined,
          title: '친구',
          sub: s.friendRequests > 0 ? '받은 친구 요청 ${s.friendRequests}개' : '아이디·닉네임으로 친구 추가, 좋은 장소 추천 주고받기',
          badge: s.friendRequests,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const FriendsScreen())),
        ),
        const SizedBox(height: 8),
        _MenuRow(
          icon: Icons.menu_book_rounded,
          title: '내 동네 도감',
          sub: '해금한 동네와 칭호 모아 보기',
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DongBookScreen())),
        ),
        const SizedBox(height: 8),
        _MenuRow(
          icon: Icons.palette_outlined,
          title: '지도 테마',
          sub: mapThemes.firstWhere((t) => t.id == s.mapTheme, orElse: () => mapThemes.first).name,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MapThemeScreen())),
        ),
        const SizedBox(height: 8),
        _MenuRow(
          icon: Icons.bookmark_border_rounded,
          title: '나중에 가볼 곳',
          sub: s.spots.any((x) => x.isGift) ? '친구가 추천한 곳 ${s.spots.where((x) => x.isGift).length}곳 · 시별로 모아 보기' : '친구가 추천한 곳이 여기 모여요',
          badge: s.spots.where((x) => x.isGift).length,
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LaterScreen())),
        ),
        const SizedBox(height: 8),
        CardBox(
          padding: const EdgeInsets.fromLTRB(4, 4, 12, 12),
          child: Column(children: [
            SwitchListTile(
              value: s.geoAlertsLandmarks,
              activeTrackColor: C.leaf,
              title: const Text('랜드마크 미션 근처에 가면 알림', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              subtitle: const Text('앱이 꺼져 있어도 아직 못 깬 랜드마크 가까이 가면 알려 줘요', style: TextStyle(fontSize: 12)),
              onChanged: (on) async {
                final ok = await s.setGeoAlerts(landmarks: on);
                if (!ok && context.mounted) {
                  toast(context, '위치 "항상 허용"과 알림 허용이 모두 있어야 켜져요. 설정 → 골목대장에서 바꿀 수 있어요');
                }
              },
            ),
            SwitchListTile(
              value: s.geoAlertsDongs,
              activeTrackColor: C.leaf,
              title: const Text('잠긴 동네 근처에 가면 알림', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              subtitle: const Text('처음 가 보는 동네에 들어서면 자물쇠를 열라고 알려 줘요. 둘 다 위치를 "항상 허용"해야 해요', style: TextStyle(fontSize: 12)),
              onChanged: (on) async {
                final ok = await s.setGeoAlerts(dongs: on);
                if (!ok && context.mounted) {
                  toast(context, '위치 "항상 허용"과 알림 허용이 모두 있어야 켜져요. 설정 → 골목대장에서 바꿀 수 있어요');
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.only(left: 12),
              child: OutlineButton('알림 시험 보내기 (10초 뒤)', icon: Icons.notifications_active_outlined, height: 46, onPressed: () async {
                final ok = await Reminders.testIn10s();
                if (context.mounted) {
                  toast(context, ok ? '10초 뒤에 알림이 와요. 앱을 내리거나 꺼 봐도 돼요' : '알림이 꺼져 있어요. 설정 → 골목대장 → 알림에서 켜 주세요');
                }
              }),
            ),
          ]),
        ),
        SectionTitle('내 스티커 보관함', trailing: Text('모은 스티커 ${s.owned.length} / ${stickers.length}', style: TextStyle(fontSize: 12, color: C.muted))),
        CardBox(padding: EdgeInsets.zero, child: const StickerBox()),
        const SizedBox(height: 12),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: C.sand, borderRadius: BorderRadius.circular(16)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('데모 버전 안내', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('해금한 동네·칭호·스티커 기록은 이 폰에 저장되고, 로그인하면 내 계정(서버)에도 저장돼요. 사진은 아직 이 폰에만 있어요.\n동 경계: 통계청 SGIS 행정동 경계(공공누리 제1유형), github.com/vuski/admdongkor 가공(CC BY 4.0)',
                style: TextStyle(fontSize: 12, color: C.muted, height: 1.5)),
          ]),
        ),
        const SizedBox(height: 14),
        OutlineButton(guest ? '로그인하러 가기' : '로그아웃', icon: Icons.lock_outline, onPressed: () async {
          final nav = Navigator.of(context);
          final ok = await confirm(
            context,
            guest ? '로그인 화면으로 갈까요?' : '로그아웃할까요?',
            guest ? '둘러보기를 끝내고 로그인 화면으로 가요. 기록은 이 폰에 남아요.' : '기록은 이 폰에 남아 있고, 같은 방법으로 다시 로그인하면 그대로 이어져요.',
            ok: guest ? '로그인하러 가기' : '로그아웃',
          );
          if (!ok) return;
          await s.logout();
          nav.popUntil((r) => r.isFirst);
        }),
        const SizedBox(height: 8),
        OutlineButton('데모 데이터 초기화', icon: Icons.delete_outline, color: C.danger, onPressed: () async {
          final nav = Navigator.of(context);
          final ok = await confirm(context, '데모 데이터를 모두 지울까요?', '기록, 지도, 스티커가 처음 상태로 돌아가고 회원가입부터 다시 시작해요.', ok: '초기화', danger: true);
          if (!ok) return;
          await s.reset();
          nav.popUntil((r) => r.isFirst);
        }),
        const SizedBox(height: 10),
        Text('골목대장 Flutter 데모 v0.1.0', textAlign: TextAlign.center, style: TextStyle(fontSize: 11, color: C.muted)),
      ]),
    );
  }
}

/// 프로필 메뉴 한 줄
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.icon, required this.title, required this.sub, required this.onTap, this.badge = 0});
  final IconData icon;
  final String title, sub;
  final VoidCallback onTap;
  final int badge;

  @override
  Widget build(BuildContext context) => CardBox(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        onTap: onTap,
        child: Row(children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: C.mint, borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: C.forest),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              Text(sub, style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
          if (badge > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: C.orange, borderRadius: BorderRadius.circular(999)),
              child: Text('$badge', style: TextStyle(color: C.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          Icon(Icons.chevron_right, color: C.muted),
        ]),
      );
}
