/// 화면 표기 헬퍼 — 금액·날짜 문자열을 한곳에서 만든다.
///
/// 시안 규칙: 천 단위 쉼표 + `원`, 외화는 `100 CNY`처럼 금액 뒤에 통화 코드를 붙이고
/// 원화 환산액은 다른 자리에 병기한다. 숫자 스타일은 `AppTypography`가 tabular-nums를
/// 넣으므로, 여기서는 문자열만 만든다.
library;

import '../models/currency.dart';

/// 정수에 천 단위 쉼표를 넣는다. `1234567` → `1,234,567`.
String formatThousands(int value) {
  final bool negative = value < 0;
  final String digits = value.abs().toString();
  final StringBuffer buffer = StringBuffer();
  for (int i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(digits[i]);
  }
  return negative ? '-$buffer' : buffer.toString();
}

/// 원화 표기. `1234` → `1,234원`.
String formatWon(int krw) => '${formatThousands(krw)}원';

/// 부호를 붙인 원화 표기. `-1300` → `-1,300원`, `0` → `0원`.
String formatSignedWon(int krw) {
  if (krw == 0) {
    return formatWon(0);
  }
  return krw < 0 ? '-${formatWon(krw.abs())}' : '+${formatWon(krw)}';
}

/// 소수 금액 표기 — 정수면 소수점을 지우고, 정수부에는 천 단위 쉼표를 넣는다.
/// `195.0` → `195`, `1000` → `1,000`, `196.25` → `196.25`.
String formatDecimal(double value) {
  final bool negative = value < 0;
  final double abs = value.abs();
  final String text = abs == abs.roundToDouble()
      ? abs.round().toString()
      : abs.toStringAsFixed(2);
  final List<String> parts = text.split('.');
  final String grouped = formatThousands(int.parse(parts.first));
  final String joined = parts.length > 1 ? '$grouped.${parts.last}' : grouped;
  return negative ? '-$joined' : joined;
}

/// 통화 금액 표기. 원화는 `1,234원`, 외화는 `100 CNY`.
String formatMoney(double amount, String currency) {
  if (currency == CurrencyCodes.krw) {
    return formatWon(amount.round());
  }
  return '${formatDecimal(amount)} $currency';
}

/// 점으로 구분한 날짜. `2026.12.02`.
String formatDotDate(DateTime date) {
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '${date.year}.$month.$day';
}

/// 환율 표기 — 소수 둘째 자리까지 고정한다. `198` → `198.00`, `9.6` → `9.60`.
///
/// 시안 ④의 `1 CNY = 198.00원`처럼 환율은 자리폭이 늘 같아야 표가 흘러가지 않는다.
String formatRate(double rate) {
  final bool negative = rate < 0;
  final String text = rate.abs().toStringAsFixed(2);
  final List<String> parts = text.split('.');
  final String joined =
      '${formatThousands(int.parse(parts.first))}.${parts[1]}';
  return negative ? '-$joined' : joined;
}


/// 통화 코드의 화면 표기 - 원화는 `원`, 그 밖에는 통화 코드 그대로.
///
/// 입력칸 접미사(`suffixText`)처럼 금액 뒤에 짧게 붙이는 자리에 쓴다.
/// `KRW` → `원`, `CNY` → `CNY`.
String currencyLabel(String currency) {
  return switch (currency) {
    CurrencyCodes.krw => '원',
    CurrencyCodes.cny => 'CNY',
    CurrencyCodes.jpy => 'JPY',
    CurrencyCodes.twd => 'TWD',
    CurrencyCodes.usd => 'USD',
    _ => currency,
  };
}


/// 파일 이름에 붙이는 날짜. `2026.12.02` → `20261202`.
///
/// 점 대신 붙여 쓴 여덟 자리라 정렬이 쉽고 경로에 부담이 없다.
String formatCompactDate(DateTime date) {
  final String month = date.month.toString().padLeft(2, '0');
  final String day = date.day.toString().padLeft(2, '0');
  return '${date.year}$month$day';
}
