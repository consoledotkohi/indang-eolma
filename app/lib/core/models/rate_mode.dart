/// 해외 결제 원화 환산 방식 — 기획서 v1.1 §6 「해외 결제 환율 3모드」.
///
/// 모임 기본값([Party.defaultRateMode])을 정하고 지출마다 덮어쓴다.
/// 저장 문자열은 `paymentDate` / `settlementDate` / `manual` 이다.
enum RateMode {
  /// ① 결제 당일 환율로 고정 — 여행 중 바로 기록하고 그대로 정산할 때.
  paymentDate('paymentDate', '결제일'),

  /// ② 정산하는 날 환율로 다시 계산 — 귀국 후 한 번에 정산할 때.
  settlementDate('settlementDate', '정산일'),

  /// ③ 직접 입력 — 환율 또는 카드 원화 청구액을 직접 넣는다.
  manual('manual', '직접 입력');

  const RateMode(this.json, this.label);

  /// 저장·전송에 쓰는 식별 문자열.
  final String json;

  /// 화면 배지에 쓰는 짧은 이름(`① 결제일` 등).
  final String label;

  /// 저장 문자열을 [RateMode]로 되돌린다. 모르는 값이면 null.
  static RateMode? tryParse(Object? value) {
    if (value is RateMode) {
      return value;
    }
    if (value is String) {
      for (final RateMode mode in RateMode.values) {
        if (mode.json == value) {
          return mode;
        }
      }
    }
    return null;
  }

  /// 저장 문자열을 [RateMode]로 되돌린다. 없으면 [fallback].
  static RateMode parse(
    Object? value, {
    RateMode fallback = RateMode.paymentDate,
  }) => tryParse(value) ?? fallback;
}
