# Pretendard (번들 폰트)

시안(`projects/indang-design/design.html`)이 쓰는 서체를 앱에도 그대로 넣었습니다.

| 파일 | 굵기 | 크기 |
|---|---|---|
| `Pretendard-Regular.otf` | 400 | 1.5 MB |
| `Pretendard-Medium.otf` | 500 | 1.5 MB |
| `Pretendard-SemiBold.otf` | 600 | 1.5 MB |
| `Pretendard-Bold.otf` | 700 | 1.5 MB |
| `Pretendard-ExtraBold.otf` | 800 | 1.5 MB |

합계 약 7.6 MB — 한글 전체 글리프를 담은 OTF 5종이라 이 정도가 최소입니다.

## 라이선스

- 저작권: Copyright © 2023 Kil Hyung-jin (길형진).
- 라이선스: **SIL Open Font License 1.1**.
  폰트 파일의 name 테이블(nameID 13·14)에 아래 문구가 그대로 박혀 있어 재배포·번들 조건을 파일 자체로 확인할 수 있습니다.

  > This Font Software is licensed under the SIL Open Font License, Version 1.1.
  > This license is available with a FAQ at: http://scripts.sil.org/OFL

- OFL 1.1은 앱·웹·인쇄물에 임베드·번들하는 것을 허용하며, 폰트 파일 단독 판매와 예약 폰트 이름 사용만 금지합니다. 앱 번들에는 원문 라이선스 고지를 함께 두는 것이 안전하므로 이 파일을 `assets/fonts/`에 같이 둡니다.
- 버전: Pretendard 1.309 (2023).

## 적용

`pubspec.yaml`의 `flutter.fonts`에 `family: Pretendard`로 등록되어 있고,
`AppTypography.fontFamily`가 같은 이름을 지정합니다. 폰트를 못 읽는 환경에서는
`Apple SD Gothic Neo` → `Noto Sans KR` 순으로 폴백합니다.
