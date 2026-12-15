import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// 배지 색조 — `정산 중`(파랑) · `완료`(회색) · `추정`(앰버) · 초록.
enum BadgeTone {
  blue(AppColors.primarySoft, AppColors.primaryDeep),
  grey(AppColors.chipBg, Color(0xFF6B7684)),
  amber(AppColors.amberBg, AppColors.amberText),
  green(Color(0xFFE7F8F0), AppColors.greenDeep);

  const BadgeTone(this.background, this.foreground);

  /// 배경색.
  final Color background;

  /// 글자색.
  final Color foreground;
}

/// 상태 배지 — 높이 24, radius 8, 11.5/700.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    this.tone = BadgeTone.blue,
  });

  /// 표시 문구(`정산 중`, `완료`, `추정`).
  final String label;

  /// 색조.
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: tone.background,
        borderRadius: BorderRadius.circular(8),
      ),
      alignment: Alignment.center,
      child: Text(
        label,
        style: AppTypography.captionSm.copyWith(color: tone.foreground),
      ),
    );
  }
}
