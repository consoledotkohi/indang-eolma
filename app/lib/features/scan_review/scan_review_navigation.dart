import 'dart:async';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import '../../core/models/models.dart';
import '../../core/scan/receipt_proxy_client.dart';
import '../../core/scan/receipt_scan_result.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_typography.dart';
import 'scan_review_screen.dart';

/// 다른 화면에서 검수 화면을 연다 - 저장되면 그 [Expense]를 돌려준다.
Future<Expense?> openScanReview(
  BuildContext context,
  Party party, {
  Uint8List? imageBytes,
  String? mimeType,
  ReceiptScanResult? result,
  ReceiptProxyClient? client,
}) {
  return Navigator.of(context).push(
    ScanReviewScreen.route(
      party.id,
      imageBytes: imageBytes,
      mimeType: mimeType,
      result: result,
      client: client,
    ),
  );
}

/// 홈처럼 모임을 아직 고르지 않은 곳에서 쓰는 모임 선택 시트.
Future<Party?> showScanPartyPicker(BuildContext context, List<Party> parties) {
  return showModalBottomSheet<Party>(
    context: context,
    backgroundColor: AppColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
    ),
    builder: (BuildContext context) {
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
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
              Text('어느 모임에 넣을까요?', style: AppTypography.title),
              const SizedBox(height: 4),
              Text(
                '영수증 지출을 붙일 모임을 고르세요',
                style: AppTypography.caption.copyWith(
                  color: AppColors.textTertiary,
                ),
              ),
              const SizedBox(height: 8),
              for (final Party party in parties)
                InkWell(
                  key: Key('scan-pick-${party.id}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => Navigator.of(context).pop(party),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                party.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.bodyStrong,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${party.memberCount}명 · 지출 ${party.expenses.length}개',
                                style: AppTypography.captionSm.copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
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
            ],
          ),
        ),
      );
    },
  );
}
