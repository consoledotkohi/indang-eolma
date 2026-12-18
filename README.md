# 인당얼마 · IndangEolma

**차수별 인원부터 해외 환율까지, 헷갈리지 않는 정산** — by **0.12px**

![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-%5E3.14.3-0175C2?logo=dart&logoColor=white)
![Cloudflare Workers](https://img.shields.io/badge/Cloudflare%20Workers-TypeScript-F38020?logo=cloudflare&logoColor=white)
![Gemini](https://img.shields.io/badge/Gemini-Flash--Lite-8E75B2?logo=googlegemini&logoColor=white)
![Platforms](https://img.shields.io/badge/iOS%2015%2B%20%C2%B7%20Android%208.0%2B%20%C2%B7%20Web-lightgrey)

모임에서 한 사람(총무)이 몰아서 결제한 돈을 차수별 참석 인원, 영수증 품목, 해외 결제 환율까지 반영해 원 단위로 나누고, 정산 결과를 이미지 한 장으로 공유하는 모임 정산 앱입니다.

- 총무는 손해 보지 않고, 합계는 언제나 **0원**입니다.
- 2차에 빠진 사람은 2차 부담에서 자동으로 빠지고, 3차에 다시 참석하면 다시 포함됩니다.
- 해외에서 쓴 돈은 **결제일 환율 · 정산일 환율 · 직접 입력** 중 하나로 환산하고, 카드 청구액이 확인되면 그 금액으로 덮어써 환차손을 없앱니다.

## 데모

웹 빌드로 바로 실행해 볼 수 있습니다 — **https://consoledotkohi.github.io/indang-eolma/**

영수증 AI 스캔은 프록시 서버 주소를 주입한 빌드에서만 동작하고, 데모에서는 시안용 샘플 영수증으로 검수 화면이 열립니다.

## 주요 기능

| # | 기능 | 내용 |
|---|---|---|
| 1 | 차수별 · 품목별 정산 | 한 영수증 안에서도 품목마다 부담할 사람을 지정하고, 차수별 참석 인원만큼만 나눠 계산 |
| 2 | 통합 원장 | 걷은 공금과 총무 선결제를 하나의 원장으로 합쳐 순액만 남기고, 최소 횟수의 송금으로 정리 |
| 3 | 해외 결제 환율 3모드 | 결제일 환율 · 정산일 환율 · 직접 입력(카드 청구액) 중 지출마다 선택 |
| 4 | 메모 일괄 입력 | 카톡·메모장에 적어 둔 지출을 붙여 넣으면 한 줄이 지출 1건으로 파싱 |
| 5 | 영수증 AI 스캔 | 영수증 사진에서 품목·금액을 읽어 초안을 만들고, 저장 전 2단계로 검수 |
| 6 | 정산 영수증 이미지 | 정산 결과를 PNG로 만들어 카카오톡에 그대로 붙여넣기 |
| 7 | 작성 중 자동 저장 | 입력하던 지출·영수증 검수를 임시 저장하고, 다시 열면 복구 배너로 이어서 작성 |
| 8 | 첫 실행 가이드 | 3장 온보딩으로 사용 흐름을 안내하고, 설정에서 다시 볼 수 있음 |

### 1 · 2. 정산 모델

정산 엔진은 화면·저장소와 분리된 순수 함수(`app/lib/core/engine/settlement_engine.dart`)이며, 모든 입력에서 아래 두 가지를 보장합니다.

```
Paidᵢ − Spendᵢ = Netᵢ        Σ Netᵢ = 0

Net > 0  →  받을 돈
Net < 0  →  보낼 돈
```

- **Spend** — 지출마다 환율 방식을 적용해 원화로 환산하고, 품목별 지출이면 품목 금액 비율로, 아니면 참석 인원 수로 나눠 합산합니다.
- **Paid** — 걷은 공금과 개인 카드 선결제를 모두 반영합니다(총무뿐 아니라 다른 멤버의 선결제도 포함).
- **총무 잔여 현금 보정** — 걷은 공금이 남으면 그 현금은 총무가 들고 있으므로 총무의 `Paid`에서 차감하고, 공금이 모자라면 부족분을 총무가 대납한 것으로 계산합니다.
- **최소 송금** — 순액이 남은 사람과 낼 사람을 매칭해 송금 횟수를 최소화합니다.
- 나누어떨어지지 않는 잔여 원은 최대 잔여법으로 1원씩 배분하고, 절사 단위(1 · 10 · 100원)를 고르면 그 차액은 총무가 흡수해 합계 0원을 유지합니다.

### 3. 해외 결제 환율

| 모드 | 쓰는 순간 |
|---|---|
| **결제일 환율** | 여행 중에 바로 기록하고 그대로 정산할 때 |
| **정산일 환율** | 귀국 후 한 번에 정산할 때 — 앱에 내장된 고시 환율표를 사용 |
| **직접 입력** | 환율을 직접 넣거나, 카드 원화 청구액으로 금액을 확정할 때 |

환율표로 계산한 금액에는 항상 `추정` 배지와 주의 문구가 붙고, 카드 청구액을 입력하면 `확정`으로 바뀝니다. 지원 통화는 원화를 기준으로 CNY · JPY · TWD · USD이며, 통화 코드는 확장 가능한 문자열(ISO-4217)로 다룹니다.

### 4. 메모 일괄 입력

한 줄이 지출 1건입니다. 카드 승인 문자나 카톡 메모를 그대로 붙여넣으면 제목·금액·통화를 뽑아 미리보기로 보여 주고, 사람이 확인한 뒤 한 번에 저장합니다.

```
- 1차 훠궈 58,000원
2차 카페 12.50 USD
[신한카드] 12/15 19:32 45,000원 일시불 스타벅스
```

불릿과 차수 접두사(`1차`, `2차:`)를 인식하고, 날짜·시간·수량으로 보이는 숫자는 금액으로 읽지 않습니다. 금액을 찾지 못한 줄과 합계 줄은 버리지 않고 `확인할 줄`로 따로 안내합니다.

### 5. 영수증 AI 스캔

영수증 사진 → 프록시(Cloudflare Workers) → Gemini Flash-Lite 순서로 품목·수량·단가·통화·합계를 읽어 옵니다.

- 사진은 **기기에서 EXIF(촬영 위치·기기 정보)를 제거한 뒤** 전송합니다.
- 프록시는 **무저장**입니다. 사진과 응답은 요청 처리 중 메모리에만 있고 로그·DB·캐시에 남기지 않습니다.
- Gemini API 키는 앱에 넣지 않고 워커 비밀값(`wrangler secret`)으로만 보관합니다.
- IP당 하루 10회(기본값) 요청 제한, 본문 5MB 상한, 선택적 앱 토큰(`x-app-token`)을 지원합니다.
- 앱은 오늘 남은 스캔 횟수를 지출 추가 시트와 영수증 확인 화면에 `오늘 9/10회 남음` 꼴로 보여 주고, 다 쓰면 다음 날 초기화될 때까지 스캔을 막습니다.
- 인식 결과는 바로 저장하지 않고 **영수증 확인(1단계) → 저장 전 확정 시트(2단계)** 두 단계를 거칩니다.

### 6. 정산 영수증 이미지

정산 카드를 `RepaintBoundary`로 캡처해 PNG로 만들고, 계좌번호와 정산 문구를 함께 담습니다. 모바일은 앱 폴더에 PNG로 저장하고, 웹은 브라우저 다운로드로 내려받습니다. 계좌번호는 기기 밖으로 나가지 않습니다.

> 네이티브 공유 시트와 카카오 SDK 연동은 아직 붙이지 않았습니다. 지금은 PNG 저장과 정산 문구 복사로 공유합니다.

### 7 · 8. 작성 중 자동 저장과 첫 실행 가이드

- 지출 입력과 영수증 검수는 입력이 멈춘 순간과 화면을 닫는 순간에 임시 저장되고, 같은 모임을 다시 열면 복구 배너로 이어서 작성할 수 있습니다. 저장을 마치면 초안은 지워집니다.
- 첫 실행 시 3장 온보딩(차수별 인원 → 메모 복붙·영수증 검수 → 해외 환율·카톡 공유)이 뜨고, 홈 설정의 `사용 가이드 다시 보기`로 언제든 다시 볼 수 있습니다.

## 기술 스택

| 영역 | 선택 |
|---|---|
| 앱 | Flutter 3.50 / Dart ^3.14.3, Material 3 위젯(`material_ui`), `flutter_svg`, `path_provider` |
| 상태 관리 | Flutter 내장 `ChangeNotifier` + `InheritedNotifier` — 외부 상태 관리 패키지 없이 목록·저장 상태만 다룸 |
| 로컬 저장 | 모바일은 앱 Documents 폴더의 JSON 파일(`parties.json` · `drafts.json` · `settings.json`), 웹은 `localStorage`. 임시 파일에 쓴 뒤 rename해서 앱이 중간에 종료돼도 파일이 잘리지 않음 |
| 플랫폼 분기 | `dart:io`를 쓰는 파일은 `*_io.dart` / `*_web.dart` 두 벌로 두고 조건부 import로 선택. 저장 규칙은 `*_base.dart` 한 곳에 공유. 토스 미니앱 빌드는 브랜치 없이 `--dart-define=PLATFORM=toss`로만 갈림 |
| 정산 · 환율 | 순수 Dart 함수(엔진) + 내장 고시 환율표. 네트워크 없이 동작 |
| 영수증 AI | Google Gemini Flash-Lite (Vision) |
| 프록시 | Cloudflare Workers + TypeScript, Wrangler 3, Node 22.6+ (테스트) |
| 이미지 | `RepaintBoundary` 캡처 → PNG (모바일 파일 저장 / 웹 Blob 다운로드 / 토스 WebView는 `File.saveBase64`) |
| 디자인 | Pretendard 5종 번들, 라이트 테마 토큰 기반 디자인 시스템, 숫자는 전부 `tabular-nums` |
| 지원 환경 | iOS 15+, Android 8.0+(minSdk 26), Web, 앱인토스 WebView(`.ait` · `PLATFORM=toss`) |

## 저장소 구조

```
indang-eolma/
├── app/                       # Flutter 앱 (iOS · Android · Web)
│   ├── lib/
│   │   ├── core/
│   │   │   ├── engine/        # 정산 엔진 (순수 함수)
│   │   │   ├── models/        # 모임 · 멤버 · 지출 · 품목 · 통화 · 정산 결과
│   │   │   ├── scan/          # EXIF 제거 · 프록시 클라이언트 · 메모 일괄 파서
│   │   │   ├── storage/       # 모임 · 초안 · 설정 저장소 (모바일 파일 / 웹 localStorage)
│   │   │   ├── state/         # PartyController · PartyScope
│   │   │   ├── toss/          # 토스 WebView 브리지 — 배너 슬롯 · Controller · Frame
│   │   │   ├── platform/      # 클립보드 래퍼(토스 SDK → 기본 클립보드 폴백)
│   │   │   ├── theme/         # 색 · 타이포 · 테마 토큰
│   │   │   ├── utils/         # 금액 포맷 · 환율표 · 정산 문구
│   │   │   └── widgets/       # 카드 · 배지 · 참여자 칩 · 복구 배너
│   │   ├── features/
│   │   │   ├── onboarding/    # 첫 실행 가이드
│   │   │   ├── home/          # 모임 목록 · 새 모임
│   │   │   ├── ledger/        # 모임 상세 · 지출 추가
│   │   │   ├── memo_import/   # 메모 일괄 입력
│   │   │   ├── scan_review/   # 영수증 검수
│   │   │   ├── settlement/    # 정산 결과 · 환율 · 절사
│   │   │   └── share_card/    # 정산 영수증 · PNG 저장
│   │   ├── platform/          # 앱 시작 묶음 (플랫폼별 저장소 선택) · AppPlatform(PLATFORM)
│   │   └── main.dart
│   ├── assets/                # 아이콘 SVG · Pretendard 폰트
│   ├── test/                  # 정산 엔진 단위 테스트 · 위젯 테스트
│   └── pubspec.yaml
├── toss/                      # 앱인토스(.ait) WebView 래퍼 — SDK 3.x 설정 · JS 브리지 · 빌드 스크립트
│   ├── apps-in-toss.config.ts # appName · webView · navigationBar · permissions · webBundleDir
│   ├── src/bridge.ts          # Ads(배너) · File · Share · Clipboard → window.IndangTossBridge
│   ├── scripts/               # build-bridge / build-web (flutter build web + dist 조립)
│   └── README.md              # 토스 빌드·미리보기·플랫폼 분기 정리
├── proxy/                     # Cloudflare Workers — 영수증 파싱 프록시
│   ├── src/index.ts           # 라우팅 · 토큰 · 크기 제한 · 한도 · Gemini 호출
│   ├── src/receipt.ts         # 응답 정규화 · 프롬프트 (순수 함수)
│   ├── src/rate_limit.ts      # 하루 한도 (KV / 메모리) · IP 해시
│   ├── test/                  # node --test (외부 네트워크 없음)
│   └── wrangler.toml
└── docs/
    └── indang-eolma-wireframe-spec.pdf   # 기획서 (와이어프레임 · 정산 로직)
```

프록시의 API와 배포 방법은 [`proxy/README.md`](proxy/README.md)에 따로 정리되어 있습니다.

## 시작하기

### 요구 사항

- Flutter 3.50 / Dart 3.14.3 이상
- 프록시를 만질 때만 Node.js 22.6 이상
- 토스 미니앱(`toss/`)을 빌드할 때만 Node.js 22 이상 (`@apps-in-toss/web-framework` 3.13)

### 앱

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run                # 기기 · 에뮬레이터
flutter run -d chrome      # 웹
flutter build web --release
```

### 앱인토스(토스 미니앱 · `.ait`) 빌드

브랜치는 나누지 않고 빌드 플래그(`--dart-define=PLATFORM=toss`)로만 갈립니다. `toss/`가 Flutter 웹 빌드를 감싸 `@apps-in-toss/web-framework` SDK를 붙이고 `.ait` 번들을 만듭니다.

```bash
cd toss
npm install
npm run build      # flutter build web(PLATFORM=toss) + dist 조립 + ait build → indang-eolma.ait
```

- 배너 광고 그룹 ID는 `TOSS_AD_GROUP_ID` 환경 변수로 주입합니다(발급 전에는 공식 테스트 ID `ait-ad-test-banner-id`).
- 앱 이름은 `AIT_APP_NAME`(콘솔 등록 이름과 같아야 함). 기본값 `indang-eolma`.
- `PLATFORM=toss` 빌드에서는 화면 아래 **88px + 아래 안전영역**에만 배너 슬롯이 생기고(광고가 못 붙으면 자동으로 접힘), 공유는 토스 공유 시트·이미지 저장은 `File.saveBase64`·클립보드는 토스 SDK 권한 흐름을 탑니다. 영수증 사진은 `openCamera`·`fetchAlbumPhotos`(`base64: true, maxWidth: 1600`)로 받고, SDK를 못 쓰는 환경에서는 `image_picker`로 물러납니다. 일반 웹·모바일 앱 빌드는 달라지는 것이 없습니다.
- 토스 앱 없이 레이아웃만 보려면 `toss/dist`를 정적 서버로 열고 `?aitPreview=1`을 붙입니다(자리표시).
- 설정은 SDK 3.x 기준 `apps-in-toss.config.ts`(예전 `granite.config.ts`), 배너 API는 `Ads.initializeBanner`·`Ads.attachBanner`(예전 `TossAds.attachBanner`)를 씁니다.

자세한 내용은 [`toss/README.md`](toss/README.md)에 있습니다.

### 프록시

```bash
cd proxy
npm install
cp .dev.vars.example .dev.vars   # GEMINI_API_KEY 채우기 (선택: APP_TOKEN)
npm run dev                      # http://localhost:8787/health
npm run check                    # 타입 검사 + 테스트
npm run deploy                   # wrangler deploy
```

배포할 때는 `wrangler secret put GEMINI_API_KEY`로 키를 넣고, `wrangler.toml`의 `[vars]`에는 키를 적지 않습니다.

### 앱과 프록시 연결

빌드할 때 프록시 주소를 넘깁니다. 주소가 없으면 영수증 검수 화면은 샘플 영수증으로 뜹니다.

```bash
flutter run --dart-define=RECEIPT_PROXY_URL=https://<worker>.workers.dev
```

앱 토큰을 함께 쓰려면 워커에 `APP_TOKEN`을 넣고 앱을 `--dart-define=RECEIPT_APP_TOKEN=...`로 빌드합니다.

## 테스트

| 대상 | 명령 | 내용 |
|---|---|---|
| 앱 | `cd app && flutter analyze && flutter test` | 정산 엔진(환율 3모드 · 절사 · 최소 송금 · 잔여 원 배분) 단위 테스트와 화면 위젯 테스트 21개 파일 (260개, 토스 배너·공유·클립보드·사진 25개 포함) |
| 토스 래퍼 | `cd toss && npm run typecheck` | JS 브리지 타입 검사 (`.ait` 빌드는 `npm run build`: 토스 앱에서의 광고 노출은 콘솔 등록 후 확인) |
| 프록시 | `cd proxy && npm run check` | 응답 정규화 · 프롬프트 · 한도 · 라우팅 · 폴백 재시도 · Gemini 실패 분류 테스트 54개 (외부 네트워크 없이 실행) |

## 데이터 처리

- 모임·지출·계좌 정보는 기기 안에만 저장되고 서버로 보내지 않습니다.
- 영수증 사진은 EXIF를 제거한 뒤 프록시로 전송되며, 프록시와 Gemini 호출이 끝나면 보관하지 않습니다.
- 프록시가 저장하는 값은 하루 요청 한도를 세기 위한 `날짜:IP해시 → 횟수` 카운터뿐입니다.

## 문서

- 기획서 — [`docs/indang-eolma-wireframe-spec.pdf`](docs/indang-eolma-wireframe-spec.pdf)
- 프록시 API — [`proxy/README.md`](proxy/README.md)
- 앱인토스(토스 미니앱) 빌드 — [`toss/README.md`](toss/README.md)

## 라이선스

Copyright © 0.12px. 저장소에 별도 라이선스 파일은 아직 없습니다.

번들 폰트 Pretendard는 **SIL Open Font License 1.1**로 배포되며, 저작권은 길형진(Kil Hyung-jin)에게 있습니다. 자세한 내용은 [`app/assets/fonts/README.md`](app/assets/fonts/README.md)를 참고하세요.
