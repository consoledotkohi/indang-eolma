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
