# 인당얼마

**차수별 인원부터 해외 환율까지, 헷갈리지 않는 정산**

모임에서 한 사람(총무)이 몰아서 결제한 돈을, 차수별 참석 인원 · 영수증 품목 · 해외 결제 환율까지 반영해 1원 단위로 나누고, 귀여운 영수증 이미지로 공유하는 모임 정산 앱입니다.

- 총무는 손해 보지 않고, 계산은 **한 쪽으로** 끝납니다. 합계는 언제나 **0원**.
- 2차에 빠진 사람은 2차 부담에서 자동 제외되고, 3차에 다시 켜면 다시 포함됩니다.
- 해외에서 쓴 돈은 **결제일 환율 · 정산일 환율 · 직접 입력** 중 고르고, 카드 청구액이 확인되면 그 금액으로 덮어써 총무 환차손을 없앱니다.

## 핵심 가치

| # | 가치 | 내용 |
|---|---|---|
| 1 | 공금 + 선결제를 한 원장으로 | 걷은 공금과 총무 선결제를 하나로 정리, 합계는 항상 0원 |
| 2 | 차수 · 품목 단위로 참석자만 | 한 영수증 안에서도 품목별로 나눠 계산 |
| 3 | 해외 결제도 원화로 정확하게 | 3가지 환율 모드 + 청구액 확정 시 덮어쓰기 |
| 4 | 정산은 한 장의 영수증으로 | 영수증 카드를 PNG로 만들어 카톡에 바로 붙여넣기 |

## 기술 스택

| 레이어 | 선택 | 선택 이유 |
|---|---|---|
| 플랫폼 · UI | Flutter 3.50 (Material 3 커스텀 테마) | 한 코드베이스로 iOS/Android 동시 출시, 정산 카드 위젯을 `RepaintBoundary`로 그대로 PNG 변환 |
| 상태 관리 | Flutter 내장 `ChangeNotifier` + `InheritedNotifier` | Commit 3의 상태는 "모임 목록"과 "모임 1건 저장"뿐이라 의존성을 더하지 않았다. 복잡해지면 Riverpod으로 올린다 |
| 로컬 저장 | `dart:io` JSON 파일(`parties.json` · `drafts.json` · `settings.json`) + `path_provider`, 웹은 `localStorage` | 해외에서 데이터가 끊겨도 정산 기록 유지, 차수·지출·참석 내역을 기기 밖으로 보내지 않음. 임시 파일 → rename으로 반쯤 쓰인 파일을 막고, 웹은 `setItem` 한 번으로 같은 JSON을 쓴다(조건부 import) |
| 영수증 AI | Gemini 2.5 Flash (Vision) | 영수증 사진 → `{품목, 수량, 단가, 통화, 합계}` JSON 초안, 저장은 사용자 확인 후 |
| 전송 보안 | TLS 1.3 · EXIF 제거 · 무저장 | 앱 → 프록시 → Gemini 구간 HTTPS, EXIF(위치·기기) 제거 후 전송, 프록시는 요청 즉시 폐기 |
| 프록시 서버 | Cloudflare Workers | API 키를 앱 밖에 보관, 기기·계정 단위 요청 제한(1일 10회/IP) |
| 환율 | 수출입은행 API / open.er-api.com | 하루 1회 캐싱 후 오프라인에서도 사용, 실패 시 마지막 저장 환율 → 직접 입력 3단 폴백 |
| 공유 | `RepaintBoundary` PNG + 앱 폴더 저장 → 카카오 SDK + `share_plus`(출시 전 연결) | 네이티브 플러그인 없이도 이미지 · 문구를 만들 수 있게 먼저 순수 Flutter로 구현하고, 마켓 정책상 공식 SDK만 붙인다 |

## 디렉토리 구조

```
indang-eolma/
├── app/                     # Flutter 앱 (iOS 15+ / Android 8.0+ / Web)
│   ├── android/  ios/       # 플랫폼 프로젝트 (flutter create 생성)
│   ├── web/                 # 웹 타겟 (index.html · manifest.json · 아이콘)
│   ├── lib/
│   │   ├── core/theme/      # 색 · 타이포 · 테마 토큰 (라이트 모드 전용)
│   │   ├── core/            # 모델 · 정산 엔진 (Commit 2) · 저장소 · 상태 · 공통 위젯
│   │   ├── core/scan/      # EXIF 제거 · 프록시 클라이언트 · 검수 상태(③-b) · 메모 일괄 파서(③-c)
│   │   ├── features/        # 홈(①) · 모임 상세(②) · 정산(④) · 공유(⑤) · 영수증 검수(③-b) · 메모 일괄(③-c) · 온보딩(⑥)
│   │   ├── platform/        # 앱 시작 묶음 — 저장소를 파일(모바일) · localStorage(웹)로 고르는 조건부 import
│   │   └── main.dart
│   ├── assets/icons/        # 오리지널 캐릭터 SVG (동전 · 영수증 · 왕관 · 스파크)
│   ├── assets/fonts/        # Pretendard OTF 5종 (SIL OFL 1.1)
│   ├── test/                # 정산 엔진 · 위젯 테스트
│   └── pubspec.yaml
├── proxy/                   # Cloudflare Workers — Gemini 영수증 파싱 프록시
│   ├── src/index.ts  src/receipt.ts  src/rate_limit.ts
│   ├── test/                # node --test (외부 네트워크 없음)
│   ├── wrangler.toml
│   └── package.json
└── docs/
    ├── indang-eolma-wireframe-spec.pdf   # 기획서 v1.1 (모바일 와이어프레임 5종)
    └── DESIGN_SYSTEM.md                  # 시안에서 확정한 컬러 · 타이포 · 컴포넌트 토큰
```

## 커밋 로드맵

| 단계 | 커밋 | 내용 |
|---|---|---|
| 1 | `chore: init monorepo & flutter project` | 모노레포 구조, Flutter 프로젝트, 디자인 토큰 · SVG 캐릭터 |
| 2 | `feat(core): models & settlement engine` | 데이터 모델(Party · Member · Expense · ExpenseItem), 통합 원장 · 최소 송금 · 환율 3모드 + 단위 테스트 |
| 3 | `feat(ui): home & ledger screens` | ① 홈 목록 · ② 모임 상세(차수별 인원 토글) · 로컬 JSON 저장 · Pretendard 번들 |
| 4 | `feat(ui): settlement & share card` | ④ 환율 · 정산 결과 · ⑤ 영수증 이미지 생성 · 공유 |
| 5 | `feat(scan): receipt proxy & review ui` | ③ 프록시 서버 + EXIF 제거 · 스캔 검수 화면 |
| 6 | `feat(memo): text memo batch expense parser` | ③-c 메모·문자 일괄 파싱 · 여러 줄 미리보기 · 한 번에 저장 |
| 7 | `feat(draft): auto-save & restore drafts` | ③-b·③-c 작성 중 자동 임시 저장(`drafts.json`) · 다시 열면 복구 배너 · 저장 완료 시 초안 삭제 |
| 8 | `feat(onboarding,web): first-launch tutorial & web target` | ⑥ 최초 실행 3장 온보딩(`settings.json`·`localStorage`) · 설정의 `사용 가이드 다시 보기` · Flutter Web 타겟(`app/web/`) · `dart:io` 조건부 import(localStorage 저장 · 브라우저 PNG 다운로드 · `fetch` 전송) |

각 단계는 **변경 내역 보고 → 승인 → 커밋 · 푸시** 순서로 진행합니다.

## 시작하기

### 앱 (`app/`)

Flutter 3.50 / Dart 3.14 이상이 필요합니다.

```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run              # 기기 · 에뮬레이터
flutter run -d chrome    # 웹
flutter build web --release
```

### 프록시 (`proxy/`)

```bash
cd proxy
npm install
cp .dev.vars.example .dev.vars   # GEMINI_API_KEY 채우기
npm run test                     # 프록시 로직 단위 테스트 (Node 22.6+)
npm run dev                      # http://localhost:8787/health
```

앱을 실제 프록시에 연결하려면 빌드할 때 주소를 넘깁니다. 주소가 없으면 검수 화면(③-b)은
시안용 샘플 영수증으로 뜹니다.

```bash
flutter run --dart-define=RECEIPT_PROXY_URL=https://<worker>.workers.dev
```

## 문서

- 기획서 v1.1 — [`docs/indang-eolma-wireframe-spec.pdf`](docs/indang-eolma-wireframe-spec.pdf)
- 디자인 시스템 — [`docs/DESIGN_SYSTEM.md`](docs/DESIGN_SYSTEM.md)

## 상태

비공개 저장소입니다. 스토어 출시 전까지 공개하지 않습니다. 개인정보 처리방침 URL과 스토어 앱 양쪽 모두에 프록시 서버 주소를 게시합니다.
