import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// 공통 카드 — 흰 배경 · radius 16 · `AppTheme.cardShadow`.
///
/// 카드 위에 카드를 겹칠 때는 배경을 `bg` ↔ `card`로만 번갈아 쓰고 그림자를
/// 중첩하지 않는다(디자인 시스템 §1). 그래서 [flat]을 켜면 그림자 없이 테두리만 남긴다.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.margin = EdgeInsets.zero,
    this.radius = AppTheme.cardRadius,
    this.flat = false,
    this.onTap,
  });

  /// 카드 내용.
  final Widget child;

  /// 안쪽 여백 — 기본 16, 시안은 16~18을 쓴다.
  final EdgeInsetsGeometry padding;

  /// 카드 사이 간격.
  final EdgeInsetsGeometry margin;

  /// 모서리 반경 — 카드는 16, 히어로만 22.
  final double radius;

  /// 그림자 없이 얇은 테두리만 쓰는 변형(중첩 카드용).
  final bool flat;

  /// 탭 동작. 있으면 잉크 효과와 120ms 탭 피드백이 붙는다.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(radius);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: borderRadius,
        border: flat ? Border.all(color: AppColors.border) : null,
        boxShadow: flat ? null : AppTheme.cardShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.primarySoft,
          highlightColor: AppColors.primarySoft,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
