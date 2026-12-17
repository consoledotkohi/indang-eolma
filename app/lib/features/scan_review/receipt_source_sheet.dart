import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';

/// 사진 소스 선택 시트의 결과.
enum ReceiptSourceChoice {
  /// 카메라로 찍기.
  camera,

  /// 앨범(웹에서는 파일)에서 고르기.
  gallery,

  /// 프록시 없이 화면을 보는 샘플 영수증.
  sample,
}

/// `영수증 스캔`을 눌렀을 때 뜨는 사진 소스 시트 — 카메라 · 앨범 · 샘플 체험.
///
/// 샘플은 맨 아래 작은 보조 옵션으로 둔다: 실제 사진을 고르는 두 길이 본선이고,
/// 샘플은 프록시가 아직 없어도 검수 화면을 볼 수 있게 하는 체험용이다.
/// 시트를 그냥 닫으면 null(아무 일도 일어나지 않는다).
class ReceiptSourceSheet extends StatelessWidget {
  const ReceiptSourceSheet({super.key});

  /// 시트를 열고 고른 소스를 돌려준다(닫으면 null).
  static Future<ReceiptSourceChoice?> show(BuildContext context) {
    return showModalBottomSheet<ReceiptSourceChoice>(
      context: context,
      backgroundColor: AppColors.card,
      barrierColor: const Color(0x66191F28),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (BuildContext context) => const ReceiptSourceSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('영수증 사진', style: AppTypography.title),
            const SizedBox(height: 4),
            Text(
              '사진의 위치 정보(EXIF)는 보내기 전에 지워요',
              style: AppTypography.caption.copyWith(
                color: AppColors.textTertiary,
              ),
            ),
            const SizedBox(height: 14),
            _SourceTile(
              key: const Key('receipt-source-camera'),
              icon: Icons.photo_camera_outlined,
              label: '카메라로 찍기',
              hint: kIsWeb ? '카메라가 있는 기기에서 바로 촬영' : '지금 영수증을 찍어서',
              onTap: () =>
                  Navigator.of(context).pop(ReceiptSourceChoice.camera),
            ),
            const SizedBox(height: 8),
            _SourceTile(
              key: const Key('receipt-source-gallery'),
              icon: Icons.photo_library_outlined,
              label: '앨범에서 고르기',
              hint: kIsWeb ? '파일에서 사진 고르기' : '저장된 사진에서 고르기',
              onTap: () =>
                  Navigator.of(context).pop(ReceiptSourceChoice.gallery),
            ),
            const SizedBox(height: 10),
            Center(
              child: TextButton(
                key: const Key('receipt-source-sample'),
                onPressed: () =>
                    Navigator.of(context).pop(ReceiptSourceChoice.sample),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textTertiary,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: Text(
                  '샘플 영수증으로 체험하기',
                  style: AppTypography.captionSm.copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textTertiary,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 사진 소스 한 줄 — 아이콘 · 이름 · 설명 · 화살표.
class _SourceTile extends StatelessWidget {
  const _SourceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.hint,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String hint;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.bg,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
          child: Row(
            children: <Widget>[
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 20, color: AppColors.primaryDeep),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(label, style: AppTypography.bodyStrong),
                    const SizedBox(height: 2),
                    Text(
                      hint,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.captionSm.copyWith(
                        fontSize: 11.5,
                        color: AppColors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right,
                size: 20,
                color: AppColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
