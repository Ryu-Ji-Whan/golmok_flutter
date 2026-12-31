import 'dart:async';

import 'package:flutter/material.dart';

import '../data/geo_alerts.dart';
import '../data/reminders.dart';
import '../data/store.dart';

import 'album.dart';
import 'celebrate.dart';
import 'local_map.dart';

/// 로그인 뒤 첫 화면: 아래 탭 2개 (동네 지도 · 추억 앨범)
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  Timer? _inbox, _clock;

  // 친구가 추천한 장소·친구 요청 확인: 앱을 켤 때, 다시 열 때, 켜 둔 동안 1분마다
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _check(force: true);
      Reminders.askPermission();
    });
    _inbox = Timer.periodic(const Duration(minutes: 1), (_) => _check());
    // 저녁 7시·아침 6시에 테마가 저절로 밤/낮으로 바뀐다
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) StoreScope.read(context).checkNight();
    });
  }

  @override
  void dispose() {
    _inbox?.cancel();
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final s = StoreScope.read(context);
    if (state == AppLifecycleState.resumed) {
      _check(force: true); // 지금 동네 확인은 동네 지도 탭이 한다
      s.checkNight();
      s.checkIn().then((_) {
        if (mounted) showCelebrations(context); // 날이 바뀌었으면 출석 (보상 날이면 축하)
      });
    }
    // 앱을 내리면: 지금 상태로 알림 다시 예약 (곧 오르는 칭호, 잠긴 근처 동네, 랜드마크)
    if (state == AppLifecycleState.paused) {
      Reminders.reschedule(s);
      GeoAlerts.refresh(s); // 앱이 꺼져 있어도 근처 잠긴 동네·랜드마크에 가면 알림
      s.uploadScores(force: true); // 동네 순위 점수
    }
  }

  void _check({bool force = false}) {
    if (!mounted) return;
    StoreScope.read(context).refreshInbox(force: force);
  }

  // 지도가 있는 탭은 처음 열 때 만들고 그 뒤로는 유지한다.
  final _visited = <int>{0};

  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: _tab, children: [
          LocalMapTab(active: _tab == 0),
          _visited.contains(1) ? AlbumTab(active: _tab == 1) : const SizedBox(),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          height: 68,
          onDestinationSelected: (i) => setState(() {
            _tab = i;
            _visited.add(i);
          }),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: '동네 지도'),
            NavigationDestination(icon: Icon(Icons.photo_album_outlined), selectedIcon: Icon(Icons.photo_album), label: '추억 앨범'),
          ],
        ),
      );
}
