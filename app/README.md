# 인당얼마 앱 (Flutter)

인당얼마의 iOS · Android 앱입니다. 프로젝트 소개 · 커밋 로드맵은 저장소 루트의 [README](../README.md), 색 · 타이포 · 컴포넌트 규칙은 [docs/DESIGN_SYSTEM.md](../docs/DESIGN_SYSTEM.md)에 있습니다.

```bash
flutter pub get
flutter analyze     # 이슈 0건 유지
flutter test
flutter run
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
│   ├── storage/    PartyRepository — parties.json 저장소 · 샘플 모임
│   ├── state/      PartyController(ChangeNotifier) · PartyScope
│   ├── theme/      색 · 타이포 · 테마 토큰
│   ├── utils/      금액 포맷터 · 차수/참여자 헬퍼 · 기준 환율표 · 정산 문구
│   └── widgets/    카드 · 배지 · 참여자 칩
├── features/
│   ├── home/       ① 홈 · 새 모임 바텀시트
│   ├── ledger/     ② 모임 상세 · 지출 추가
│   ├── settlement/ ④ 정산 결과(환율 3모드 · 절사 · 최소 송금)
│   └── share_card/ ⑤ 영수증 카드 · PNG 캡처 · 계좌 편집
└── main.dart
```

- 상태 관리는 Flutter 내장 `ChangeNotifier` + `InheritedNotifier`(`PartyScope`)로 둔다. Commit 3에서 화면이 읽는 상태는 “모임 목록”과 “모임 1건의 JSON 저장” 둘뿐이라 Riverpod 같은 외부 의존성을 더하지 않았다. 화면보다 상태가 복잡해지면(환율 캐시·스트림) 그때 올린다.
- 저장은 `dart:io` + JSON 파일 하나(`path_provider`의 앱 Documents 폴더). 정산 기록은 기기 밖으로 나가지 않는다. 저장은 임시 파일에 쓴 뒤 rename해서 중간에 앱이 죽어도 파일이 잘리지 않는다.
- 폰트는 Pretendard OTF 5종을 `assets/fonts/`에 번들한다(SIL OFL 1.1, `assets/fonts/README.md`).

## ④ · ⑤ 구현 메모 (Commit 4)

- **정산 결과(④)** — 외화 지출은 지출마다 `결제일 환율 | 정산일 환율 | 직접 입력`을 고른다. 바꾸면 `PartyController`가 바로 저장하고 엔진이 다시 계산해 홈 카드 · 정산 화면 · 영수증이 같은 값을 쓴다. 결제일·정산일로 되돌릴 때 남아 있던 카드 청구액은 “지울까요?”를 한 번 물은 뒤 지운다(청구액이 남아 있으면 세그먼트가 거짓말을 하게 된다).
- **정산일 환율**은 서버 없이 도는 앱이라 `core/utils/exchange_rates.dart`의 기준 환율표(고시일 `2026.12.15` 상수)를 쓴다. 환율로 계산한 금액에는 언제나 `추정` 앰버 배지와 주의 문구가 붙고, 카드 청구액을 넣으면 `확정` 으로 바뀌며 문구가 사라진다. 네트워크 환율 API를 붙일 때는 이 파일의 표만 교체하면 된다.
- **공유 미리보기(⑤)** — 영수증 카드를 `RepaintBoundary`로 감싸 `captureBoundaryPng()`(pixelRatio 3)로 PNG 바이트를 굽고, `Documents/indang_eolma/정산영수증-<모임>-<날짜>.png`로 저장한다. 정산 문구는 `SettlementText.receipt()`가 만들고 `정산 문구 복사`가 클립보드로 넣는다. `image_gallery_saver`·`share_plus`·카카오 SDK는 아직 붙이지 않았다(플러그인 없이도 테스트로 검증되는 경로를 먼저 만들고, 출시 전에 플랫폼 공유 훅만 끼운다).
- **총무 계좌**는 영수증 아래 줄을 눌러 바텀시트에서 고친다. 계좌번호는 기기 밖으로 나가지 않고 영수증 · 복사 문구에만 쓴다.
