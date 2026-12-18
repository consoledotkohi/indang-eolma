/// 체험용 예시 영수증 프리셋.
///
/// 프록시 주소가 아직 설정되지 않았거나 데모 모드일 때, 카메라 없이도 검수 화면을
/// 미리 볼 수 있게 하는 보편적인 카페 영수증이다(투썸플레이스 · 합계 21,000원).
///
/// 실제 인식은 `ReceiptProxyClient.scan()`이 프록시 응답으로 채운다.
library;

import '../models/currency.dart';
import 'receipt_scan_result.dart';

abstract final class ScanPresets {
  /// 예시 가게 이름. 지출명이 된다.
  static const String demoStoreName = '투썸플레이스';

  /// 예시 영수증 1장(아메리카노 2잔 · 카페라떼 · 치즈 케이크, 합계 21,000원).
  static ReceiptScanResult demoReceipt() {
    return const ReceiptScanResult(
      storeName: demoStoreName,
      currency: CurrencyCodes.krw,
      items: <ReceiptScanItem>[
        ReceiptScanItem(name: '아메리카노', unitAmount: 4500, quantity: 2),
        ReceiptScanItem(name: '카페라떼', unitAmount: 5000),
        ReceiptScanItem(name: '치즈 케이크', unitAmount: 7000),
      ],
      totalAmount: 21000,
      isDemo: true,
    );
  }

  /// 예시에서 마지막 참여자를 빼고 나누는 품목(`현우 제외 · 2명 나눔`).
  ///
  /// 프록시 응답에는 참여자 정보가 없으므로(서버는 모임 인원을 모른다) 품목별
  /// 참여자는 앱이 정한다. 예시 영수증에서만 이 규칙을 보여 준다.
  static const Set<int> demoExcludedLastMemberItems = <int>{2};
}
