import 'content.dart';
import 'geo.dart';
import 'stickers.dart';

/// 동네 칭호 한 단계. [need] = 이 단계가 되는 데 필요한 점수 (스티커 1개 = 1점, 방문한 날 하루 = 1점)
class Tier {
  const Tier(this.name, this.need, this.reward);
  final String name;
  final int need;

  /// 이 단계가 되면 새로 열리는 스티커 수
  final int reward;
}

const tiers = [
  Tier('초보', 0, 1), // 해금하자마자
  Tier('여행자', 5, 2),
  Tier('주민', 15, 3),
  Tier('토박이', 30, 4),
];

/// 동네 하나의 내 기록 상태
class DongStat {
  DongStat({required this.code, required this.stickers, required this.days});
  final String code;
  final int stickers;
  final int days;

  int get points => stickers + days;

  int get tierIndex {
    var t = 0;
    for (var i = 0; i < tiers.length; i++) {
      if (points >= tiers[i].need) t = i;
    }
    return t;
  }

  Tier get tier => tiers[tierIndex];
  Tier? get next => tierIndex + 1 < tiers.length ? tiers[tierIndex + 1] : null;

  /// 다음 칭호까지 남은 점수 (끝까지 갔으면 0)
  int get remaining => next == null ? 0 : next!.need - points;

  /// 지도가 얼마나 선명한지 0~1. 해금하자마자 흐릿하게(0.45), 토박이면 다 걷힘
  double get clarity {
    final top = tiers.last.need;
    return 0.45 + 0.55 * (points / top).clamp(0.0, 1.0);
  }

  /// 다음 단계까지 진행률 0~1
  double get progress {
    final n = next;
    if (n == null) return 1;
    final base = tier.need;
    return ((points - base) / (n.need - base)).clamp(0.0, 1.0);
  }
}

String titleOf(String dongName, int tierIndex) => '$dongName ${tiers[tierIndex].name}';

/// 동네 칭호가 올라갈 때 차례대로 열리는 스티커 (처음 가진 스티커를 뺀 나머지, 정해진 순서)
List<String> get unlockQueue => [
      for (final id in stickers.keys)
        if (!starterStickers.contains(id) && !welcomeStickers.contains(id)) id,
    ];

/// 랜드마크 미션: 그 근처에서 랜드마크가 다 보이게 사진을 찍으면 내 지도에 랜드마크가 생긴다
class Landmark {
  const Landmark(this.id, this.name, this.emoji, this.pos, this.radiusM, this.hint);
  final String id, name, emoji;
  final LatLng pos;

  /// 이 거리 안에서 찍어야 인정
  final double radiusM;

  /// 미션 설명
  final String hint;
}

const landmarks = [
  Landmark('lotte_tower', '롯데월드타워', '🗼', LatLng(37.5125, 127.1025), 2000, '롯데월드타워가 꼭대기까지 다 보이게 찍어 보세요'),
  Landmark('suwon_hwaseong', '수원화성', '🏯', LatLng(37.2871, 127.0120), 1200, '행궁동에서 수원화성 성곽이나 문이 보이게 찍어 보세요'),
  Landmark('namsan_tower', 'N서울타워', '📡', LatLng(37.5512, 126.9882), 2500, '남산 위 N서울타워가 보이게 찍어 보세요'),
  Landmark('gyeongbokgung', '경복궁', '🏛️', LatLng(37.5796, 126.9770), 700, '경복궁 광화문이나 근정전이 보이게 찍어 보세요'),
  Landmark('63building', '63빌딩', '🏢', LatLng(37.5198, 126.9403), 2000, '여의도 63빌딩이 다 보이게 찍어 보세요'),
  Landmark('gwangan_bridge', '광안대교', '🌉', LatLng(35.1470, 129.1300), 2500, '광안대교가 길게 보이게 찍어 보세요'),
  Landmark('haeundae', '해운대 해수욕장', '🏖️', LatLng(35.1587, 129.1604), 800, '해운대 바다와 모래사장을 찍어 보세요'),
  Landmark('cheomseongdae', '첨성대', '⭐', LatLng(35.8347, 129.2190), 500, '첨성대가 다 보이게 찍어 보세요'),
  Landmark('jeonju_hanok', '전주 한옥마을', '🏘️', LatLng(35.8150, 127.1530), 800, '한옥 지붕이 보이게 찍어 보세요'),
  Landmark('seongsan', '성산일출봉', '⛰️', LatLng(33.4580, 126.9425), 2500, '성산일출봉이 다 보이게 찍어 보세요'),
];

Landmark? landmarkById(String id) {
  for (final l in landmarks) {
    if (l.id == id) return l;
  }
  return null;
}
