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
│   ├── utils/      금액 포맷터 · 차수/참여자 헬퍼
│   └── widgets/    카드 · 배지 · 참여자 칩
├── features/
│   ├── home/       ① 홈 · 새 모임 바텀시트
│   └── ledger/     ② 모임 상세 · 지출 추가 · 정산 요약 시트
└── main.dart
```

- 상태 관리는 Flutter 내장 `ChangeNotifier` + `InheritedNotifier`(`PartyScope`)로 둔다. Commit 3에서 화면이 읽는 상태는 “모임 목록”과 “모임 1건의 JSON 저장” 둘뿐이라 Riverpod 같은 외부 의존성을 더하지 않았다. 화면보다 상태가 복잡해지면(환율 캐시·스트림) 그때 올린다.
- 저장은 `dart:io` + JSON 파일 하나(`path_provider`의 앱 Documents 폴더). 정산 기록은 기기 밖으로 나가지 않는다. 저장은 임시 파일에 쓴 뒤 rename해서 중간에 앱이 죽어도 파일이 잘리지 않는다.
- 폰트는 Pretendard OTF 5종을 `assets/fonts/`에 번들한다(SIL OFL 1.1, `assets/fonts/README.md`).
