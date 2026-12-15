import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_typography.dart';

/// 작성 중이던 초안을 되살렸을 때 화면 맨 위에 붙는 파랑 안내 배너.
///
/// 메모 일괄 추가와 영수증 검수가 같은 모양을 쓴다 — `primarySoft` 배경 +
/// `primaryLine` 테두리 + `primaryDeep` 글자, radius 16(디자인 시스템 §4).
/// 오른쪽 버튼 하나로 초안을 버리고 빈 화면에서 다시 시작한다.
class DraftRestoreBanner extends StatelessWidget {
  const DraftRestoreBanner({
    super.key,
    required this.message,
    required this.onClear,
    this.clearLabel = '초안 비우기',
    this.clearKey,
  });

  /// 안내 문구 — `작성 중이던 메모를 불러왔어요`.
  final String message;

  /// 초안을 지우고 새로 시작하는 동작.
  final VoidCallback onClear;

  /// 오른쪽 버튼 문구.
  final String clearLabel;

  /// 버튼의 키(테스트·접근성).
  final Key? clearKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(13, 10, 9, 10),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        border: Border.all(color: AppColors.primaryLine),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.restore_rounded,
            size: 16,
            color: AppColors.primaryDeep,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.captionSm.copyWith(
                color: AppColors.primaryDeep,
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 28,
            child: OutlinedButton(
              key: clearKey,
              onPressed: onClear,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primaryDeep,
                backgroundColor: AppColors.card,
                side: const BorderSide(color: AppColors.primaryLine),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                textStyle: AppTypography.label.copyWith(fontSize: 11.5),
                padding: const EdgeInsets.symmetric(horizontal: 11),
                minimumSize: const Size(0, 28),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              child: Text(clearLabel),
            ),
          ),
        ],
      ),
    );
  }
}
