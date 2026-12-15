import '../models/models.dart';

/// 기준 환율표 — 네트워크 없이 쓰는 참고값.
///
/// 해외 결제 지출의 `정산일 환율`은 "정산하는 날 환율"이라 지출에 저장된 값이 없다.
/// 앱은 서버 없이 돌므로, 여기 들어 있는 고시 환율([reference])을 정산일 환율로 쓰고
/// 화면에는 항상 `추정` 배지를 붙인다(디자인 시스템 §1 「amber 계열은 환율이 추정값일
/// 때만」). 실제 카드 청구액이 나오면 사용자가 `직접 입력`으로 청구액을 넣어 덮는다.
///
/// 값은 앱에 들어 있는 참고값이며 실시간 시세가 아니다. 갱신할 때는
/// [referenceDate]와 [reference]를 함께 고친다.
abstract final class ExchangeRates {
  /// 기준 환율 고시일 — 화면의 `적용 환율 · 2026.12.15` 라벨에 쓴다.
  static final DateTime referenceDate = DateTime(2026, 12, 15);

  /// 통화 코드 → 1 단위당 원. 시안(④ 환율 3모드)의 `1 CNY = 198.00원`을 기준으로 한다.
  static const Map<String, double> reference = <String, double>{
    CurrencyCodes.cny: 198.0,
    CurrencyCodes.jpy: 9.6,
    CurrencyCodes.twd: 46.0,
    CurrencyCodes.usd: 1470.0,
  };

  /// 통화의 기준 환율. 표에 없는 통화면 null.
  static double? of(String currency) {
    if (currency == CurrencyCodes.krw) {
      return null;
    }
    return reference[currency];
  }

  /// 모임 지출에 나온 외화들의 기준 환율 맵 — [SettlementEngine.calculate]의
  /// `paymentRates`·`settlementRates`에 그대로 넘긴다.
  ///
  /// 결제일 환율은 지출에 저장된 값이 우선이고, 저장된 값이 없을 때만 이 표로 물러난다.
  /// 정산일 환율은 이 표가 우선이다(엔진 규칙). 표에 없는 통화가 있으면
  /// 모임 기본 환율([Party.defaultExchangeRate])이 마지막 폴백이 된다.
  static Map<String, double> forParty(Party party) {
    final Map<String, double> rates = <String, double>{};
    for (final Expense expense in party.expenses) {
      final double? rate = of(expense.currency);
      if (rate != null) {
        rates[expense.currency] = rate;
      }
    }
    final String fallbackCurrency = party.currency;
    final double? fallbackRate = party.defaultExchangeRate;
    if (fallbackRate != null &&
        fallbackCurrency != CurrencyCodes.krw &&
        !rates.containsKey(fallbackCurrency)) {
      rates[fallbackCurrency] = fallbackRate;
    }
    return rates;
  }
}
