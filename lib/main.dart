import 'package:flutter/material.dart';

import 'data/dongs.dart';
import 'data/remote.dart';
import 'data/store.dart';
import 'screens/home.dart';
import 'screens/login.dart';
import 'screens/onboarding.dart';
import 'screens/splash.dart';
import 'theme.dart';
import 'widgets/photo.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 준비하는 동안 대기 화면을 먼저 띄운다 (예전엔 준비가 끝날 때까지 빈 화면)
  runApp(const _Boot());
}

/// 대기 화면을 보여 주면서 앱을 준비하고, 끝나면 부드럽게 넘어간다 (최소 1.4초)
class _Boot extends StatefulWidget {
  const _Boot();

  @override
  State<_Boot> createState() => _BootState();
}

class _BootState extends State<_Boot> {
  AppStore? _store;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    if (_failed) setState(() => _failed = false);
    final wait = Future<void>.delayed(const Duration(milliseconds: 1400));
    try {
      await Photos.init(); // 기록 사진이 들어 있는 앱 폴더 위치
      await Dongs.load(); // 전국 행정동 경계 (동네 해금)
      await Remote.init(); // 서버(Supabase) 연결. 키가 없거나 오프라인이면 폰 DB만 쓴다.
      final store = await AppStore.load(); // 폰 안 데이터베이스에서 기록을 불러온다
      await wait;
      if (mounted) setState(() => _store = store);
    } catch (e) {
      debugPrint('시작 준비 실패: $e');
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: const Duration(milliseconds: 500),
        child: _store == null
            ? MaterialApp(
                debugShowCheckedModeBanner: false,
                home: Scaffold(
                  body: _failed
                      ? SplashView(message: '준비하다 문제가 생겼어요', onRetry: _prepare)
                      : const SplashView(),
                ),
              )
            : GolmokApp(store: _store!),
      );
}

class GolmokApp extends StatelessWidget {
  const GolmokApp({super.key, required this.store});
  final AppStore store;

  @override
  Widget build(BuildContext context) => StoreScope(
        store: store,
        child: _Themed(store: store),
      );
}

/// 테마(지도 테마 = 앱 테마)가 바뀌면 앱 전체 색을 다시 만든다
class _Themed extends StatelessWidget {
  const _Themed({required this.store});
  final AppStore store;

  // 산책 중에는 상태가 1초마다 바뀌므로, 테마 이름이 바뀔 때만 다시 만든다
  @override
  Widget build(BuildContext context) => ValueListenableBuilder<String>(
        valueListenable: C.changes,
        builder: (_, __, ___) => MaterialApp(
          title: '골목대장',
          debugShowCheckedModeBanner: false,
          theme: buildTheme(),
          home: const Gate(),
        ),
      );
}

/// 첫 화면 결정: 처음이면 온보딩, 로그아웃 상태면 로그인, 아니면 동네 지도.
/// 가입·로그인·로그아웃 뒤에는 첫 화면까지 돌아오기만 하면 여기서 알맞은 화면을 보여 준다.
class Gate extends StatelessWidget {
  const Gate({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    if (s.loggedIn) return const HomeShell();
    if (s.profile != null) return const LoginScreen();
    return const OnboardingScreen();
  }
}
