# 골목대장 (golmok_flutter) — 에이전트 작업 지침

배포할 앱은 이 저장소다. (`~/Downloads/golmok-app`은 예전 Expo 데모, 더 이상 손대지 않음)
전역 규칙(한국어 답변, 비밀값 금지 등)은 `~/.claude/CLAUDE.md`를 따른다.

## 구조

- Flutter 앱 `lib/` — 화면 `lib/screens/`, 데이터 `lib/data/`(db·store·remote·places·geo), 공통 부품 `lib/widgets/`, 색 `lib/theme.dart`
- 지도: `assets/map/cartoon_map.html`(MapLibre + OpenFreeMap 만화풍, WebView) ↔ `lib/widgets/cartoon_map.dart`
- 폰 DB: SQLite `lib/data/db.dart` (지금 4판: 3판 spots.from_name, 4판 spots.photos(JSON 목록)·dong). 상태·동기화 `lib/data/store.dart`
- 동 경계: `assets/data/dong.json.gz` (전국 행정동 3,559개, 통계청 SGIS 공공누리1 + vuski/admdongkor CC BY 4.0 → **출처 표시 필수**, 프로필·도감에 적어 둠). 새 자료로 바꿀 때 `python3 -I tool/build_dong.py 원본.geojson assets/data/dong.json.gz`. 읽기·찾기 `lib/data/dongs.dart`
  - OpenStreetMap은 한국 동 경계가 빠진 곳이 많고(수원 행궁동 없음) Overpass는 앱용 사용을 막아서 안 씀
- 서버: Supabase `lib/data/remote.dart`, URL·공개 키 `lib/config.dart`
- 동네 이름: OpenStreetMap Nominatim `lib/data/places.dart` (1초 1회 규칙, 실패 시 30초 쉼)

## 작업 방식: 구현 = Claude, 리뷰 = Codex (2026-11-29 사용자 요청, Orca)

- 이 저장소는 Orca 프로젝트로 등록됨 (repo id `dfca6606-b17b-4fc0-ae7d-89baef790533`). Claude가 `main`에서 구현하고, 큰 변경 뒤에는 **Codex를 새 worktree에서 리뷰어로** 돌린다 (같은 모델이 쓰고 검사하면 자기 코드를 감싸게 됨)
- 리뷰 맡기기: `orca orchestration worker-start --spec-file <리뷰 지시.md> --agent codex --worktree new-top-level --repo id:dfca6606-b17b-4fc0-ae7d-89baef790533 --name <이름> --base-branch main` → worktree는 `~/orca/workspaces/golmok_flutter/<이름>` (저장소 밖이라 .gitignore 필요 없음). Codex는 고치지 않고 보고만(읽기 전용 지시), 맞는 지적만 Claude가 main에서 고침. 끝나면 결과를 기다렸다가 받음(폴링 금지, Orca가 깨움)
- 리뷰 범위는 커밋 범위(`<시작>^..HEAD`)와 경로로 좁혀 준다. 보고는 한국어, 심각도·파일:줄·실패 상황·고칠 방법
- 비밀값(.env 등)이 없는 저장소라 `.worktreeinclude`는 필요 없음

## 빌드·배포 (이 맥에는 Xcode 없음 → 앱 빌드는 GitHub Actions)

- 맥에 Flutter 3.50.0 stable 설치됨 (`~/development/flutter`, PATH는 `~/.zshrc`). push 전에 `flutter analyze`로 오류 검사 (info는 무시 가능, error 0이어야 함)

- `main`에 push → `.github/workflows/build.yml`이 `flutter create`로 android/ios 생성 → APK·IPA를 Releases에
  - 권한 문구, 로그인 복귀 주소 `golmok://login-callback`, 앱 아이콘(flutter_launcher_icons), 고정 서명 키는 이 워크플로에서 넣는다
- `README.md`·`docs/`·`supabase/`만 바뀌면 앱 빌드 안 함
- `docs/` = GitHub Pages: 디자인 시안 `docs/design/`, 이메일 인증 완료 페이지 `docs/auth/`
  - **2026-12-31부터 보드 = 3판** (맨 위 "★ 3판 땅따먹기" 줄: V2Territory·V2Tiers·V2Board·V2King·V2Streak·V2Weather·V2Themes, 공통 가짜 지도 `screens/v2map.js`에 내 땅·칭호 장식·1등 표시·날씨. V2Clarity는 지움)
  - **2026-11-29부터 보드 = 2판 전용** `docs/design/index.html` (아이콘 시안 `img/icons/`, 화면 `screens/V2*.dc.html` + `v2.css`·`v2map.js`·`tabbar2.js`·`stickerbox.js`). 1판 보드는 `docs/design/v1.html`로 보관. 발표 자료는 보드와 따로 Artifact(메모리 pitch-deck-link)
  - 시안 화면 `docs/design/screens/*.dc.html`: 대부분 손으로 쓴 HTML + `screens/app.css` (2026-11-26에 앱과 맞춰 다시 씀, 아래 탭 줄은 `screens/tabbar.js` 5칸). PhotoEdit·PhotoEditEmpty·PhotoLimit·PhotoSaved·SignupCharacter 5개만 아직 디자인 도구가 묶은 큰 파일
  - 앱에 없는 화면은 보드에 두지 않는다 (기관 캠페인·제휴 가게·지도 꾸미기·회원가입 한눈에는 2026-11-26에 뺌). 앱 화면을 바꾸면 시안도 같이
  - `docs/design/map/index.html`은 앱 지도(`assets/map/cartoon_map.html`)를 그대로 복사한 것 → 지도를 고치면 같이 복사. 테마 미리보기 그림 `docs/design/img/theme-*.jpg`
- `docs/design/` 바뀌면 `screenshots.yml`이 README용 PNG(`docs/screenshots/`)를 다시 찍는다
- 끝나면 `gh release download`로 IPA를 `~/Downloads/golmok-flutter-unsigned.ipa`에 받아 둔다 (사용자는 Sideloadly로 설치)
- 커밋 메시지는 한국어, 끝에 `Co-Authored-By` 줄

## 서버 (Supabase 프로젝트 `iozoocgrtqzscexbxtox`)

- 처음 `supabase/schema.sql`, 이후 `supabase/migrations/00N_*.sql`을 번호 순서로 SQL Editor에서 실행 (사용자가 직접)
  - 002 아이디 로그인(accounts·username_taken·가입 트리거), 003 걸은 동네 리더보드, 004 거리 기준(area_steps·add_area_meters) — **2026-11-16에 모두 실행 확인됨**
  - 005 친구·스티커 보내기(friend_links·gifts·my_friends·my_gifts·저장소 버킷 gifts·spots.from_name) — 2026-11-19 실행 확인됨
  - 006 친구 방(rooms·room_members·room_spots, create_room·join_room·invite_to_room·room_today 등) — 2026-11-26 만듦, **사용자 실행 확인 전**
  - 007 동네 2주 리더보드(dong_scores·save_dong_score·dong_board)·1등 골목대장 랜드마크(dong_kings·dong_kings_of·claim_king) — 2026-12-31 만듦, **2026-12-31 실행 확인됨**
- Edge Function `login-with-username`(아이디→이메일을 서버에서만 찾아 로그인, JWT 확인 끔) — 배포 확인됨
  - 앱은 `functions.invoke` 대신 apikey 헤더만 붙여 직접 호출 (새 키 `sb_publishable_`가 Authorization에서 거절됨)
- 공개 키(`sb_publishable_`)만 앱에. secret·service_role 키, DB 비밀번호는 절대 코드·대화에 넣지 않음
- 서버 상태 확인은 공개 키로 REST/RPC를 불러 본다 (로그인 필요한 함수는 401 permission denied가 정상)
- Supabase 기본 메일 서버라 인증 메일 템플릿 수정 불가(Custom SMTP 필요) — 지금은 기본 영어 메일

## 정해진 것 (바꾸기 전에 사용자와 상의)

### 3판: 땅따먹기 (2026-12-31 사용자 결정, 2판 위에 더함)
- **내 땅**: 스티커마다 반경 30m(`territoryRadiusM`)가 내 땅 (와드처럼). **혼자 채우기**(남과 뺏기 없음, 지도엔 내 땅만). 점유율 = 동 안 내 땅 넓이 ÷ 동 넓이, 2km²보다 넓은 동은 2km²로 침(`occupancyCapKm2`) → `lib/data/territory.dart`(4m 칸으로 겹친 곳 한 번만)
- **칭호 = 점유율 구간**: 신입 0 / 순찰대 1% / 부대장 3% / 골목대장 7% (`progress.dart` tiers.need = %). 예전 점수(스티커+들른 날)는 칭호에 안 씀
- **내 땅 = 와드, 늘 켜짐** (2026-12-31 사용자 의견: 켜기/끄기 버튼 뺌): 해금한 동은 안개를 반만 걷어 흐리게 두고(`OPEN_LIFT`), 스티커 둘레 30m 원 안만 맑게 밝힘 + 가는 빛 테두리. 이름표 "순찰대 · 2.1%" (`setTerritory`, `drawTerritory`)
- **칭호가 오를수록 동에 장식** (색 선명도 대신, 사용자 의견): 순찰대 깃발 3 / 부대장 깃발 5 + 구름 3 / 골목대장 깃발 6 + 구름 + 큰 깃발·왕관·반짝이. 테마마다 모양 다름(밤 = 등불·반딧불, 레트로 = 픽셀 깃발·구름, 보물 = 붉은 깃발+X·금화). `drawDecor`, 자리는 동마다 고정(`sitesFor`). 예전 WASH(종이색 덮기)는 없앰
- **테마 4개**: 기본(pastel)·밤 산책·레트로·보물 지도 (연필·수채화·벚꽃 뺌, 쓰던 폰은 pastel로). **밤 자동**: 저녁 7시~아침 6시 밤 산책(kv `auto_night`, 기본 켬, 테마 화면 스위치) — `AppStore.effectiveTheme`, 1분마다 `checkNight`
- **날씨 효과**: Open-Meteo(키 없음, 위치는 0.1도로 뭉갬) 지금 날씨 → 비·눈·구름·안개·천둥 (`lib/data/weather.dart`, JS `setWeather`, kv `weather_fx`)
- **날짜는 모두 한국 시간**(`kstNow()`): 출석·들른 날·걸은 거리·2주 순위. 밤 자동 전환만 폰 시각(실제로 어두운지)
- **연속 출석**: 하루 한 번 앱 켜면 출석(marks `attend`). 한 주(월~일)에 한 번 빠진 하루를 **출석 방패**가 막음. 3·7·14·30일 보상 스티커 1·2·2·3개(marks `streak`) — `lib/data/streak.dart`, 위 줄 🔥 칩 → `streak_sheet.dart`
- **동네 리더보드 (2주)**: 한국 시간 2026-01-05(월)부터 14일씩. 점수 = 그 동 들른 날 ×3 + 연속 출석 ×3 + 점유율 1%당 2점 + 걸은 거리 1km당 1점(`lib/data/board.dart`, 서버 007이 같은 식으로 다시 계산)
  - 걸은 거리 = **앱이 켜져 있고 동네 지도 탭일 때만** 위치를 따라가며 셈(초속 7m 넘으면 안 셈, kv `walk_m`)
  - 동네 상세(`DongPanel`) = 칭호 카드 + [동네 순위 | 붙인 스티커]. 순위 디자인(2026-12-31 사용자 선택 "A + 상세 C"): **위 3명 시상대**(1등 왕관) → 초록 **내 순위 카드**(n등 / 인원 · 상위 %, 내 점수) → 다음 목표(바로 위 순위까지·1등까지 몇 점) → 4등부터 목록 → "순위에서 내 이름 숨기기"(hide_rank). 내 순위 카드를 누르면 **내 점수 대시보드**(`showScoreDetail`: 상위 % 원 그래프, 점수 내역 색 막대, 위 사람들과 점수 막대 비교). 예전 피라미드는 뺌 메인 칭호 카드·도감 동네·지도 왕관을 누르면 열림 (도감에선 "지도에서 보기" 버튼)
  - **1등 골목대장**: 지난 2주 1등 = 이번 2주 1등 골목대장. 자기 스티커 하나를 골라 동네 랜드마크로(`claim_king`) → 그 동네를 보는 **모든 사람** 지도에 금빛 받침대+왕관+닉네임 (사용자 허락한 위치 공개 예외). JS `setKings`

### 2판: 동네 해금 (2026-11-29 사용자 결정, 1판은 브랜치·태그 `backup/v1-sticker-map`·`v1-sticker-map`에 백업)
- 산책 기능 뺌 (산책·안개 칸·걸은 거리·리더보드·피드·친구 방·상점·SNS 카드 화면 삭제). 앱 = **나만의 지도 백과사전: 동네를 해금하고 스티커로 장소를 기억**
- 아래 탭 2개: **동네 지도**(`local_map.dart`, 해금·스티커) / **추억 앨범**(`album.dart`, 시별 앨범). 이름은 내가 추천, 사용자가 바꿀 수 있음
- 해금: 행정동마다 자물쇠. 그 동 안에서 앱을 켜면(위치) 자동으로 열리고 흐린 지도. 해금한 동 안에서만 스티커 붙이기
- 점수 = 그 동에 붙인 내 스티커 수 + 들른 날 수(하루 1점, 앱 켤 때·다시 열 때 위치로 셈). 받은(추천) 스티커는 점수 X
  - 칭호 `progress.dart` tiers: **신입 0 / 순찰대 5 / 부대장 15 / 골목대장 30** → "행궁동 순찰대" (2026-11-30 게임 느낌으로 바꿈, 예전 초보·여행자·주민·토박이). 선명도는 단계마다 확(아래)
  - 단계마다 새 스티커(1·2·3·4개, `unlockQueue` 순서). 처음 가진 스티커 = 기본 팩 + 환영 팩
  - 서버 저장은 marks 표 재사용: dong(해금)·visit(동@날짜)·tier(동:단계)·landmark. 서버 SQL 변경 없음
- 지도 안개(2판): 동 단위 캔버스. 잠긴 곳 짙게, 해금한 동은 clear만큼 걷힘, 경계선·자물쇠·이름표(줌 12.6 미만이면 숨김) `setRegions`
  - 자물쇠 그림 = Codex (2026-11-29, 이모지 🔒 대신): 지도 `assets/map/lock/lock.webp`·지금 있는 동 `lock-here.webp`, 해금 축하 `assets/images/lock/lock→lock-open.webp`
  - 내 위치 점은 DOM 표시(`.me-dot`)라 안개 위에 그려짐 (예전 GL 층은 안개에 같이 흐려졌음)
- 랜드마크 미션 `progress.dart` landmarks (2026-11-29 경희대 국제캠퍼스 정문 `khu_gate` 추가): 반경 안에서 **카메라로** 찍으면 성공 → 지도에 입체 그림이 "세워짐"
  - 동네 지도 오른쪽 "○○ 미션" 버튼: 반경 안에서만, **이미 깬 곳은 안 뜸**, × → "이번만 숨기기"(반경을 벗어났다 다시 오면 또 뜸) / "오늘 하루 보지 않기"(kv `mission_hidden_day`) (2026-11-30 사용자 의견). 도감에서는 언제든
  - 깬 랜드마크는 **웅장하게**(88px + 발밑 금빛 + 금빛 이름 띠, 줌 13.6 미만 60px·12.6 미만 46px 그림만). 13.6 미만에선 근처 스티커와 한 묶음이 되고 묶음에 "스티커 n · 랜드마크 m"으로 따로 셈
  - 추억 앨범 지도: 랜드마크는 **어느 배율에서나** 보이고 겹치면 가장 먼저 자리 잡음(8.7 미만은 작게·이름 없이)
  - 인증 = **위치 + 방향** (2026-11-29 사용자 결정 "2번"): 반경 안 + 25m보다 멀면 `_AimSheet`에서 폰 뒤쪽 카메라가 랜드마크 방향 ±35° 안에 0.6초 있어야 "이 방향으로 찍기"가 켜짐. 센서가 3초 안에 답 없으면 그냥 찍게 함. 사진 속 내용(AI·유사도) 확인은 안 함
  - 방향 `lib/data/heading.dart`: 안드로이드 sensors_plus, 아이폰은 build.yml이 AppDelegate에 넣는 CoreMotion 채널 `golmok/heading`(보정된 자기장). 자북 보정 -8.5°
- 알림 `reminders.dart` (flutter_local_notifications, 폰에서 예약): 앱을 내릴 때 다시 예약 — 내일 19:00 / 모레 12:30 / 나흘 뒤 19:00, 곧 오르는 칭호·근처 잠긴 동·랜드마크. 프로필에 "알림 시험 보내기(10초 뒤)"
  - **그 자리에 가면 알림** `geo_alerts.dart` (2026-11-29, native_geofence + permission_handler): 프로필 스위치 **두 개**(2026-11-30 나눔): 랜드마크 미션 근처(kv `geo_alerts_lm`) / 잠긴 동네 근처(`geo_alerts_dong`), 위치 "항상 허용" 필요. 동네 지도에서 위치를 처음 잡은 뒤 "랜드마크 근처에 가면 알려 드릴까요?"를 한 번 물어봄(kv `geo_ask`). 앱을 내릴 때 못 깬 랜드마크(반경+300m, 동네도 켜면 7곳·아니면 19곳)를 먼저, 남는 자리에 잠긴 동(동 가운데 350m)으로 구역을 깔고(아이폰 20개 제한), 들어가면 앱이 꺼져 있어도 알림, 한 구역은 한 번만. build.yml이 안드로이드 백그라운드 위치 권한·receiver·service, iOS Always 문구·AppDelegate 등록 코드를 넣음. iOS 빌드는 Swift Package Manager(Podfile 없음)
  - 안드로이드: build.yml이 desugaring·receiver·POST_NOTIFICATIONS를 넣음
- 추억 앨범: 스티커를 붙인 시(특별·광역시는 시 전체, 그 밖은 ○○시/군)를 지도에 색칠+거품, 누르면 시간 순 앨범. 스티커 한 곳에 사진 10장까지
- 공유는 좁게: **친구에게 추천하기**(예전 스티커 보내기)만. 피드·SNS 카드 없음

- **2판 시안 반영 (2026-11-29, 디자인 보드 `docs/design/` "★ 2판 프로토타입" = 기준 시안)**
  - 친구에게 받은 스티커: 지도에서 반투명 + 주황 점 테두리 + "From. 닉네임" 말풍선. 누르면 `FriendSpotScreen`(사진·글, 추천하기 없음) → "직접 가서 내 스티커로 만들기"(50m 안에서 켜짐, 만들면 친구 스티커 지우고 내 스티커에 `spots.via` 꼬리표). 점수·도감 목록·추억 앨범·사진 이어 보기에 안 넣음
  - 선명도: **단계마다 확** (2026-11-29 저녁 사용자 결정): 해금한 동은 안개를 다 걷고 그 위에 종이색(테마 바탕색)을 칭호 단계별로 덮음 — 신입 62%(빗금은 뺌) / 순찰대 42% / 부대장 20% / 골목대장 0 (`drawFog` WASH, `DongStat.clarity`)
  - 랜드마크: 입체 그림(지도 `assets/map/lm/*.webp`, 화면 `assets/images/lm/*.webp`). 7곳 모두 Codex 그림(2026-11-30 새벽 예약 작업으로 khu_gate·롯데·남산·광안·성산, 원본 `~/Downloads/golmok-art-codex/landmarks/` 1024 투명 PNG → 화면 512·지도 256 WebP). 새 랜드마크는 `~/golmok-codex-job/style.txt` 결로 Codex에 맡기고 hwaseong·cheomseong을 참고 그림으로. **획득한 것만 지도에 선다**, 멀리 보면 작아지거나 묶음에 들어감(From 말풍선은 13.6 미만에서 숨김). 목록은 `LandmarkBookScreen`
  - 추억 앨범 (2026-11-29 저녁 고침): 만화풍 지도(MapLibre) 위에 **도 단위 10권역**(서울·경기·강원·충북·충남·전북·전남·경북·경남·제주, 광역시는 그 도에) 칠하기(`assets/data/regions.json.gz`, `tool/build_regions.py`, JS `setAlbum`). 줌 7.6 미만 = 도별 내 스티커 개수, 이상 = 시별 개수, 획득 랜드마크는 늘(아래). 겹치면 개수 적은 것부터 숨김(`layoutAlbum`). 위 "📔 추억 앨범 ›"(시별 앨범)·"🏯 랜드마크 ›" 같은 크기. 시별 앨범 보기 버튼 없앰 → 시별 앨범(표지 = 권역 색) → 시 앨범 → 사진 이어 보기
  - 동네 지도 묶음 표시(겹친 스티커 개수)·프로필 개수에 친구 스티커 안 셈
  - 2026년 전남·광주 통합(전남광주통합특별시, 코드 12): 광주의 구는 시 "광주", 나머지는 시·군 (`tool/build_dong.py`)
  - 스티커 보관함 `lib/widgets/sticker_box.dart`: 카톡 이모티콘 창처럼 묶음 줄(옆으로 밀림) + 맨 오른쪽 🏪 상점 고정, ⚙️ 묶음 관리(숨기기·순서, kv `pack_order`·`pack_hidden`). 프로필과 스티커 붙이기 화면이 같이 씀
  - 묶음 `content.dart` packs: 기본·환영(처음부터) / 무료 4묶음(한마디·골목 간식·오늘 날씨·동네 친구들, 상점에서 받기) / 칭호 묶음(종류별, 칭호 오르면 하나씩) / 골목대장 한정(아무 동네 골목대장). **데모라 결제 없음**
  - 나중에 가볼 곳 `later.dart` (프로필 > 지도 테마 아래): 아직 내 스티커로 안 만든 친구 스티커를 시별로. 친구를 누르면 `FriendDetailScreen` = 받은(안 가 본 곳·다녀온 곳 `via`)/보낸 스티커. 보낸 기록은 폰 DB 6판 `sent` 표에만 (2026-11-29부터, 서버 X)
  - Codex 스티커 16종(2026-11-29): 무료 묶음 '골목 가게'(shop_*)·'동네 순간'(moment_*), 원본 `~/Downloads/golmok-art-codex/stickers/`(1024 투명 PNG) → 320 WebP
  - 새 스티커 24종: `tool/make_stickers.py`(SVG 원본 `docs/design/img/st2/`) → 크롬으로 WebP로 바꿔 `assets/map/stickers/`

### 1판에서 이어지는 것 (아래 중 산책·안개·리더보드·피드·친구 방·SNS 카드·내 지도 항목은 2판에서 없어짐)

- 로그인: **아이디·비밀번호**(이메일 인증 가입) + **카카오**. 구글은 보류(`login.dart`에 주석으로 남김), Apple은 유료 개발자 계정 전까지 숨김
- 카카오: Supabase가 항상 account_email을 요청 → 카카오 앱을 개인 개발자 비즈 앱으로 전환함, 이메일 동의항목 켜기가 필요
- 안개: 걸은 곳 주변 **40m**, 격자 **20m 칸**, 동글동글 구름 모양(캔버스). 예전 50m 칸은 자동 이전(`migrateCells50to20`, marks `meta/cell20`)
- 사람에게 보이는 숫자는 **칸 수가 아니라 걸은 거리**
- 리더보드: **실제로 걸은 동(시·구·동 전체 이름) 기준, 최근 7일 걸은 거리**. 데모 걷기·초속 7m 넘는 이동(차·버스)은 순위 거리에 안 넣음(2026-11-26, 그 전 데모 걷기 거리는 서버에 남아 있을 수 있음). 앱을 내리면 안 보낸 거리 바로 전송. 기본은 지금 있는 동네, 내 동네(주 생활 동네)·이번 주 걸은 동네별 순위, 리더보드에 나 숨기기. 동네 대장 보상은 내 동네·4명 이상·3위 안
- 내 동네: 전국 검색 + 현재 위치로 찾기 (고정 목록 없음)
- 다른 사람에게는 경로·좌표를 절대 보여 주지 않는다 (피드는 좌표 빼고, 리더보드는 닉네임·점수만). 예외: 내가 친구에게 직접 보낸 기록 한 곳의 위치, 내가 들어간 친구 방 사람들에게 오늘 경로·방에 올린 스티커, **1등 골목대장이 고른 랜드마크 한 곳**(3판)
- 예시·데모 데이터는 넣지 않는다 (가짜 이웃·글·스탬프 투어·제휴 가게·쿠폰 모두 삭제함)
- 사진: 찍기·앨범, 폰 앱 폴더에 `file:photos/…`로 저장 (서버 업로드는 아직)
- 사진 꾸미기 `lib/screens/photo_edit.dart`: 스티커 20개까지 + 날짜 도장 1개, 완료하면 꾸민 PNG가 원본을 대신함. 갤러리 저장 `gal`(앨범 "골목대장"), 공유 `share_plus`
- 지도 꾸미기는 2026-11-26 사용자 결정으로 뺌 (화면·MapDeco·store 코드 삭제. 폰에 남은 kv `map_deco`는 안 씀, 지도 html의 setDecos는 안 쓰는 채로 남김)
- 내 지도 (2026-11-26): 지난 산책 경로를 전부 그리지 않고 **고른 산책 하나만** 경로 표시(`setPath`) + 경로 전체로 확대(`fitTo`). 기록한 장소를 누르면 그 자리 확대 + 콩, 한 번 더 누르거나 › 누르면 자세히
- 친구 방 (2026-11-26 사용자 결정): `lib/screens/rooms.dart`, `lib/data/rooms.dart`, 서버 006. 동네 탭 = [친구 방 | 리더보드]
  - 들어가기: 6자리 코드 + 골목대장 친구 바로 초대(수락 필요). 한 방 최대 10명
  - 방 사람끼리만 **오늘(한국 시간 0시부터) 끝낸 산책 경로**가 자동으로 보임(서버 walks 표에서 함수로 읽음), 방마다 내 경로 숨기기. 방 지도는 안개 없음, 사람마다 색(`setTracks`)
  - 방에 내 스티커 올리기(위치·스티커·제목·메모, 사진은 아직 안 감). 나가면 내가 올린 스티커도 지움
- SNS에 공유하기 `lib/screens/share_card.dart` (2026-11-26: 기록 화면에서 가장 큰 버튼, 친구에게는 앱 안 스티커 보내기만): 기록을 스티커 카드(4:5, 1080×1350 PNG) 한 장으로 공유·앨범 저장. 사진을 눌러 앱으로 가는 링크는 사진 서버 저장·링크 공유가 생긴 뒤에. 좌표 없음, 동네 이름·메모는 켜고 끔. 저장·공유 공통 `lib/widgets/image_out.dart`
- 비밀번호 찾기 `lib/screens/forgot_password.dart`: 이메일 입력 → `/auth/v1/recover`를 직접 불러 implicit 링크로 받음 → `docs/auth/index.html`이 `#type=recovery`를 보고 아이디 표시 + 새 비밀번호 설정. redirect는 `emailConfirmedUrl`과 같은 주소(Supabase Redirect URLs에 있어야 함)
- 친구·스티커 보내기 (2026-11-19 사용자 결정): `friends.dart`, `send_sticker.dart`, `gift_receive.dart`, 서버 005
  - 친구 추가는 아이디 또는 닉네임 **정확히** 입력(카카오 가입자는 아이디가 없어서 닉네임) → 요청 → 수락
  - 보내기: 기록 한 곳의 정확한 위치·스티커·제목·메모 + 고르면 사진("사진도 같이 보내기", 사진이 있으면 처음엔 켬. 못 읽으면 몰래 빼지 않고 알림) (경로는 절대 안 감). 보낼 때 스티커가 슝 날아가는 효과. 받는 쪽은 사진 받기 실패 시 한 번 더 시도 후 알림
  - 받기: 받은 사람 지도에서 스티커가 날아와 콩 붙음(`window.stamp(id, true)`), 받은 순간부터 받은 사람 기록(`spots.from_name`, 나만 보기). 보낸 사람이 원래 기록을 지워도 남고, 받은 사람이 마음대로 지울 수 있음
  - 받기·거절하면 서버 gifts 줄과 사진을 지운다. 받은 스티커·친구 요청은 앱 켤 때·다시 열 때·1분마다 확인(`refreshInbox`)
- 내 기록 저장하면 지도에서 스티커가 도장처럼 콩 찍힘 (`window.stamp`, 폰 진동)
- 이미 밝힌 곳에 스티커 붙이기 (2026-11-19): 산책·내 지도에서 지도 빈 곳을 누르면 그 칸이 밝힌 칸(`cellOf`)일 때만 "이 자리에 붙일까요?" → `RecordScreen(at:)`. 안개 낀 곳은 안내만
  - 지도 표시(Marker) 바깥 요소에 CSS transform 애니메이션을 걸면 위치가 틀어진다 → 움직임은 안쪽 요소에만
- 겹친 스티커 (2026-11-26): 화면에서 30px 안에 모인 스티커는 크게 볼 때(줌 16 이상) 진짜 자리(흰 점) 둘레로 펼치고, 멀리서는 스티커들을 숨기고 묶인 자리 가운데에 전용 묶음 표시(작은 스티커 3개 + 개수 + 아래 꼬리, 누르면 확대). `layoutSpots`, 옮기기는 `Marker.setOffset`으로만
- 지도 테마 (3판부터 4가지, 기본 pastel) = **앱 테마**: 테마를 바꾸면 앱 전체 색·제목 글씨체도 바뀜 (`lib/theme.dart`의 `palettes`, 이름은 지도 THEMES와 같게)
  - 색은 `C.forest` 등 getter라서 **const 자리에 못 씀**. `C.white`는 카드 바탕이자 주 색 위 글자(밤 테마에선 남색). 늘 어두운 화면(사진 꾸미기)은 `Colors.white`
  - 테마를 바꾸면 `C.use` + `reassembleApplication()`으로 모든 화면 다시 그림(상태 유지). 제목 글씨체는 Jua 말고는 google_fonts로 처음 쓸 때 받음
  - 2026-11-19 사용자 의견: 테두리가 지도를 많이 가림 → 얇게, 보물 지도 탄 구멍 뺌
- 지도 테마: `cartoon_map.html`의 `THEMES` + `lib/widgets/cartoon_map.dart`의 `mapThemes` (이름 맞출 것). 폰 kv `map_theme`
  - 테마마다 색·선·무늬·글씨체(구글 글꼴, 한글 조각 미리 받음)·종이 질감·테두리·움직임이 다름. 테마를 바꾸면 지도를 새로 만들고 안개·경로·스티커·꾸미기를 다시 올림
  - 지도 스타일의 오솔길 층 이름이 'path'라서 내 산책 경로 층은 'route'(같은 이름이면 경로가 안 그려지던 버그 고침)
- 앱 아이콘 (2026-11-29 바꿈): **초록 대장 모자 쓴 참새** — Codex(GPT-6.2-Astra)가 그린 시안 2번(`~/Downloads/golmok-icons-codex/`, 보드 `docs/design/img/icons4/`). `assets/icon/icon.png` + 안드로이드 적응형 전경 `icon_foreground.png`(72%로 줄이고 가장자리 흐림, 배경 #FEF6EA). 예전 핀 참새는 `sparrow-pin-original.png`
- 그림 작업은 Codex가 잘함 (사용자 만족): `codex exec -m gpt-6.2-astra -c model_reasoning_effort='"max"' --skip-git-repo-check -s workspace-write -C <폴더> -i <참고그림> < 프롬프트파일` (프롬프트는 stdin으로, `-i`가 뒤 인자를 그림으로 먹음). 참고 그림으로 아이콘 참새를 주면 캐릭터가 유지됨
- 시작 대기 화면 `splash.dart`(main이 준비하는 동안 최소 1.4초) + 폰 기본 시작 화면 flutter_native_splash(크림 #FEF6EA만, build.yml에서 create). 온보딩(2026-11-29 다시 짬): 인사 말풍선 + 책상 위 지도 그림(`hello.webp`) → 큰 그림 3장(하나·둘·셋). **참새 말고 "지도를 꾸미는" 장면**(사용자 의견), 그림 `assets/images/onboarding/*.webp`(Codex). 대기 화면 `splash.webp`도 참새 뺌(2026-11-29 사용자 의견, 2026-11-30 Codex 세로 그림 = 책상 위 지도·열린 자물쇠, 위 35% 비움. 원본 `~/Downloads/golmok-art-codex/onboarding2/splash.png`, 예전 참새 그림은 `~/Downloads/golmok-art-codex/old/`). 참새는 앱 아이콘에만

## 남은 일

- [ ] 카카오 로그인 실기기 확인 (이메일 동의항목 켠 뒤)
- [ ] 아이디 회원가입 → 인증 → 로그인 실기기 확인, accounts 표에 아이디 들어가는지
- [ ] 사진 꾸미기·비밀번호 찾기 실기기 확인 (2026-11-18 만듦)
- [ ] 사진 서버 저장
- [ ] 006 SQL 실행 → 친구 방(만들기·코드·초대·오늘 경로·스티커 올리기) 실기기 확인 (2026-11-26 만듦)
- [ ] 005 SQL 실행 확인 → 친구 추가·스티커 보내기·받기 실기기 확인 (2026-11-19 만듦)
- [ ] 지도 테마 7가지·콩 찍기 효과 실기기 확인 (특히 iOS 글씨체 로딩, 꽃잎 움직임 배터리). 레트로는 저해상도로 그리면 글씨가 깨져서 선명하게 그리고 격자·각진 길로 바꿈
- [ ] 링크로 공유 (카드 먼저 했음, 사진 서버 저장 뒤 링크 → 웹/앱에서 기록 보기)
- [ ] 실제 앱 스크린샷으로 README 갤러리 교체
- [ ] 2판 실기기 확인: 자동 해금·축하, 동 경계 위치, 칭호·새 스티커, 사진 여러 장, 추억 앨범, 랜드마크, 알림(안드로이드 13+ 권한)
- [ ] 2판에 맞춰 디자인 시안 `docs/design/`·발표 자료 고치기 (지금은 1판 화면)
- [ ] 3판 실기기 확인 (007 SQL은 실행 확인됨): 내 땅 보기·점유율 칭호·동 장식, 밤 자동 전환, 날씨 효과, 연속 출석·방패, 리더보드·피라미드, 1등 랜드마크 세우기 (2026-12-31 만듦)
- [ ] 3판에 맞춰 발표 자료 고치기 (디자인 보드는 2026-12-31에 3판으로 고침)
- [ ] 나침반 방향 확인 실기기 테스트 (아이폰·안드로이드 각각, 실내 철골 근처는 틀릴 수 있음)
