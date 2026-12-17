import 'package:material_ui/material_ui.dart';

import '../scan/scan_quota.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// 하루 스캔 한도 배지 — `오늘 9/10회 남음` / `오늘 한도 소진 · 내일 초기화`.
///
/// 지출 추가 시트의 `영수증 스캔` 카드에 붙는다. 남은 횟수가 2회 이하면 주의 색,
/// 0회면 회색으로 바뀌어 한도가 다 찼다는 것이 한눈에 보이게 한다.
class ScanQuotaBadge extends StatelessWidget {
  const ScanQuotaBadge({super.key, required this.quota});

  /// 지금 남은 횟수.
  final ScanQuota quota;

  @override
  Widget build(BuildContext context) {
    final bool exhausted = quota.isExhausted;
    final bool low = quota.isLowOnQuota;
    final Color background = exhausted
        ? AppColors.chipBg
        : (low ? AppColors.amberBg : AppColors.primarySoft);
    final Color foreground = exhausted
        ? AppColors.textTertiary
        : (low ? AppColors.amberText : AppColors.primaryDeep);

    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            exhausted ? Icons.schedule_rounded : Icons.photo_camera_outlined,
            size: 12,
            color: foreground,
          ),
          const SizedBox(width: 4),
          Text(
            quota.remainingLabel,
            key: const Key('scan-quota-label'),
            style: AppTypography.captionSm.copyWith(
              fontSize: 11.5,
              color: foreground,
            ),
          ),
        ],
      ),
    );
  }
}

/// 검수 화면의 한 줄 — `오늘 남은 스캔 9/10회`.
///
/// 영수증 미리보기 아래에 두어, 이 화면에서 스캔을 다시 할 때 남은 횟수를 알 수 있게 한다.
class ScanQuotaLine extends StatelessWidget {
  const ScanQuotaLine({super.key, required this.quota});

  /// 지금 남은 횟수.
  final ScanQuota quota;

  @override
  Widget build(BuildContext context) {
    final Color color = quota.isExhausted
        ? AppColors.textTertiary
        : (quota.isLowOnQuota ? AppColors.amberText : AppColors.textTertiary);
    return Row(
      children: <Widget>[
        Icon(
          quota.isExhausted
              ? Icons.schedule_rounded
              : Icons.photo_camera_outlined,
          size: 13,
          color: color,
        ),
        const SizedBox(width: 5),
        Text(
          quota.reviewLabel,
          key: const Key('scan-review-quota-label'),
          style: AppTypography.captionSm.copyWith(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}
