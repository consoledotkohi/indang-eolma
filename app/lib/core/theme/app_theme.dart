import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_typography.dart';

/// 인당얼마 테마 — 라이트 모드 전용.
///
/// 색·타이포·간격 토큰과, 화면이 함께 쓰는 컴포넌트 기본값(인풋·버튼)만 담는다.
/// 카드·칩처럼 모양이 고정된 컴포넌트는 `core/widgets/`가 토큰을 직접 쓴다.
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
      // 인풋은 배경 있는 둥근 상자 — 카드 위·바텀시트 안에서 같은 모양으로 뜬다.
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: AppColors.bg,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        hintStyle: AppTypography.body.copyWith(color: AppColors.textTertiary),
        helperStyle: AppTypography.captionSm.copyWith(
          color: AppColors.textTertiary,
          fontWeight: FontWeight.w500,
        ),
        suffixStyle: AppTypography.bodyStrong.copyWith(
          color: AppColors.textTertiary,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
        ),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.primary,
        selectionColor: AppColors.primarySoft,
      ),
      splashFactory: InkRipple.splashFactory,
    );
  }
}
