/// 메모·문자 붙여넣기 일괄 파서 — **한 줄 = 지출 1건**.
///
/// 카톡 메모나 카드 승인 문자를 그대로 붙여넣어 여러 지출을 한 번에 넣기 위한
/// 순수 Dart 파서다(Flutter·파일·네트워크 의존 없음). 화면은 결과를 미리보기로
/// 보여 주고, 사람이 고친 뒤에야 저장한다.
///
/// 읽는 규칙:
/// - 빈 줄은 건너뛴다.
/// - 불릿(`- `, `• `, `* `, `1. `)과 차수 접두사(`1차`, `2차:`)를 떼어 낸다.
/// - 금액은 `5000`, `10,384,390`, `12.50` 같은 숫자와 `원`·`위안`·`엔`·`달러`·
///   `대만달러`, `KRW`·`CNY`·`JPY`·`USD`·`TWD`, `₩`·`¥`·`$`·`NT$` 단위를 읽는다.
///   통화 표시가 없는 줄은 [parse]의 `defaultCurrency`(모임 기본 통화)를 쓴다.
/// - 날짜(`12/15`)·시간(`19:32`)·수량(`2잔`, `3명`)의 숫자는 금액으로 보지 않는다.
/// - 카드 승인 문자(`[신한카드] 12/15 19:32 45,000원 일시불 스타벅스`)는 가게 이름만
///   제목으로 남긴다.
/// - 금액을 찾지 못한 줄과 합계 줄(`합계 58,000원`)은 조용히 버리지 않고
///   [MemoParseResult.unparsedLines]로 돌려줘 화면이 앰버 안내로 보여 줄 수 있게 한다.
library;

import '../models/currency.dart';

/// 파싱된 줄 1개 — 화면에서 지출 초안으로 바로 쓸 수 있는 값.
class MemoLine {
  const MemoLine({
    required this.lineNumber,
    required this.raw,
    required this.title,
    required this.amount,
    required this.currency,
    this.roundLabel,
  });

  /// 원문에서 몇 번째 줄인지(1부터). 미리보기 카드의 식별자로 쓴다.
  final int lineNumber;

  /// 붙여넣은 원문 줄(수정 전).
  final String raw;

  /// 지출 이름 — 금액·통화·불릿·차수·카드 안내 문구를 떼어 낸 나머지.
  final String title;

  /// 결제 통화 기준 금액.
  final double amount;

  /// 통화 코드(ISO-4217). 통화 표시가 없으면 모임 기본 통화.
  final String currency;

  /// 줄 앞에 붙은 차수(`1차`). 없으면 null.
  final String? roundLabel;

  @override
  String toString() =>
      'MemoLine($lineNumber, $title, $amount $currency, $roundLabel)';
}

/// 지출로 만들지 않은 줄 — 화면에서 `확인할 줄`로 안내한다.
class MemoUnparsedLine {
  const MemoUnparsedLine({
    required this.lineNumber,
    required this.raw,
    required this.reason,
  });

  /// 원문에서 몇 번째 줄인지(1부터).
  final int lineNumber;

  /// 붙여넣은 원문 줄.
  final String raw;

  /// 왜 지출로 만들지 않았는지 — 화면에 그대로 보여 주는 짧은 문장.
  final String reason;

  @override
  String toString() => 'MemoUnparsedLine($lineNumber, $raw, $reason)';
}

/// 파싱 결과 — 지출 초안과 확인할 줄.
class MemoParseResult {
  const MemoParseResult({required this.lines, required this.unparsedLines});

  /// 지출로 읽은 줄들 — 원문 순서.
  final List<MemoLine> lines;

  /// 지출로 만들지 않은 줄들 — 원문 순서.
  final List<MemoUnparsedLine> unparsedLines;

  /// 읽은 지출 건수.
  int get length => lines.length;

  /// 읽은 지출이 하나도 없는지.
  bool get isEmpty => lines.isEmpty;
}

/// 메모·문자 파서 본체.
abstract final class TextMemoParser {
  /// `예시 채우기` 버튼이 넣는 문구 — 브리프의 3줄 사례 그대로.
  static const String exampleText = '뭐뭐 5000\n올영 10384390\n밥밥 393939';

  /// 금액을 찾지 못했을 때의 안내 문구.
  static const String reasonNoAmount = '금액을 찾지 못했어요';

  /// 합계 줄을 건너뛸 때의 안내 문구.
  static const String reasonTotalLine = '합계 줄은 지출로 넣지 않았어요';

  /// 여러 줄 메모를 지출 초안 목록으로 바꾼다.
  ///
  /// [defaultCurrency]는 통화 표시가 없는 줄에 쓸 통화다(모임 기본 통화).
  static MemoParseResult parse(
    String text, {
    String defaultCurrency = CurrencyCodes.krw,
  }) {
    final List<MemoLine> lines = <MemoLine>[];
    final List<MemoUnparsedLine> skipped = <MemoUnparsedLine>[];
    final List<String> rawLines = text.split(RegExp(r'\r\n|\r|\n'));

    for (int i = 0; i < rawLines.length; i++) {
      final int lineNumber = i + 1;
      final String raw = rawLines[i];
      final _LineParse parsed = _parseLine(
        raw,
        lineNumber: lineNumber,
        defaultCurrency: defaultCurrency,
        fallbackIndex: lines.length + 1,
      );
      switch (parsed.line) {
        case final MemoLine line:
          lines.add(line);
        case null when parsed.reason != null:
          skipped.add(
            MemoUnparsedLine(
              lineNumber: lineNumber,
              raw: raw.trim(),
              reason: parsed.reason!,
            ),
          );
        case null:
          break; // 빈 줄 · 불릿만 있는 줄
      }
    }
    return MemoParseResult(lines: lines, unparsedLines: skipped);
  }

  /// 한 줄만 파싱한다. 지출이 아니면 [MemoParseResult]가 아니라 사유를 돌려준다.
  static _LineParse _parseLine(
    String raw, {
    required int lineNumber,
    required String defaultCurrency,
    required int fallbackIndex,
  }) {
    final String trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return const _LineParse.empty();
    }

    String body = trimmed;
    // 불릿: `- `, `• `, `* `, `· `, `> `, `1. `, `2) `
    body = body.replaceFirst(RegExp(r'^[-•·*–—>]+\s*'), '');
    body = body.replaceFirst(RegExp(r'^\d{1,2}[.)]\s+'), '');

    // 차수 접두사: `1차 뭐뭐 5000`, `2차: 밥밥 30000`, `[3차] ...`
    String? roundLabel;
    final RegExpMatch? round = _roundPrefix.firstMatch(body);
    if (round != null) {
      roundLabel = '${int.parse(round.group(1)!)}차';
      body = body.substring(round.end);
    }
    body = body.trim();
    if (body.isEmpty) {
      return const _LineParse.empty();
    }

    // 합계 줄은 지출로 넣으면 두 번 세어지므로 건너뛰고 알린다.
    if (_totalLine.hasMatch(body)) {
      return const _LineParse.skipped(reasonTotalLine);
    }

    final String masked = _maskDateAndTime(body);
    final List<_AmountMatch> matches = _amountMatches(masked);
    if (matches.isEmpty) {
      return const _LineParse.skipped(reasonNoAmount);
    }

    // 통화를 밝힌 금액을 먼저, 없으면 마지막 숫자를 금액으로 본다
    // (`훠궈 2인 100위안` → 100 CNY, `뭐뭐 5000` → 5000).
    final _AmountMatch chosen = matches.firstWhere(
      (_AmountMatch match) => match.currency != null,
      orElse: () => matches.last,
    );

    final bool cardMessage = _cardMessage.hasMatch(body);
    String title = _title(
      body,
      masked,
      matches,
      chosen,
      cardMessage: cardMessage,
    );
    if (title.isEmpty) {
      title = cardMessage ? '카드 승인' : '지출 $fallbackIndex';
    }

    return _LineParse.parsed(
      MemoLine(
        lineNumber: lineNumber,
        raw: trimmed,
        title: title,
        amount: chosen.value,
        currency: chosen.currency ?? defaultCurrency,
        roundLabel: roundLabel,
      ),
    );
  }

  /// 제목 — 금액·통화·카드 안내 문구를 걷어 낸 나머지.
  static String _title(
    String body,
    String masked,
    List<_AmountMatch> matches,
    _AmountMatch chosen, {
    required bool cardMessage,
  }) {
    // 금액으로 쓴 숫자(통화가 붙은 것 전부 + 고른 것)와 그 통화 단위를 지운다.
    final List<_AmountMatch> remove = <_AmountMatch>[
      for (final _AmountMatch match in matches)
        if (match.currency != null || identical(match, chosen)) match,
    ]..sort((_AmountMatch a, _AmountMatch b) => b.start.compareTo(a.start));
    // `identical`은 값이 같은 다른 인스턴스를 놓치므로 고른 값도 한 번 더 본다.
    if (!remove.contains(chosen)) {
      remove.add(chosen);
      remove.sort(
        (_AmountMatch a, _AmountMatch b) => b.start.compareTo(a.start),
      );
    }

    final StringBuffer buffer = StringBuffer(masked);
    int floor = masked.length + 1;
    for (final _AmountMatch match in remove) {
      final int start = match.removeStart;
      int end = match.removeEnd;
      if (end > floor) {
        end = floor; // 앞에서 지운 구간과 겹치면 잘라 낸다.
      }
      if (start >= end) {
        continue;
      }
      final String current = buffer.toString();
      buffer
        ..clear()
        ..write(current.substring(0, start))
        ..write(' ')
        ..write(current.substring(end));
      floor = start;
    }
    String text = buffer.toString();

    // 카드 승인 문자에서만: 카드 이름·승인 안내·승인번호를 걷어 낸다.
    if (cardMessage) {
      text = text
          .replaceAll(RegExp(r'\[[^\]]*\]'), ' ')
          .replaceAll(RegExp(r'\([^)]*\)'), ' ')
          .replaceAll(RegExp(r'\S+님'), ' ')
          .replaceAll(
            RegExp(
              r'(?:^|\s)(?:신한|국민|삼성|현대|롯데|하나|우리|농협|기업|씨티|수협|우체국|광주|전북|제주|카카오뱅크|토스뱅크|KB|NH|BC|IBK)(?:카드)?(?=\s|$)',
              caseSensitive: false,
            ),
            ' ',
          )
          .replaceAll(
            RegExp(r'일시불|할부|체크|승인|취소|거절|누적|잔액|잔여|한도|해외|국내|카드|결제|알림|안내|번호'),
            ' ',
          )
          .replaceAll(RegExp(r'\d[\d,]*'), ' ');
    }

    // 통화 코드가 낱말로 남은 경우(예: `100 CNY`를 지운 뒤의 자투리).
    text = text.replaceAll(
      RegExp(r'\b(krw|cny|jpy|usd|twd|ntd|rmb|nt\$)\b', caseSensitive: false),
      ' ',
    );
    text = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    // 앞뒤에 남은 구분자·괄호만 걷어 낸다.
    text = text.replaceFirst(RegExp(r'^[\s:;,.·|/\\\-–—()\[\]]+'), '');
    text = text.replaceFirst(RegExp(r'[\s:;,.·|/\\\-–—()\[\]]+$'), '');
    return text.trim();
  }

  /// 날짜·시간을 같은 길이의 공백으로 가려 금액 후보에서 뺀다(인덱스는 그대로).
  static String _maskDateAndTime(String body) {
    return body.replaceAllMapped(
      _dateTime,
      (Match match) => ' ' * match.group(0)!.length,
    );
  }

  /// 금액 후보 — 숫자 토큰과 바로 붙은(또는 한 칸 띄운) 통화 단위를 함께 본다.
  static List<_AmountMatch> _amountMatches(String masked) {
    final List<_AmountMatch> matches = <_AmountMatch>[];
    for (final RegExpMatch match in _numberToken.allMatches(masked)) {
      final String digits = match.group(0)!;
      final double? value = double.tryParse(digits.replaceAll(',', ''));
      if (value == null || value <= 0) {
        continue;
      }
      final String after = masked.substring(match.end);
      final String before = masked.substring(0, match.start);

      // `12/15`, `19:32`의 나머지 — 날짜·시간 숫자는 금액이 아니다.
      if (after.startsWith('/') || after.startsWith(':')) {
        continue;
      }
      // `2잔`, `3명`, `1박` 같은 수량은 금액이 아니다.
      if (after.isNotEmpty && _counterChars.contains(after[0])) {
        continue;
      }

      final _Unit? suffix = _findUnit(after, atStart: true);
      final _Unit? prefix = suffix == null
          ? _findUnit(before, atStart: false)
          : null;
      final _Unit? unit = suffix ?? prefix;

      matches.add(
        _AmountMatch(
          value: value,
          start: match.start,
          end: match.end,
          currency: unit?.currency,
          removeStart: prefix == null
              ? match.start
              : match.start - prefix.leadingSpace - prefix.length,
          removeEnd: suffix == null
              ? match.end
              : match.end + suffix.leadingSpace + suffix.length,
        ),
      );
    }
    return matches;
  }

  /// [text]의 앞([atStart]) 또는 뒤에서 통화 단위를 찾는다.
  ///
  /// 단위 앞에는 공백 한 칸까지 허용한다(`100 위안`). 한글 단위가 낱말 안에
  /// 박힌 경우(`엔진`)는 통화로 보지 않는다.
  static _Unit? _findUnit(String text, {required bool atStart}) {
    if (text.isEmpty) {
      return null;
    }
    if (atStart) {
      final int spaces = text.length - text.trimLeft().length;
      final String from = text.substring(spaces);
      final String lower = from.toLowerCase();
      for (final (String unit, String currency) in _units) {
        if (lower.startsWith(unit.toLowerCase())) {
          return _Unit(
            currency: currency,
            leadingSpace: spaces,
            length: unit.length,
          );
        }
      }
      return null;
    }
    final String trimmed = text.trimRight();
    final String lower = trimmed.toLowerCase();
    final int trailing = text.length - trimmed.length;
    for (final (String unit, String currency) in _units) {
      if (!lower.endsWith(unit.toLowerCase())) {
        continue;
      }
      final int unitStart = trimmed.length - unit.length;
      // 한글 단위가 앞 낱말에 붙어 있으면(`엔진`) 통화가 아니다.
      if (unitStart > 0) {
        final String beforeUnit = trimmed[unitStart - 1];
        if (_isWordChar(beforeUnit) && _isHangul(unit[0])) {
          continue;
        }
      }
      return _Unit(
        currency: currency,
        leadingSpace: trailing,
        length: unit.length,
      );
    }
    return null;
  }

  static bool _isWordChar(String char) {
    final int code = char.codeUnitAt(0);
    return (code >= 0x30 && code <= 0x39) ||
        (code >= 0x41 && code <= 0x5A) ||
        (code >= 0x61 && code <= 0x7A) ||
        _isHangul(char);
  }

  static bool _isHangul(String char) {
    final int code = char.codeUnitAt(0);
    return code >= 0xAC00 && code <= 0xD7A3;
  }

  // ── 정규식 ─────────────────────────────────────────────────────────

  /// 차수 접두사 — `1차 `, `2차:`, `[3차]`, `(4차)`.
  static final RegExp _roundPrefix = RegExp(
    r'^[\[\(]?\s*(\d{1,2})\s*차\s*[\]\)]?\s*[:.\-–]?\s*',
  );

  /// 합계 줄 — 지출로 넣으면 두 번 세어진다.
  static final RegExp _totalLine = RegExp(
    r'^(합계|총계|총액|소계|토탈|total|sum)(?=\s|:|$)',
    caseSensitive: false,
  );

  /// 카드 승인 문자 표지.
  static final RegExp _cardMessage = RegExp(r'카드|승인|일시불|할부|체크');

  /// 날짜(`12/15`, `2026.12.15`)·시간(`19:32`).
  ///
  /// 마침표는 네 자리 연도(`2026.12.15`)일 때만 날짜로 본다 — `12.50` 같은
  /// 소수 금액을 날짜로 가리지 않기 위해서다.
  static final RegExp _dateTime = RegExp(
    r'\d{4}[/.\-]\d{1,2}(?:[/.\-]\d{1,2})?|\d{1,2}/\d{1,2}(?:/\d{2,4})?|\d{1,2}:\d{2}(?::\d{2})?',
  );

  /// 금액 숫자 토큰 — 천 단위 쉼표와 소수 둘째 자리까지.
  static final RegExp _numberToken = RegExp(r'\d[\d,]*(?:\.\d{1,2})?');

  /// 수량 단위 — 숫자 바로 뒤에 붙으면 금액이 아니다.
  static const Set<String> _counterChars = <String>{
    '명',
    '인',
    '개',
    '잔',
    '병',
    '시',
    '분',
    '박',
    '일',
    '월',
    '년',
    '회',
    '차',
    '층',
    '%',
    '㎞',
    'km',
  };

  /// 통화 단위 — 긴 단위부터 본다(`대만달러` > `달러`).
  static const List<(String, String)> _units = <(String, String)>[
    ('대만달러', CurrencyCodes.twd),
    ('NT\$', CurrencyCodes.twd),
    ('NTD', CurrencyCodes.twd),
    ('TWD', CurrencyCodes.twd),
    ('위안', CurrencyCodes.cny),
    ('위엔', CurrencyCodes.cny),
    ('RMB', CurrencyCodes.cny),
    ('CNY', CurrencyCodes.cny),
    ('元', CurrencyCodes.cny),
    ('달러', CurrencyCodes.usd),
    ('US\$', CurrencyCodes.usd),
    ('USD', CurrencyCodes.usd),
    ('\$', CurrencyCodes.usd),
    ('엔화', CurrencyCodes.jpy),
    ('엔', CurrencyCodes.jpy),
    ('円', CurrencyCodes.jpy),
    ('JPY', CurrencyCodes.jpy),
    ('¥', CurrencyCodes.jpy),
    ('KRW', CurrencyCodes.krw),
    ('₩', CurrencyCodes.krw),
    ('원', CurrencyCodes.krw),
  ];
}

/// 통화 단위 하나 — 어디에 붙었는지와 길이.
class _Unit {
  const _Unit({
    required this.currency,
    required this.leadingSpace,
    required this.length,
  });

  final String currency;
  final int leadingSpace;
  final int length;
}

/// 금액 후보 1개.
class _AmountMatch {
  const _AmountMatch({
    required this.value,
    required this.start,
    required this.end,
    required this.removeStart,
    required this.removeEnd,
    this.currency,
  });

  final double value;
  final int start;
  final int end;

  /// 제목에서 지울 구간 — 숫자와 그 통화 단위를 함께 덮는다.
  final int removeStart;
  final int removeEnd;

  /// 이 금액에 붙은 통화. 표시가 없으면 null.
  final String? currency;

  @override
  String toString() => '_AmountMatch($value, $currency)';
}

/// 한 줄 파싱의 내부 결과 — 지출 / 건너뜀(사유) / 빈 줄.
class _LineParse {
  const _LineParse.empty() : line = null, reason = null;

  const _LineParse.skipped(this.reason) : line = null;

  const _LineParse.parsed(MemoLine this.line) : reason = null;

  final MemoLine? line;
  final String? reason;
}
