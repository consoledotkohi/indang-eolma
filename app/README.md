# 인당얼마 앱 (Flutter)

인당얼마의 iOS · Android · Web 앱입니다. 프로젝트 소개 · 커밋 로드맵은 저장소 루트의 [README](../README.md)에 있습니다.

```bash
flutter pub get
flutter analyze     # 이슈 0건 유지
flutter test
flutter run              # 기기 · 에뮬레이터
flutter run -d chrome    # 웹
flutter build web --release
```

- Flutter 3.50 / Dart 3.14 기준. Material 3 위젯은 `package:material_ui/material_ui.dart` 에서 가져옵니다.
- 화면은 라이트 모드 고정입니다(`AppTheme.light`). 기기 다크 모드 설정을 따르지 않습니다.
- 정산 엔진은 `lib/core/` 의 순수 함수로 두고, 화면은 `lib/features/` 에 둡니다(Commit 2부터).

## 구조

```
lib/
├── core/
│   ├── engine/     정산 엔진(순수 함수)
│   ├── models/     Party · Member · Expense · SettlementResult
│   ├── storage/    PartyRepository · DraftRepository · AppPrefs — 파일/웹 저장소 · 샘플 모임
│   ├── state/      PartyController · ScanQuotaController(ChangeNotifier) · 각 Scope
│   ├── scan/       프록시 클라이언트 · EXIF 제거 · 검수 초안 · 스캔 한도(ScanQuota)
│   ├── theme/      색 · 타이포 · 테마 토큰
│   ├── utils/      금액 포맷터 · 차수/참여자 헬퍼 · 기준 환율표 · 정산 문구
│   └── widgets/    카드 · 배지 · 참여자 칩
├── platform/       앱 시작 묶음(저장소 · 설정) — 모바일 파일 / 웹 localStorage
├── features/
│   ├── onboarding/ ⑥ 최초 실행 가이드 · 진입 게이트
│   ├── home/       ① 홈 · 새 모임 바텀시트
│   ├── ledger/     ② 모임 상세 · 지출 추가
│   ├── settlement/ ④ 정산 결과(환율 3모드 · 절사 · 최소 송금)
│   └── share_card/ ⑤ 영수증 카드 · PNG 캡처 · 계좌 편집
└── main.dart
```

- 상태 관리는 Flutter 내장 `ChangeNotifier` + `InheritedNotifier`(`PartyScope`)로 둔다. Commit 3에서 화면이 읽는 상태는 “모임 목록”과 “모임 1건의 JSON 저장” 둘뿐이라 Riverpod 같은 외부 의존성을 더하지 않았다. 화면보다 상태가 복잡해지면(환율 캐시·스트림) 그때 올린다.
- 저장은 모바일에서 `dart:io` + JSON 파일(`path_provider`의 앱 Documents 폴더), 웹에서 `localStorage`. 정산 기록은 기기 밖으로 나가지 않는다. 모바일 저장은 임시 파일에 쓴 뒤 rename해서 중간에 앱이 죽어도 파일이 잘리지 않는다.
- `dart:io`를 직접 쓰는 파일은 조건부 import로 모바일 · 웹 두 벌을 둔다(`*_io.dart` / `*_web.dart`). 화면 코드는 `party_repository.dart` 같은 입구 파일만 import하고, 어느 구현이 컴파일될지는 빌드 타겟이 정한다.
- 폰트는 Pretendard OTF 5종을 `assets/fonts/`에 번들한다(SIL OFL 1.1, `assets/fonts/README.md`).

## ④ · ⑤ 구현 메모 (Commit 4)

- **정산 결과(④)** — 외화 지출은 지출마다 `결제일 환율 | 정산일 환율 | 직접 입력`을 고른다. 바꾸면 `PartyController`가 바로 저장하고 엔진이 다시 계산해 홈 카드 · 정산 화면 · 영수증이 같은 값을 쓴다. 결제일·정산일로 되돌릴 때 남아 있던 카드 청구액은 “지울까요?”를 한 번 물은 뒤 지운다(청구액이 남아 있으면 세그먼트가 거짓말을 하게 된다).
- **정산일 환율**은 서버 없이 도는 앱이라 `core/utils/exchange_rates.dart`의 기준 환율표(고시일 `2026.12.15` 상수)를 쓴다. 환율로 계산한 금액에는 언제나 `추정` 앰버 배지와 주의 문구가 붙고, 카드 청구액을 넣으면 `확정` 으로 바뀌며 문구가 사라진다. 네트워크 환율 API를 붙일 때는 이 파일의 표만 교체하면 된다.
- **공유 미리보기(⑤)** — 영수증 카드를 `RepaintBoundary`로 감싸 `captureBoundaryPng()`(pixelRatio 3)로 PNG 바이트를 굽고, `Documents/indang_eolma/정산영수증-<모임>-<날짜>.png`로 저장한다. 정산 문구는 `SettlementText.receipt()`가 만들고 `정산 문구 복사`가 클립보드로 넣는다. `image_gallery_saver`·`share_plus`·카카오 SDK는 아직 붙이지 않았다(플러그인 없이도 테스트로 검증되는 경로를 먼저 만들고, 출시 전에 플랫폼 공유 훅만 끼운다).
- **총무 계좌**는 영수증 아래 줄을 눌러 바텀시트에서 고친다. 계좌번호는 기기 밖으로 나가지 않고 영수증 · 복사 문구에만 쓴다.

## ⑥ 온보딩 · 웹 타겟 구현 메모 (Commit 8)

- **최초 실행 가이드(⑥)** — `features/onboarding/onboarding_screen.dart`가 3장 스와이프 온보딩(차수별 인원 → 메모 복붙·영수증 검수 → 해외 환율·카톡 공유)을 그린다. `OnboardingGate`가 `AppPrefs.onboardingCompleted`를 보고 첫 화면을 정하고, `건너뛰기`·`인당얼마 시작하기` 모두 완료로 저장한다. 홈 우측 상단 ⚙ 시트의 `사용 가이드 다시 보기`는 완료 여부와 상관없이 같은 화면을 라우트로 띄운다.
- **가벼운 설정 저장소** — `core/storage/app_prefs.dart`. 모바일은 `Documents/indang_eolma/settings.json`(임시 파일 → rename), 웹은 `localStorage`의 `indang_eolma.settings`. 설정은 JSON 한 벌이라 키만 늘리면 되고, 읽기·쓰기 실패는 앱을 막지 않는다(다음 실행에 가이드가 한 번 더 뜰 뿐).
- **플랫폼 분기** — `party_repository` · `draft_repository` · `app_prefs` · `receipt_storage` · `receipt_proxy_client` · `main`이 `dart:io`를 직접 쓰던 부분을 `*_io.dart` / `*_web.dart`로 나누고, 입구 파일이 `if (dart.library.js_interop)` 조건부 import·export로 한쪽만 컴파일한다. 목록·초안을 다루는 규칙은 `*_base.dart` 한 곳에만 둬서 두 플랫폼이 같은 JSON 포맷·같은 저장 실패 처리를 쓴다.
- **웹에서 달라지는 것** — 저장은 `localStorage`, 영수증 PNG는 `<a download>` + `Blob`으로 브라우저 다운로드(`receipt_storage_web.dart`), 프록시 호출은 `fetch`(`receipt_transport_web.dart`). 영수증 전송 실패는 플랫폼마다 예외 타입이 달라 `ReceiptNetworkException`으로 감싸고 안내 문구는 클라이언트가 고른다.
- **웹 타겟** — `app/web/`은 `flutter create --platforms=web .`로 만들고 `index.html`·`manifest.json`의 제목/설명을 `인당얼마 - 총무 모임 정산·더치페이`로 맞췄다. `flutter build web --release`로 빌드한다.

## ⑩ 영수증 스캔 1일 10회 (Commit 10)

- **모델**: 프록시 기본 모델은 `gemini-3.5-flash-lite`(뉴질랜드·일본 영수증 100% 인식, 실측 약 2초)다. Gemini가 429·5xx로 실패하면 워커가 `gemini-3.1-flash-lite` → `gemini-3.8-flash` 순으로 폴백 재시도하고, 앱의 프록시 타임아웃은 35초다(재시도 시간 포함).
- **한도는 서버에** — 워커가 `/scan` 성공·한도 초과(429) 응답에 `rateLimit: { limit, remaining, resetSeconds }`를 담고, 같은 값을 `x-ratelimit-limit` · `x-ratelimit-remaining` · `x-ratelimit-reset` 헤더로도 내려준다. 웹 빌드가 헤더를 읽을 수 있게 CORS `access-control-expose-headers`에 넣었다. 본문과 헤더에 같은 값을 넣은 이유는, 웹은 `fetch` 응답 본문을 쓰고 네이티브는 본문·헤더 둘 다 볼 수 있어서다.
- **앱의 배지** — `core/scan/scan_quota.dart`가 한도·남은 횟수·문구를 들고, `ScanQuotaController`(ChangeNotifier)가 `ScanQuotaScope`로 화면에 내려간다. 지출 추가 시트의 영수증 스캔 카드에 `오늘 9/10회 남음` 배지, 검수 화면 미리보기 아래에 `오늘 남은 스캔 9/10회` 한 줄을 두었다. 한도를 다 쓰면 배지가 `오늘 한도 소진 · 내일 초기화`로 바뀌고 스캔 버튼이 잠긴다.
- **세는 자리** — 프록시 주소가 있는 빌드에서는 응답의 `rateLimit`이 기준이다(서버가 센 값). 데모·오프라인처럼 호출이 없는 경우에는 앱이 로컬에서 한 번씩 세고, 응답이 오면 그 값으로 덮어쓴다. 오늘 쓴 횟수는 `settings.json`의 `scanQuota`에 날짜와 함께 남기므로 자정이 지나면 0회로 돌아간다.
- **샘플 영수증도 1회** — 프록시 주소가 없는 데모에서 샘플 영수증으로 검수 화면을 열어도 1회로 센다. 배지·잠금이 실제로 동작하는 것을 시안 그대로 확인할 수 있게 하려는 것이고, 서버 호출은 없다.

## ⑭ 앱인토스(토스 미니앱) 래퍼 · 배너 광고 (PLATFORM=toss)

- **빌드 플래그 하나로 분기** — `platform/app_platform.dart`의 `AppPlatform`이 `--dart-define=PLATFORM=toss|web|app`(기본 `default`)을 읽는다. `PLATFORM=toss`일 때만 배너 슬롯·토스 공유·토스 저장·토스 클립보드가 켜지고, 일반 웹 데모(gh-pages)·모바일 앱 빌드는 기존 그대로다. `IndangEolmaApp(platform:, tossBridge:)`로 테스트가 플랫폼과 가짜 브리지를 주입한다.
- **JS 브리지 어댑터** — `core/toss/toss_bridge.dart`(계약) + `toss_bridge_web.dart`(`window.IndangTossBridge`를 `dart:js_interop`로 호출) + `toss_bridge_stub.dart`(비웹 스텁). JS 원본과 `.ait` 빌드는 `../toss/`에 있다. `TossBridgeScope`가 앱의 브리지 하나를 화면 트리에 내려 배너·공유·클립보드가 같이 쓴다.
- **배너 슬롯** — `core/toss/toss_banner_controller.dart`가 `TossBannerStatus(hidden|loading|visible)`를 들고, `core/toss/toss_banner_frame.dart`가 `MaterialApp.builder`에서 안쪽 앱을 아래 자리(**88px + `MediaQuery.viewPadding.bottom`**)만큼 `Column`으로 줄인다. 아래 안전영역은 배너가 차지하므로 안쪽 앱의 bottom `SafeArea` 여백은 0으로 넘긴다. 실제 배너는 JS가 화면 맨 아래(`position: fixed; bottom: 0`)에 만든 DOM 컨테이너(`#indang-toss-banner-shell`)가 이 자리 위에 덮고, 컨테이너의 아래 여백도 Flutter가 넘긴 px로 맞춘다.
- **광고 실패 처리** — `onNoFill`·`onAdFailedToRender`·초기화 실패·미지원(토스 앱 5.241.0 미만 포함)이면 컨트롤러가 `hidden`으로 바뀌어 슬롯이 접히고 FAB·하단 버튼이 원래 자리로 돌아온다. 광고 그룹 ID는 `--dart-define=TOSS_AD_GROUP_ID`(기본 `ait-ad-test-banner-id` — 공식 테스트용 리스트형 배너 ID).
- **토스 WebView에서 바뀌는 길**: `TossSettlementSharer`가 카카오 SDK 대신 `Share.sendMessage`를 쓰고, `receipt_storage_web.dart`는 토스 빌드에서 `File.saveBase64`로 PNG를 저장하며, `core/platform/app_clipboard.dart`는 토스 SDK 클립보드(권한 흐름)를 먼저 타고 기본 클립보드로 폴백한다. 영수증 사진은 `TossReceiptImagePicker`가 토스 SDK `openCamera`·`fetchAlbumPhotos`(`base64: true, maxWidth: 1600`)로 받고, SDK를 못 쓰는 환경에서는 기존 `image_picker`로 물러난다.
