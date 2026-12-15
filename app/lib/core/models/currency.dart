/// 통화 코드 상수.
///
/// 통화는 확장 가능한 `String` 코드(ISO-4217)로 다룬다. 모임 기본 통화는 KRW이고,
/// 해외 여행에서 CNY·JPY·TWD·USD 등을 쓴다. 새 통화가 생겨도 모델을 고칠 필요가 없다.
abstract final class CurrencyCodes {
  /// 대한민국 원 — 정산 기준 통화.
  static const String krw = 'KRW';

  /// 중국 위안.
  static const String cny = 'CNY';

  /// 일본 엔.
  static const String jpy = 'JPY';

  /// 대만 달러.
  static const String twd = 'TWD';

  /// 미국 달러.
  static const String usd = 'USD';
}
