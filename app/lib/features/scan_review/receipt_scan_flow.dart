import 'package:material_ui/material_ui.dart';

import '../../core/models/models.dart';
import '../../core/scan/receipt_image_picker.dart';
import '../../core/scan/receipt_proxy_client.dart';
import '../../core/scan/scan_quota.dart';
import '../../core/state/receipt_image_picker_scope.dart';
import '../../core/state/scan_quota_scope.dart';
import 'receipt_source_sheet.dart';
import 'scan_review_screen.dart';

/// 오늘 스캔 한도를 다 썼으면 안내만 띄우고 true — 사진 선택도 시작하지 않는다.
///
/// 홈 퀵바처럼 모임을 고르기 전에 누르는 자리에서 먼저 부르고, [startReceiptScan]도
/// 한 번 더 확인한다(시트를 열어 둔 사이 날짜가 바뀌는 경우까지 막는다).
bool showScanQuotaBlocked(BuildContext context) {
  final ScanQuota quota =
      ScanQuotaScope.maybeOf(context)?.quota ?? const ScanQuota();
  if (!quota.isExhausted) {
    return false;
  }
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('오늘 스캔 ${quota.limit}회를 다 썼어요 · 내일 다시 채워져요'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  return true;
}

/// 영수증 스캔의 실제 흐름 — 사진 소스 선택 → 촬영·앨범 → 검수 화면.
///
/// - 한도를 다 썼으면 시트를 열지 않고 안내만 띄운다.
/// - 소스 시트를 그냥 닫거나, 사진 고르기를 취소하면 아무 일도 일어나지 않는다(null).
/// - 실제 사진을 고르면 그 바이트와 형식을 검수 화면에 넘겨 프록시가 읽게 한다.
/// - `샘플 영수증으로 체험하기`는 서버 호출 없이 검수 화면만 연다(배지도 샘플로 표시).
///
/// 저장된 지출을 돌려준다 — 저장하지 않고 나오면 null.
Future<Expense?> startReceiptScan(
  BuildContext context,
  Party party, {
  ReceiptProxyClient? client,
}) async {
  if (showScanQuotaBlocked(context)) {
    return null;
  }
  final ScaffoldMessengerState messenger = ScaffoldMessenger.of(context);
  final ReceiptImagePicker picker = ReceiptImagePickerScope.of(context);

  final ReceiptSourceChoice? choice = await ReceiptSourceSheet.show(context);
  if (choice == null || !context.mounted) {
    return null;
  }
  if (choice == ReceiptSourceChoice.sample) {
    return openScanReview(context, party, client: client);
  }

  final PickedReceiptImage? picked;
  try {
    picked = await picker.pick(
      choice == ReceiptSourceChoice.camera
          ? ReceiptImageSource.camera
          : ReceiptImageSource.gallery,
    );
  } on ReceiptImagePickException catch (error) {
    if (!context.mounted) {
      return null;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(error.message),
          behavior: SnackBarBehavior.floating,
        ),
      );
    return null;
  }
  if (picked == null || !context.mounted) {
    return null;
  }

  return openScanReview(
    context,
    party,
    imageBytes: picked.bytes,
    mimeType: picked.mimeType,
    client: client,
  );
}
