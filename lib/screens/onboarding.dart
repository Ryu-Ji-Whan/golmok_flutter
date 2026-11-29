import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/ui.dart';
import 'login.dart';

/// ①-1 온보딩 (2026-11-29 다시 짬: 다짜고짜 설명하지 않고 참새가 먼저 인사 → 큰 그림 3장으로 천천히)
/// 그림: assets/images/onboarding/onboard-{1,2,3}.webp (Codex GPT-6.2-Astra)
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _page = PageController();
  int _i = 0;

  // (그림, 작은 머리말, 제목, 설명)
  static const _slides = [
    ('onboard-1', '하나', '처음 가 본 동네,\n자물쇠가 톡', '그 동네에 들어가 앱을 켜면\n흐릿한 동네 지도가 열려요'),
    ('onboard-2', '둘', '좋았던 곳엔\n스티커를 콩', '자주 붙이고 자주 들를수록\n그 동네가 선명해지고 칭호가 올라가요'),
    ('onboard-3', '셋', '모아 보고,\n살짝 추천해요', '다녀온 곳은 시별 추억 앨범으로,\n정말 좋은 곳은 친구에게 스티커로'),
  ];

  int get _count => _slides.length + 1; // 첫 장 = 인사

  void _next() {
    if (_i == _count - 1) {
      _goLogin();
    } else {
      _page.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            SizedBox(
              height: 48,
              child: _i == 0
                  ? null
                  : Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(onPressed: _goLogin, child: Text('건너뛰기', style: TextStyle(color: C.muted))),
                    ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _page,
                itemCount: _count,
                onPageChanged: (i) => setState(() => _i = i),
                itemBuilder: (_, i) => i == 0 ? const _Hello() : _Slide(_slides[i - 1], active: i == _i),
              ),
            ),
            if (_i > 0)
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var k = 1; k < _count; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: k == _i ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(color: k == _i ? C.forest : C.line, borderRadius: BorderRadius.circular(4)),
                  ),
              ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 20),
              child: PrimaryButton(
                _i == 0 ? '좋아요, 같이 가 봐요' : (_i == _count - 1 ? '시작하기' : '다음'),
                onPressed: _next,
              ),
            ),
          ]),
        ),
      );

  void _goLogin() => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LoginScreen()));
}

/// 첫 장: 참새가 먼저 인사 (말풍선)
class _Hello extends StatelessWidget {
  const _Hello();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          _FadeUp(
            delay: 0,
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32),
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
              decoration: BoxDecoration(
                color: C.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF6B4F3A), width: 2),
                boxShadow: cardShadow,
              ),
              child: Column(children: [
                Text('안녕! 나는 골목대장 참새야', style: jua(24)),
                const SizedBox(height: 6),
                Text('우리 동네 골목골목을\n같이 하나씩 열어 볼래?', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: C.muted, height: 1.5)),
              ]),
            ),
          ),
          const SizedBox(height: 4),
          CustomPaint(size: const Size(28, 16), painter: _Tail()),
          _FadeUp(
            delay: 250,
            child: _Float(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(32),
                child: Image.asset('assets/images/onboarding/splash.webp',
                    width: box.maxWidth * 0.7, height: box.maxWidth * 0.7 * 1.0, fit: BoxFit.cover, alignment: const Alignment(0, 0.55)),
              ),
            ),
          ),
        ]),
      );
}

class _Tail extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);
    canvas.drawPath(p, Paint()..color = const Color(0xFF6B4F3A));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// 소개 한 장: 큰 그림 + 머리말 + 제목 + 설명
class _Slide extends StatelessWidget {
  const _Slide(this.s, {required this.active});
  final (String, String, String, String) s;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final (img, step, title, body) = s;
    return LayoutBuilder(
      builder: (context, box) {
        final size = (box.maxWidth - 48).clamp(0.0, box.maxHeight * 0.56);
        return Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          _Float(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(32),
              child: Image.asset('assets/images/onboarding/$img.webp', width: size, height: size, fit: BoxFit.cover),
            ),
          ),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
            decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(999)),
            child: Text(step, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.orangeText)),
          ),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: jua(30)),
          const SizedBox(height: 10),
          Text(body, textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: C.muted, height: 1.55)),
        ]);
      },
    );
  }
}

/// 살짝 아래에서 떠오르며 나타나기
class _FadeUp extends StatelessWidget {
  const _FadeUp({required this.child, required this.delay});
  final Widget child;
  final int delay;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: 600 + delay),
        curve: Interval(delay / (600 + delay), 1, curve: Curves.easeOutCubic),
        builder: (_, t, c) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: c)),
        child: child,
      );
}

/// 그림이 둥실둥실 천천히 떠 있기
class _Float extends StatefulWidget {
  const _Float({required this.child});
  final Widget child;

  @override
  State<_Float> createState() => _FloatState();
}

class _FloatState extends State<_Float> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600))..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (_, c) => Transform.translate(offset: Offset(0, -6 * Curves.easeInOut.transform(_a.value)), child: c),
        child: widget.child,
      );
}
