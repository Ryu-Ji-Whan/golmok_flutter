import 'stickers.dart';

// 데모용 고정 데이터 (Expo 앱 src/lib/content.ts 와 같은 내용).
// 서버가 생기면 API 응답으로 바뀌는 부분이다.

class Character {
  const Character(this.id, this.name);
  final String id;
  final String name;
}

const characters = [
  Character('a02', '빼꼼 고양이'),
  Character('a00', '산책 고양이'),
  Character('a04', '응원 고양이'),
  Character('a21', '낮잠 고양이'),
  Character('c01', '골목 참새'),
  Character('c13', '깃발 참새'),
];

/// 스티커 묶음 종류 (2판, 데모라 결제 없음)
/// starter·welcome = 처음부터 / free = 상점에서 무료로 받기 / earn = 동네 칭호가 오르면 하나씩 열림 / legend = 아무 동네나 골목대장
enum PackKind { starter, welcome, free, earn, legend }

class Pack {
  const Pack(this.id, this.name, this.desc, this.kind, this.stickers, {this.howToGet, this.isNew = false});
  final String id;
  final String name;
  final String desc;
  final PackKind kind;
  final List<String> stickers;
  final String? howToGet;
  final bool isNew;
}

const _fixedPacks = [
  Pack('starter', '기본 팩', '처음부터 가진 스티커', PackKind.starter,
      ['a00', 'a01', 'a02', 'a04', 'a21', 'c01', 'a11', 'a13', 'a14', 'a15', 'a18', 'a19']),
  Pack('welcome', '환영 팩', '가입 선물', PackKind.welcome, ['c13', 'a20', 'a17']),
  Pack('say', '한마디', '스티커 6종', PackKind.free, ['say_good', 'say_again', 'say_matjip', 'say_photo', 'say_secret', 'say_sparkle'], isNew: true),
  Pack('snack', '골목 간식', '스티커 6종', PackKind.free, ['snack_bungeo', 'snack_tteok', 'snack_hotteok', 'snack_icecream', 'snack_coffee', 'snack_goguma'], isNew: true),
  Pack('weather', '오늘 날씨', '스티커 6종', PackKind.free, ['wx_sun', 'wx_cloud', 'wx_rain', 'wx_snowman', 'wx_rainbow', 'wx_moon'], isNew: true),
  Pack('friends', '동네 친구들', '스티커 6종', PackKind.free, ['ani_shiba', 'ani_loaf', 'ani_duck', 'ani_squirrel', 'ani_hedgehog', 'ani_pigeon'], isNew: true),
  Pack('shops', '골목 가게', '스티커 8종 · 새 그림', PackKind.free, ['shop_bakery', 'shop_flower', 'shop_laundry', 'shop_stationery', 'shop_bookstore', 'shop_cafe', 'shop_market', 'shop_bunsik'], isNew: true),
  Pack('moments', '동네 순간', '스티커 8종 · 새 그림', PackKind.free, ['moment_sunset', 'moment_rainwindow', 'moment_cherry', 'moment_snowalley', 'moment_catnap', 'moment_bicycle', 'moment_playground', 'moment_bench'], isNew: true),
  Pack('legend', '골목대장 한정', '아무 동네나 "골목대장"이 되면 열려요', PackKind.legend, ['b11', 'b12'], howToGet: '아무 동네나 골목대장 되기'),
];

/// 칭호로 여는 묶음: 위 묶음에 없는 스티커를 종류별로 (고양이·참새·소품·장소)
final List<Pack> packs = () {
  final used = {for (final p in _fixedPacks) ...p.stickers};
  final earn = <Pack>[];
  const names = {StickerCategory.cat: '골목 고양이', StickerCategory.sparrow: '참새 친구', StickerCategory.thing: '골목 소품', StickerCategory.place: '골목 풍경'};
  for (final e in names.entries) {
    final ids = [for (final st in stickers.values) if (st.category == e.key && !used.contains(st.id)) st.id];
    if (ids.isNotEmpty) earn.add(Pack('earn_${e.key.name}', e.value, '스티커 ${ids.length}종', PackKind.earn, ids, howToGet: '동네를 해금하고 칭호를 올리면 하나씩 열려요'));
  }
  // 보관함 기본 순서: 기본·환영 → 무료 → 칭호 → 골목대장 한정
  return [
    ..._fixedPacks.where((p) => p.kind == PackKind.starter || p.kind == PackKind.welcome),
    ..._fixedPacks.where((p) => p.kind == PackKind.free),
    ...earn,
    ..._fixedPacks.where((p) => p.kind == PackKind.legend),
  ];
}();

Pack? packById(String id) {
  for (final p in packs) {
    if (p.id == id) return p;
  }
  return null;
}

final starterStickers = _fixedPacks[0].stickers;
final welcomeStickers = _fixedPacks[1].stickers;
final legendStickers = _fixedPacks.last.stickers;

/// 쓸 수 없는 닉네임 (운영용 이름)
const takenNicknames = ['골목대장', '관리자', '운영자', 'admin'];
