import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../data/progress.dart';
import '../data/store.dart';
import '../theme.dart';
import '../widgets/map_layers.dart';
import '../widgets/ui.dart';

const _sun = Color(0xFFFFD45E);

/// 쌓인 축하(해금·칭호·랜드마크)를 하나씩 보여 준다
Future<void> showCelebrations(BuildContext context) async {
  final s = StoreScope.read(context);
  while (context.mounted) {
    final c = s.takeCelebration();
    if (c == null) return;
    await showCelebration(context, c);
  }
}

Future<void> showCelebration(BuildContext context, Celebration c) {
  HapticFeedback.mediumImpact();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '닫기',
    barrierColor: Colors.black.withValues(alpha: 0.55),
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, __, ___) => _CelebrationCard(c),
    transitionBuilder: (_, a, __, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)), child: child),
    ),
  );
}

class _CelebrationCard extends StatefulWidget {
  const _CelebrationCard(this.c);
  final Celebration c;

  @override
  State<_CelebrationCard> createState() => _CelebrationCardState();
}

class _CelebrationCardState extends State<_CelebrationCard> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..forward();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final String head, title, body;
    switch (c.kind) {
      case 'unlock':
        head = '동네 해금!';
        title = '${c.dong!.name} 문이 열렸어요';
        body = '흐릿한 지도가 나타났어요. 스티커를 붙이고 자주 들를수록 지도가 진해지고 칭호가 올라가요.\n지금 칭호: ${titleOf(c.dong!.name, 0)}';
      case 'tier':
        head = '칭호가 올랐어요!';
        title = titleOf(c.dong!.name, c.tierIndex);
        body = c.tierIndex + 1 < tiers.length
            ? '${eunNeun(c.dong!.name)} 이제 더 선명하게 보여요. 다음 칭호는 "${titleOf(c.dong!.name, c.tierIndex + 1)}"예요.'
            : '${c.dong!.name}의 지도가 활짝 맑아졌어요. 최고 칭호예요!';
      default:
        head = '랜드마크 미션 성공!';
        title = '${c.landmark!.emoji} ${c.landmark!.name}';
        body = '내 지도에 ${iGa(c.landmark!.name)} 생겼어요. 동네 지도와 추억 앨범에서 볼 수 있어요.';
    }
    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          width: math.min(MediaQuery.of(context).size.width - 48, 360),
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 18),
          decoration: BoxDecoration(color: C.white, borderRadius: BorderRadius.circular(28), border: Border.all(color: C.ink, width: 2.5)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(height: 130, child: AnimatedBuilder(animation: _a, builder: (_, __) => _hero(c))),
            const SizedBox(height: 6),
            Text(head, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: C.orangeText)),
            const SizedBox(height: 4),
            Text(title, textAlign: TextAlign.center, style: jua(26)),
            const SizedBox(height: 10),
            Text(body, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: C.muted, height: 1.55)),
            if (c.newStickers.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('새 스티커 ${c.newStickers.length}개가 열렸어요', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.forest)),
              const SizedBox(height: 8),
              Wrap(spacing: 6, runSpacing: 6, alignment: WrapAlignment.center, children: [
                for (var i = 0; i < c.newStickers.length; i++)
                  AnimatedBuilder(
                    animation: _a,
                    builder: (_, child) {
                      final t = Curves.elasticOut.transform(((_a.value - 0.45 - i * 0.08) / 0.5).clamp(0.0, 1.0));
                      return Transform.scale(scale: t, child: child);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(14)),
                      child: StickerImg(c.newStickers[i], size: 48),
                    ),
                  ),
              ]),
            ],
            const SizedBox(height: 18),
            PrimaryButton('좋아요', height: 50, onPressed: () => Navigator.pop(context)),
          ]),
        ),
      ),
    );
  }

  /// 위 그림: 해금이면 자물쇠가 흔들리다 열리고, 칭호면 별, 랜드마크면 그 이모지가 튀어나온다
  Widget _hero(Celebration c) {
    final v = _a.value;
    if (c.kind == 'unlock') {
      final shake = v < 0.45 ? math.sin(v * 60) * 0.18 * (1 - v / 0.45) : 0.0;
      final opened = v >= 0.45;
      final pop = opened ? Curves.easeOutBack.transform(((v - 0.45) / 0.35).clamp(0.0, 1.0)) : 0.0;
      return Stack(alignment: Alignment.center, children: [
        Opacity(
          opacity: pop,
          child: Transform.scale(
            scale: 0.6 + pop * 0.7,
            child: Container(width: 120, height: 120, decoration: BoxDecoration(shape: BoxShape.circle, color: _sun.withValues(alpha: 0.45))),
          ),
        ),
        Transform.rotate(
          angle: shake,
          child: Transform.translate(
            offset: Offset(0, -10 * pop),
            child: Icon(opened ? Icons.lock_open_rounded : Icons.lock_rounded, size: 88, color: opened ? C.orange : C.ink),
          ),
        ),
      ]);
    }
    final t = Curves.elasticOut.transform((v / 0.8).clamp(0.0, 1.0));
    return Stack(alignment: Alignment.center, children: [
      Transform.rotate(
        angle: v * 1.2,
        child: Icon(Icons.auto_awesome, size: 130 * t, color: _sun),
      ),
      Transform.scale(
        scale: t,
        child: c.kind == 'tier'
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(color: C.forest, borderRadius: BorderRadius.circular(999), border: Border.all(color: C.ink, width: 2)),
                child: Text(tiers[c.tierIndex].name, style: jua(30, color: C.white)),
              )
            : Text(c.landmark!.emoji, style: const TextStyle(fontSize: 72)),
      ),
    ]);
  }
}
