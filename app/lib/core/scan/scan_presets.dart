/// 시안용 샘플 영수증 프리셋.
///
/// 프록시 주소가 아직 설정되지 않았거나(개발·시안 확인) 데모 모드일 때, 카메라 없이도
/// 검수 화면 ③을 그대로 볼 수 있게 하는 값이다. `downloads/indang-design-3-scan-review.png`
/// 의 훠궈 영수증(소고기 58 · 채소 22 · 음료 20, 합계 100 CNY)을 그대로 옮겼다.
///
/// 실제 인식은 `ReceiptProxyClient.scan()`이 프록시 응답으로 채운다.
library;

import '../models/currency.dart';
import 'receipt_scan_result.dart';

abstract final class ScanPresets {
  /// 시안의 가게 이름 — 지출명이 된다.
  static const String demoStoreName = '훠궈';

  /// 시안 ③의 영수증 1장.
  static ReceiptScanResult demoReceipt() {
    return const ReceiptScanResult(
      storeName: demoStoreName,
      currency: CurrencyCodes.cny,
      items: <ReceiptScanItem>[
        ReceiptScanItem(name: '소고기 세트', unitAmount: 58),
        ReceiptScanItem(name: '채소 세트', unitAmount: 22),
        ReceiptScanItem(name: '음료 · 공깃밥', unitAmount: 10, quantity: 2),
      ],
      totalAmount: 100,
      isDemo: true,
    );
  }

  /// 데모에서 마지막 참여자를 빼고 나누는 품목 — 시안의 `현우 제외 · 2명 나눔`.
  ///
  /// 프록시 응답에는 참여자 정보가 없으므로(서버는 모임 인원을 모른다) 품목별
  /// 참여자는 앱이 정한다. 데모에서만 시안과 같은 예시를 보여 주려고 둔다.
  static const Set<int> demoExcludedLastMemberItems = <int>{2};
}
