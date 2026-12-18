# 인당얼마 · 앱인토스(.ait) WebView 래퍼

Flutter 웹 빌드(`--dart-define=PLATFORM=toss`)를 앱인토스 WebView 미니앱 번들(`.ait`)로 묶고,
`@apps-in-toss/web-framework` SDK를 `window.IndangTossBridge` 하나로 감싸 Flutter 쪽에 넘기는 영역입니다.
브랜치는 나누지 않고 `main` 하나에서 빌드 플래그로만 갈립니다.

## 구성

| 경로 | 역할 |
|---|---|
| `apps-in-toss.config.ts` | 앱인토스 설정 (SDK 3.x). `appName`·WebView 옵션·토스 내비게이션 바·권한(`clipboard` read/write, `camera` access, `photos` read)·`webBundleDir: 'dist'` |
| `src/bridge.ts` | JS 브리지 원본: `Ads.initializeBanner`/`Ads.attachBanner`(배너), `File.saveBase64`(이미지 저장), `Share.sendMessage`(공유), `Clipboard.setText`/`getText`(클립보드), `openCamera`/`fetchAlbumPhotos`(카메라·앨범) |
| `scripts/bundle-bridge.mjs` | `src/bridge.ts` → `.generated/toss_bridge.js` (esbuild IIFE, 약 68KB) |
| `scripts/build-web.mjs` | 브리지 번들 → `flutter build web --release --dart-define=PLATFORM=toss …` → `dist/` 조립 + `index.html`에 `toss_bridge.js` 태그 삽입 |
| `package.json` | `npm run build` = `build:web` 후 `ait build` → `<appName>.ait` |

`dist/`·`.generated/`·`node_modules/`·`*.ait`는 빌드 산출물이라 git에 들어가지 않습니다.

## 빌드

```bash
cd toss
npm install                 # Node 22 이상 (ait-format은 Node 24+ 권장 경고만 냄)
npm run build               # dist/ 조립 + indang-eolma.ait 생성
```

환경 변수로 값을 주입합니다(모두 선택, 없으면 아래 기본값).

| 변수 | 기본값 | 설명 |
|---|---|---|
| `TOSS_AD_GROUP_ID` | `ait-ad-test-banner-id` | 배너 광고 그룹 ID. 콘솔 발급 전에는 앱인토스 공식 **테스트용 리스트형 배너 ID**를 `--dart-define=TOSS_AD_GROUP_ID`로 넘깁니다 |
| `AIT_APP_NAME` | `indang-eolma` | `apps-in-toss.config.ts`의 `appName`. 앱인토스 콘솔에 등록한 이름과 같아야 합니다 |
| `RECEIPT_PROXY_URL` / `RECEIPT_APP_TOKEN` | 없음 | 영수증 AI 스캔 프록시(Workers) 주소·앱 토큰 |
| `FLUTTER_BIN` | `flutter` | flutter 실행 파일 경로 |

부분 실행:

```bash
npm run build:bridge   # .generated/toss_bridge.js만 다시 묶기
npm run build:web      # flutter build web(PLATFORM=toss) + dist/ 조립
npm run build:ait      # 이미 만든 dist/를 indang-eolma.ait로 묶기
npm run typecheck      # tsc --noEmit
cd ../app && flutter analyze && flutter test
```

`npm run build` 한 번이면 `flutter build web --release --dart-define=PLATFORM=toss --dart-define=TOSS_AD_GROUP_ID=…`
(원하면 `--dart-define=RECEIPT_PROXY_URL=…`)과 `ait build`가 차례로 실행됩니다.

## 로컬에서 확인하기

- **일반 모드**(`PLATFORM` 없음): 지금까지처럼 `flutter build web --release` → gh-pages 데모 / 로컬 브라우저. 광고 영역·토스 브리지가 전혀 없습니다.
- **토스 모드 레이아웃 미리보기**(토스 앱 없이): `dist/`를 정적 서버로 열고 `?aitPreview=1`을 붙입니다.

  ```bash
  cd toss/dist && python3 -m http.server 8000
  # http://localhost:8000/?aitPreview=1
  ```

  SDK를 못 쓰는 브라우저라도 배너가 들어갈 자리(88px + 안전영역)만 자리표시로 그려 레이아웃(FAB·하단 버튼이 겹치지 않는지)을 확인할 수 있습니다. **자리표시이며 실제 광고가 아닙니다.**
- **실제 토스 앱에서**: `indang-eolma.ait`를 앱인토스 콘솔에 올리고 QR(테스트 스킴 `intoss-private://…`)로 엽니다.
  - 토스 앱 **5.241.0 이상**에서만 배너 광고 API가 동작합니다(그 미만은 버전을 감지해 자리를 접음).
  - 실제 광고를 보려면 `TOSS_AD_GROUP_ID`에 콘솔에서 발급받은 광고 그룹 ID를 넣고 다시 빌드합니다.

## 토스 WebView에서 달라지는 것(플랫폼 분기)

`--dart-define=PLATFORM=toss` 빌드에서만 켜집니다(`AppPlatform.toss`). 일반 웹·모바일 앱 빌드는 기존 경로 그대로입니다.

| 기능 | 일반 빌드 | 토스 빌드 (`PLATFORM=toss`) | 이유 |
|---|---|---|---|
| 하단 배너 광고 | 없음 | `TossBannerFrame`이 화면 아래 **88px + 아래쪽 안전영역**만큼 자리를 잡고, JS가 만든 DOM 컨테이너(`#indang-toss-banner-shell`, `position: fixed; bottom: 0`)가 그 위를 덮음 | `Ads.attachBanner`는 DOM 요소에 붙는 SDK. Flutter 캔버스 위에 겹치므로 Flutter는 자리만 비워 두고 안쪽 앱을 `Column`으로 줄여 FAB·스낵바·하단 버튼이 배너 위에서 끝나게 한다 |
| 배너 실패·재고 없음(`onNoFill`·`onAdFailedToRender`·초기화 실패) | — | 즉시 자리를 접어 빈 공간을 남기지 않음 | 앱인토스 광고 가이드("표시할 수 없으면 영역을 숨겨 주세요") |
| 배너 문구·형태 | — | `theme: 'light'`, `tone: 'blackAndWhite'`, `variant: 'expanded'` | 앱이 라이트 모드 고정이라 배너도 밝게 |
| 카카오톡 공유 | 카카오 SDK(`ShareClient.shareDefault`) | `Share.sendMessage`(토스 네이티브 공유 시트) + 버튼/배지/fallback 문구를 `공유하기`·`토스 공유`로 바꿈. 카카오 SDK는 초기화하지 않음 | 앱인토스 WebView는 카카오톡 공유 SDK를 지원하지 않음(토스 딥링크·공유 시트만 제공) |
| 이미지 저장(PNG) | 브라우저 Blob 다운로드(`<a download>`) / 모바일 파일 | `File.saveBase64`로 기기에 저장, SDK를 못 쓰는 미리보기 브라우저만 기존 다운로드로 폴백 | 토스 WebView(iOS)는 `blob:` 다운로드가 막힘(`Error opening URL: blob:…`) |
| 정산 문구·계좌 복사 / 메모 붙여넣기 | Flutter 기본 클립보드 | `Clipboard.setText`·`getText`(토스 권한 동의 흐름) 먼저, 거부·실패 시 기본 클립보드로 폴백. `clipboard` read/write 권한을 설정에 선언 | 토스 SDK가 권한 동의 모달을 띄움. Web API 허용 범위이지만 SDK 권한 흐름을 우선함 |
| 영수증 사진 | 카메라·앨범 플러그인 / 웹 `<input type=file>` | 토스 SDK `openCamera`·`fetchAlbumPhotos`에 `base64: true, maxWidth: 1600`으로 요청해 `data:` URI를 풀고(공백·줄바꿈 제거) 캔버스로 최대 변 1600px·품질 0.88 JPEG로 다시 인코딩해 `PickedReceiptImage`로 넘김(`TossReceiptImagePicker`). 사진 로드·변환이 안 되면 원본 그대로, SDK를 못 쓰면 기존 `image_picker`로 폴백 | 토스 앱 안에서는 HEIC·대용량 원본 대신 JPEG로 정리된 사진을 받고 권한 동의 모달도 SDK 흐름을 타게 함. `camera` access·`photos` read 권한을 설정에 선언 |
| 내비게이션 바·안전영역 | 앱 자체 상단 바 | 토스 내비게이션 바는 WebView 바깥에 자동 표시(`withBackButton: false`, `withTitle: true`, `theme: 'light'`). 앱마다 자체 뒤로가기·상단 바가 있어 토스 뒤로가기와 겹치지 않게 함. 하단 안전영역은 `MediaQuery.viewPadding.bottom`(px)을 JS에 넘겨 DOM 배너 컨테이너의 아래 여백과 정확히 맞추고, 안쪽 앱의 bottom SafeArea 여백은 0으로 넘김(이중 여백 방지) | 토스 WebView의 safe area는 Android에서 `env()`와 어긋날 수 있어 Flutter가 읽은 값을 JS가 그대로 쓰게 함 |

## SDK 3.x 메모

- 설정 파일은 `granite.config.ts`가 아니라 **`apps-in-toss.config.ts`**입니다(SDK 3.x에서 이름 변경, `web`·`brand.displayName`·`brand.icon` 제거 → 콘솔/`package.json`으로 이동).
- 배너 API는 **`Ads.initializeBanner` → `Ads.attachBanner`**가 최신입니다. `TossAds.attachBanner`는 같은 함수의 deprecated 별칭이라 쓰지 않습니다.
- `@apps-in-toss/web-framework@3.13.0`은 토스 앱 밖에서는 `window.__appsInTossConstants`가 없어 `isSupported()`조차 던지므로 `src/bridge.ts`가 전부 try/catch로 감싸 "미지원"을 돌려줍니다. `openCamera`·`fetchAlbumPhotos`도 토스 WebView 밖에서는 던지므로 `supportsImagePick()`이 `__appsInTossConstants`와 `ReactNativeWebView`를 확인한 뒤에만 부릅니다.
- `dist/index.html`의 `toss_bridge.js`는 `<head>` 끝에서 동기 실행되어 Flutter 부트스트랩보다 먼저 `window.IndangTossBridge`를 만듭니다.

## 아직 확인하지 못한 것

- **실제 토스 앱(샌드박스/QR)에서의 배너 렌더·광고 노출·클릭**은 콘솔 앱 등록과 광고 그룹 ID 발급 전이라 미검증입니다. 로컬 브라우저에서는 `?aitPreview=1` 자리표시로 레이아웃만 확인했습니다.
- **토스 계정·앱 이름**: 콘솔에 등록할 `appName`이 정해지면 `AIT_APP_NAME`을 그 값으로 바꿔 빌드해야 업로드됩니다.
- iOS·Android 기기별 WebView `safe-area` 실측은 미확인입니다(Flutter `MediaQuery` 값을 그대로 전달하는 구조).
- **실제 토스 앱에서의 `openCamera`·`fetchAlbumPhotos` 권한 모달과 촬영·앨범 선택 결과(`data:` URI 형식)**는 실기기 재확인이 필요합니다. 일반 브라우저 미리보기에서는 `supportsImagePick()`이 false라 기존 `image_picker` 경로로 동작합니다.
