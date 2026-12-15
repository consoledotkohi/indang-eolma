/// 정산 절사 단위 — 기획서 v1.1 §6 「절사 옵션 1 · 10 · 100원」.
///
/// 저장 문자열은 `one` / `ten` / `hundred` 이다. 실제 값은 [unit] 원.
enum RoundingUnit {
  /// 1원 단위 — 기본값. 반올림 없음.
  one('one', 1),

  /// 10원 단위.
  ten('ten', 10),

  /// 100원 단위.
  hundred('hundred', 100);

  const RoundingUnit(this.json, this.unit);

  /// 저장·전송에 쓰는 식별 문자열.
  final String json;

  /// 절사 단위(원).
  final int unit;

  /// 금액을 이 단위로 반올림한다(0에서 먼 쪽으로, `±0.5`는 올림).
  ///
  /// 절사로 생긴 차액은 정산 엔진이 총무에게 몰아 합계 0원을 유지한다.
  int round(int krw) {
    if (unit == 1) {
      return krw;
    }
    final int sign = krw < 0 ? -1 : 1;
    final int abs = krw.abs();
    final int quotient = abs ~/ unit;
    final int remainder = abs % unit;
    final int rounded = remainder * 2 >= unit
        ? (quotient + 1) * unit
        : quotient * unit;
    return rounded * sign;
  }

  /// 저장 문자열을 [RoundingUnit]로 되돌린다. 모르는 값이면 null.
  static RoundingUnit? tryParse(Object? value) {
    if (value is RoundingUnit) {
      return value;
    }
    if (value is String) {
      for (final RoundingUnit item in RoundingUnit.values) {
        if (item.json == value) {
          return item;
        }
      }
    }
    return null;
  }

  /// 저장 문자열을 [RoundingUnit]로 되돌린다. 없으면 [fallback].
  static RoundingUnit parse(
    Object? value, {
    RoundingUnit fallback = RoundingUnit.one,
  }) => tryParse(value) ?? fallback;
}
