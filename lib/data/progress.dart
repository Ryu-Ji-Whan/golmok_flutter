import 'content.dart';
import 'geo.dart';

/// 동네 칭호 한 단계. [need] = 이 단계가 되는 데 필요한 점수 (스티커 1개 = 1점, 방문한 날 하루 = 1점)
class Tier {
  const Tier(this.name, this.need, this.reward);
  final String name;
  final int need;

  /// 이 단계가 되면 새로 열리는 스티커 수
  final int reward;
}

const tiers = [
  Tier('신입', 0, 1), // 해금하자마자 (2026-11-30 칭호 이름: 신입 → 순찰대 → 부대장 → 골목대장, 사용자 결정)
  Tier('순찰대', 5, 2),
  Tier('부대장', 15, 3),
  Tier('골목대장', 30, 4),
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

  /// 지도가 얼마나 선명한지 0~1. 칭호 단계마다 확 달라진다 (신입 0.38 → 순찰대 0.58 → 부대장 0.8 → 골목대장 1)
  /// 지도(cartoon_map.html drawFog)의 WASH 값과 짝: 선명도 = 1 - WASH
  double get clarity => const [0.38, 0.58, 0.8, 1.0][tierIndex];

  /// 다음 단계까지 진행률 0~1
  double get progress {
    final n = next;
    if (n == null) return 1;
    final base = tier.need;
    return ((points - base) / (n.need - base)).clamp(0.0, 1.0);
  }
}

String titleOf(String dongName, int tierIndex) => '$dongName ${tiers[tierIndex].name}';

/// 동네 칭호가 올라갈 때 차례대로 열리는 스티커 (칭호 묶음들을 번갈아 하나씩)
List<String> get unlockQueue {
  final earn = [for (final p in packs) if (p.kind == PackKind.earn) p.stickers];
  final out = <String>[];
  for (var i = 0; earn.any((l) => i < l.length); i++) {
    for (final l in earn) {
      if (i < l.length) out.add(l[i]);
    }
  }
  return out;
}

/// 랜드마크 미션: 그 근처에서 랜드마크가 다 보이게 사진을 찍으면 내 지도에 랜드마크가 생긴다
class Landmark {
  const Landmark(this.id, this.name, this.emoji, this.pos, this.radiusM, this.hint, {this.art, this.area = ''});
  final String id, name, emoji;

  /// 입체 그림 이름 (assets/images/lm/<art>.webp, 지도는 assets/map/lm/<art>.svg). 없으면 물음표 그림
  final String? art;

  /// 짧은 지역 이름 (예: 서울 송파)
  final String area;
  String get image => 'assets/images/lm/${art ?? 'unknown'}.webp';
  final LatLng pos;

  /// 이 거리 안에서 찍어야 인정
  final double radiusM;

  /// 미션 설명
  final String hint;
}

const landmarks = [
  Landmark('lotte_tower', '롯데월드타워', '🗼', LatLng(37.5125, 127.1025), 2000, '롯데월드타워가 꼭대기까지 다 보이게 찍어 보세요', art: 'lotte', area: '서울 송파'),
  Landmark('suwon_hwaseong', '수원화성', '🏯', LatLng(37.2871, 127.0120), 1200, '행궁동에서 수원화성 성곽이나 문이 보이게 찍어 보세요', art: 'hwaseong', area: '경기 수원'),
  Landmark('namsan_tower', 'N서울타워', '📡', LatLng(37.5512, 126.9882), 2500, '남산 위 N서울타워가 보이게 찍어 보세요', art: 'namsan', area: '서울 용산'),
  Landmark('gyeongbokgung', '경복궁', '🏛️', LatLng(37.5796, 126.9770), 700, '경복궁 광화문이나 근정전이 보이게 찍어 보세요', area: '서울 종로'),
  Landmark('63building', '63빌딩', '🏢', LatLng(37.5198, 126.9403), 2000, '여의도 63빌딩이 다 보이게 찍어 보세요', area: '서울 영등포'),
  Landmark('gwangan_bridge', '광안대교', '🌉', LatLng(35.1470, 129.1300), 2500, '광안대교가 길게 보이게 찍어 보세요', art: 'gwangan', area: '부산 수영'),
  Landmark('haeundae', '해운대 해수욕장', '🏖️', LatLng(35.1587, 129.1604), 800, '해운대 바다와 모래사장을 찍어 보세요', area: '부산 해운대'),
  Landmark('cheomseongdae', '첨성대', '⭐', LatLng(35.8347, 129.2190), 500, '첨성대가 다 보이게 찍어 보세요', art: 'cheomseong', area: '경북 경주'),
  Landmark('jeonju_hanok', '전주 한옥마을', '🏘️', LatLng(35.8150, 127.1530), 800, '한옥 지붕이 보이게 찍어 보세요', area: '전북 전주'),
  Landmark('khu_gate', '경희대 국제캠퍼스 정문', '🎓', LatLng(37.2473, 127.0784), 250, '정문이 다 보이게 정면에서 찍어 보세요', art: 'khu_gate', area: '경기 용인'),
  Landmark('seongsan', '성산일출봉', '⛰️', LatLng(33.4580, 126.9425), 2500, '성산일출봉이 다 보이게 찍어 보세요', art: 'seongsan', area: '제주 서귀포'),
];

Landmark? landmarkById(String id) {
  for (final l in landmarks) {
    if (l.id == id) return l;
  }
  return null;
}
