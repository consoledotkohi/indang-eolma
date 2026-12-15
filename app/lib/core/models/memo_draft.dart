import 'currency.dart';
import 'json_utils.dart';

/// 메모 일괄 추가 화면의 임시 저장분 — 붙여넣은 원문과 사용자가 고친 줄 내역.
///
/// 파싱 결과가 아니라 **사용자가 마지막으로 보고 고친 값**을 담는다. 그래서 다시
/// 열면 이름·금액·통화·차수·참여자를 고친 그대로, 지운 줄은 지운 채로 돌아온다.
/// 저장 위치는 `DraftRepository`(`drafts.json`)이고, 저장을 마치면 화면이 지운다.
class MemoDraft {
  const MemoDraft({
    required this.sourceText,
    required this.lines,
    this.payerId,
  });

  /// 저장된 초안을 읽는다 — 모르는 필드는 버리고 아는 값만 되살린다.
  ///
  /// 줄 번호가 없거나 1보다 작은 줄은 미리보기 카드의 식별자가 될 수 없으므로 버린다.
  factory MemoDraft.fromJson(Map<String, Object?> json) {
    final List<MemoDraftLine> lines = <MemoDraftLine>[];
    for (final Map<String, Object?> row in asJsonMapList(json['lines'])) {
      final MemoDraftLine? line = MemoDraftLine.fromJson(row);
      if (line != null) {
        lines.add(line);
      }
    }
    return MemoDraft(
      sourceText: asString(json['sourceText']),
      lines: lines,
      payerId: _nullIfEmpty(json['payerId']),
    );
  }

  /// 붙여넣은 원문(입력창 글자 그대로).
  final String sourceText;

  /// 미리보기 한 줄 — 사용자가 고친 값 그대로.
  final List<MemoDraftLine> lines;

  /// 고른 결제자 id. null이면 공금.
  final String? payerId;

  /// 저장할 것이 없는 빈 초안인지 — 빈 초안은 저장하지 않고 지운다.
  bool get isEmpty =>
      sourceText.trim().isEmpty && lines.isEmpty && payerId == null;

  /// 파일에 쓰는 모양.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'sourceText': sourceText,
      if (payerId != null) 'payerId': payerId,
      'lines': <Map<String, Object?>>[
        for (final MemoDraftLine line in lines) line.toJson(),
      ],
    };
  }
}

/// 메모 미리보기 1줄 — 저장하면 지출 1건이 되는 값.
class MemoDraftLine {
  const MemoDraftLine({
    required this.lineNumber,
    required this.raw,
    required this.title,
    required this.amount,
    required this.currency,
    required this.participantIds,
    this.roundLabel,
  });

  /// 저장된 줄을 읽는다. 줄 번호가 없으면 null(카드 식별자로 쓸 수 없다).
  static MemoDraftLine? fromJson(Map<String, Object?> json) {
    final int? lineNumber = asIntOrNull(json['lineNumber']);
    if (lineNumber == null || lineNumber < 1) {
      return null;
    }
    final String currency = asString(
      json['currency'],
      fallback: CurrencyCodes.krw,
    );
    final double amount = asDoubleOrNull(json['amount']) ?? 0;
    return MemoDraftLine(
      lineNumber: lineNumber,
      raw: asString(json['raw']),
      title: asString(json['title']),
      amount: amount < 0 ? 0 : amount,
      currency: currency.isEmpty ? CurrencyCodes.krw : currency,
      roundLabel: _nullIfEmpty(json['roundLabel']),
      participantIds: asStringList(json['participantIds']),
    );
  }

  /// 원문의 줄 번호(1부터) — 미리보기 카드를 가리키는 키.
  final int lineNumber;

  /// 붙여넣은 원문 한 줄(카드 아래에 그대로 보여 준다).
  final String raw;

  /// 지출 이름.
  final String title;

  /// 금액(결제 통화 기준).
  final double amount;

  /// 결제 통화 코드.
  final String currency;

  /// 차수 라벨(`5차`). null이면 차수 없음.
  final String? roundLabel;

  /// 이 줄을 나눌 참여자 id.
  final List<String> participantIds;

  /// 파일에 쓰는 모양.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'lineNumber': lineNumber,
      'raw': raw,
      'title': title,
      'amount': amount,
      'currency': currency,
      if (roundLabel != null) 'roundLabel': roundLabel,
      'participantIds': participantIds,
    };
  }
}

/// 빈 문자열은 null로 읽는다(저장 포맷에서 `""`와 없는 값을 같이 다룬다).
String? _nullIfEmpty(Object? value) {
  if (value is! String || value.trim().isEmpty) {
    return null;
  }
  return value;
}
