import 'package:material_ui/material_ui.dart';

/// 인당얼마 타이포그래피 토큰.
///
/// - 서체: Pretendard (Regular 400 / Medium 500 / SemiBold 600 / Bold 700 / ExtraBold 800).
///   폰트 파일은 Commit 3에서 번들하고, 그때까지는 시스템 폰트로 폴백한다.
/// - 자간은 시안의 em 값을 px로 환산했다(예: -0.045em @ 20px = -0.9).
/// - 숫자 스타일에는 모두 [tabularFigures]를 넣어 금액이 바뀌어도 자리폭이 흔들리지 않게 한다.
abstract final class AppTypography {
  static const String fontFamily = 'Pretendard';

  static const List<String> fontFamilyFallback = <String>[
    'Apple SD Gothic Neo',
    'Noto Sans KR',
    'sans-serif',
  ];

  /// 자리폭 고정(tabular-nums).
  static const List<FontFeature> tabularFigures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  /// 금액 강조 — 정산 결과 총액, 카드 금액 (20 / w800 / -0.045em)
  static const TextStyle money = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 20,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.9,
    height: 1.25,
    fontFeatures: tabularFigures,
  );

  /// 큰 금액 — 공유 카드 총액 (22 / w800 / -0.045em)
  static const TextStyle moneyLarge = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.99,
    height: 1.25,
    fontFeatures: tabularFigures,
  );

  /// 화면 큰 제목 — 홈 앱바 `인당얼마` (22 / w800 / -0.045em)
  static const TextStyle titleLg = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.99,
    height: 1.3,
  );

  /// 화면 제목 — `정산 결과`, `모임 설정` (17 / w800 / -0.03em)
  static const TextStyle title = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 17,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.51,
    height: 1.3,
  );

  /// 카드 제목 — 모임 이름, 지출 이름 (16.5 / w700 / -0.03em)
  static const TextStyle titleSm = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 16.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.35,
  );

  /// 본문 (14 / w400 / -0.012em)
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.17,
    height: 1.5,
  );

  /// 본문 강조 — 표 머리, 합계 라벨 (14 / w700 / -0.03em)
  static const TextStyle bodyStrong = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 14,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.42,
    height: 1.4,
  );

  /// 칩·탭·세그먼트 (12.5 / w700 / -0.02em)
  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 12.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.25,
    height: 1.3,
  );

  /// 캡션 — 보조 설명, 환율 캡션 (12 / w600 / -0.012em)
  static const TextStyle caption = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.14,
    height: 1.45,
  );

  /// 작은 캡션 — 배지, 푸터, 안내 (11.5 / w700 / -0.01em)
  static const TextStyle captionSm = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 11.5,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.12,
    height: 1.4,
  );

  /// 버튼 (16 / w700 / -0.02em)
  static const TextStyle button = TextStyle(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFamilyFallback,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.32,
    height: 1.2,
  );

  /// 금액이 아닌 글자 안에 숫자가 섞일 때 자리폭만 고정한다.
  static TextStyle numeric(TextStyle base) =>
      base.copyWith(fontFeatures: tabularFigures);
}
