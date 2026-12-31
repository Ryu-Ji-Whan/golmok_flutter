import 'dart:math' as math;

import 'content.dart';
import 'geo.dart';

/// 동네 칭호 한 단계. [need] = 이 단계가 되는 데 필요한 그 동 점유율(%)
class Tier {
  const Tier(this.name, this.need, this.reward);
  final String name;
  final double need;

  /// 이 단계가 되면 새로 열리는 스티커 수
  final int reward;
}

/// 3판 칭호 (2026-12-31 사용자 결정): 동 안에서 내 땅(스티커 반경 30m)이 차지한 비율로 정한다
/// 넓은 동은 [occupancyCapKm2]로 쳐서 시골 동네도 스티커 40~50개쯤이면 골목대장에 닿는다
const tiers = [
  Tier('신입', 0, 1),
  Tier('순찰대', 1, 2),
  Tier('부대장', 3, 3),
  Tier('골목대장', 7, 4),
];

/// 스티커 하나가 차지하는 땅의 반지름 (와드처럼, 이 안은 내 땅)
const territoryRadiusM = 30.0;

/// 이보다 넓은 동은 이 넓이로 치고 점유율을 셈 (km²)
const occupancyCapKm2 = 2.0;

/// 동네 하나의 내 기록 상태
class DongStat {
  DongStat({required this.code, required this.stickers, required this.days, required this.occupancy, required this.perSticker});
  final String code;

  /// 붙인 내 스티커 수 (친구 스티커 빼고)
  final int stickers;

  /// 들른 날 수 (전체)
  final int days;

  /// 점유율 % (0~100)
  final double occupancy;

  /// 겹치지 않게 붙였을 때 스티커 하나가 올리는 점유율 %
  final double perSticker;

  int get tierIndex {
    var t = 0;
    for (var i = 0; i < tiers.length; i++) {
      if (occupancy + 1e-9 >= tiers[i].need) t = i;
    }
    return t;
  }

  Tier get tier => tiers[tierIndex];
  Tier? get next => tierIndex + 1 < tiers.length ? tiers[tierIndex + 1] : null;

  /// 다음 칭호까지 대략 남은 스티커 수 (겹치지 않게 붙인다고 칠 때, 끝까지 갔으면 0)
  int get remaining {
    final n = next;
    if (n == null) return 0;
    return math.max(1, ((n.need - occupancy) / perSticker).ceil());
  }

  /// 다음 단계까지 진행률 0~1
  double get progress {
    final n = next;
    if (n == null) return 1;
    final base = tier.need;
    return ((occupancy - base) / (n.need - base)).clamp(0.0, 1.0);
  }
}

/// 점유율 글자 (0.4% / 2.3% / 12%)
String pctText(double p) => p >= 10 ? '${p.round()}%' : '${p.toStringAsFixed(1)}%';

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
