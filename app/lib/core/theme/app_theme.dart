import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// 인당얼마 테마 — 라이트 모드 전용.
///
/// Commit 1에서는 색·타이포·간격 같은 토큰만 고정한다. 카드·버튼·칩 같은
/// 컴포넌트 테마는 화면을 붙이는 Commit 3에서 이 파일에 추가한다.
abstract final class AppTheme {
  /// 카드 모서리 (시안: radius 16, 히어로만 22)
  static const double cardRadius = 16;

  /// 시안 카드 그림자 `0 1px 2px rgba(25,31,40,.05)`
  static const List<BoxShadow> cardShadow = <BoxShadow>[
    BoxShadow(color: Color(0x0D191F28), blurRadius: 2, offset: Offset(0, 1)),
  ];

  /// 탭 피드백 120ms
  static const Duration tapDuration = Duration(milliseconds: 120);

  /// 화면 전환·바텀시트 240ms
  static const Duration sheetDuration = Duration(milliseconds: 240);

  static const Curve motionCurve = Curves.easeOut;

  static const TextTheme _textTheme = TextTheme(
    displayMedium: AppTypography.money,
    displaySmall: AppTypography.moneyLarge,
    headlineLarge: AppTypography.titleLg,
    headlineMedium: AppTypography.title,
    headlineSmall: AppTypography.titleSm,
    titleMedium: AppTypography.bodyStrong,
    titleSmall: AppTypography.label,
    bodyLarge: AppTypography.body,
    bodyMedium: AppTypography.body,
    bodySmall: AppTypography.caption,
    labelLarge: AppTypography.button,
    labelMedium: AppTypography.label,
    labelSmall: AppTypography.captionSm,
  );

  static ThemeData get light {
    const ColorScheme scheme = ColorScheme.light(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.primaryDeep,
      secondary: AppColors.primaryDeep,
      onSecondary: Colors.white,
      error: AppColors.red,
      onError: Colors.white,
      surface: AppColors.card,
      onSurface: AppColors.textPrimary,
      outline: AppColors.border,
    );

    return ThemeData(
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.bg,
      canvasColor: AppColors.bg,
      dividerColor: AppColors.divider,
      fontFamily: AppTypography.fontFamily,
      fontFamilyFallback: AppTypography.fontFamilyFallback,
      textTheme: _textTheme.apply(
        bodyColor: AppColors.textPrimary,
        displayColor: AppColors.textPrimary,
      ),
    );
  }
}
