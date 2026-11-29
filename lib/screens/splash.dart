import 'dart:math' as math;

import 'package:flutter/material.dart';

/// 앱을 켤 때 잠깐 보이는 대기 화면 (지도·동네 자료를 준비하는 동안)
/// 그림: assets/images/onboarding/splash.webp (참새 없이 책상 위 지도, 위쪽은 제목 자리로 비움. 2026-11-29 임시로 hello 그림을 세로로 합성 → Codex 전용 그림 나오면 교체)
/// 테마 색을 아직 못 읽은 때라 색은 고정값으로 쓴다
class SplashView extends StatefulWidget {
  const SplashView({super.key, this.message, this.onRetry});
  final String? message;

  /// 준비가 실패했을 때 다시 시도 (있으면 점 대신 버튼)
  final VoidCallback? onRetry;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const cream = Color(0xFFFEF6EA),
        forest = Color(0xFF0E5A3C),
        brown = Color(0xFF6B4F3A);
    return ColoredBox(
      color: cream,
      child: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/images/onboarding/splash.webp',
            fit: BoxFit.cover, alignment: Alignment.bottomCenter),
        SafeArea(
          child: Column(children: [
            const SizedBox(height: 56),
            // 제목이 살짝 내려오며 나타난다
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutBack,
              builder: (_, t, child) => Opacity(
                  opacity: t.clamp(0, 1),
                  child: Transform.translate(
                      offset: Offset(0, (1 - t) * -16), child: child)),
              child: const Column(children: [
                Text('골목대장',
                    style: TextStyle(
                        fontFamily: 'Jua',
                        fontSize: 54,
                        color: forest,
                        height: 1)),
                SizedBox(height: 10),
                Text('동네를 열고, 스티커로 기억하는 나만의 지도',
                    style: TextStyle(
                        fontSize: 15,
                        color: brown,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.none)),
              ]),
            ),
            const Spacer(),
            // 아래: 통통 튀는 점 세 개 + 안내 (실패했으면 다시 시도 버튼)
            if (widget.onRetry != null)
              FilledButton(
                onPressed: widget.onRetry,
                style: FilledButton.styleFrom(
                    backgroundColor: forest, shape: const StadiumBorder()),
                child: const Text('다시 시도'),
              )
            else
              AnimatedBuilder(
                animation: _a,
                builder: (_, __) =>
                    Row(mainAxisSize: MainAxisSize.min, children: [
                  for (var i = 0; i < 3; i++)
                    Transform.translate(
                      offset: Offset(
                          0,
                          -6 *
                              math.max(
                                  0,
                                  math.sin(
                                      (_a.value * 2 * math.pi) - i * 0.7))),
                      child: Container(
                        width: 9,
                        height: 9,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                            color: forest.withValues(alpha: 0.75),
                            shape: BoxShape.circle),
                      ),
                    ),
                ]),
              ),
            if (widget.message != null) ...[
              const SizedBox(height: 8),
              Text(widget.message!,
                  style: const TextStyle(
                      fontSize: 12,
                      color: brown,
                      decoration: TextDecoration.none)),
            ],
            const SizedBox(height: 28),
          ]),
        ),
      ]),
    );
  }
}
