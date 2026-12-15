import 'currency.dart';
import 'json_utils.dart';
import 'rate_mode.dart';

/// 영수증 품목 — 기획서 v1.1 §5 「ExpenseItem」.
///
/// 한 영수증 안에서 품목마다 참여자를 따로 체크하기 위한 단위다.
/// [participantIds]가 비어 있으면 상위 [Expense.participantIds]를 상속한다.
class ExpenseItem {
  const ExpenseItem({
    required this.id,
    required this.name,
    required this.originalAmount,
    this.quantity = 1,
    this.participantIds = const <String>[],
  });

  factory ExpenseItem.fromJson(Map<String, Object?> json) {
    return ExpenseItem(
      id: asString(json['id']),
      name: asString(json['name']),
      originalAmount: asDouble(json['originalAmount']),
      quantity: asInt(json['quantity'], fallback: 1),
      participantIds: asStringList(json['participantIds']),
    );
  }

  /// 로컬 저장용 식별자.
  final String id;

  /// 품목 이름(예: 소고기 세트).
  final String name;

  /// 품목 줄 합계 금액(단가 × 수량) — 결제 통화 기준. 예: 58 CNY.
  final double originalAmount;

  /// 수량. 화면 표시용이며 금액 계산에는 [originalAmount]를 쓴다.
  final int quantity;

  /// 이 품목을 먹은 사람. 비어 있으면 상위 지출의 참여자를 그대로 쓴다.
  final List<String> participantIds;

  ExpenseItem copyWith({
    String? id,
    String? name,
    double? originalAmount,
    int? quantity,
    List<String>? participantIds,
  }) {
    return ExpenseItem(
      id: id ?? this.id,
      name: name ?? this.name,
      originalAmount: originalAmount ?? this.originalAmount,
      quantity: quantity ?? this.quantity,
      participantIds: participantIds ?? this.participantIds,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'originalAmount': originalAmount,
      'quantity': quantity,
      'participantIds': participantIds,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is ExpenseItem &&
        other.id == id &&
        other.name == name &&
        other.originalAmount == originalAmount &&
        other.quantity == quantity &&
        _sameIds(other.participantIds, participantIds);
  }

  @override
  int get hashCode =>
      Object.hash(id, name, originalAmount, quantity, participantIds.length);
}

bool _sameIds(List<String> a, List<String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}

/// 지출 1건 — 기획서 v1.1 §5 「Expense」.
///
/// 결제자는 [isFromPool]으로 두 갈래다. 공금에서 나간 지출과 개인 카드로 먼저 낸
/// 지출(총무 선결제·타 멤버 선결제)을 한 모델로 다루고, 원장 계산에서 다르게 반영한다.
class Expense {
  const Expense({
    required this.id,
    required this.title,
    required this.originalAmount,
    this.currency = CurrencyCodes.krw,
    this.rateMode = RateMode.paymentDate,
    this.exchangeRate,
    this.krwOverride,
    this.roundLabel,
    this.paidByMemberId,
    this.isFromPool = false,
    this.items = const <ExpenseItem>[],
    this.participantIds = const <String>[],
    this.paidAt,
  });

  factory Expense.fromJson(Map<String, Object?> json) {
    return Expense(
      id: asString(json['id']),
      title: asString(json['title']),
      originalAmount: asDouble(json['originalAmount']),
      currency: asString(json['currency'], fallback: CurrencyCodes.krw),
      rateMode: RateMode.parse(json['rateMode']),
      exchangeRate: asDoubleOrNull(json['exchangeRate']),
      krwOverride: asIntOrNull(json['krwOverride']),
      roundLabel: json['roundLabel'] == null
          ? null
          : asString(json['roundLabel']),
      paidByMemberId: json['paidByMemberId'] == null
          ? null
          : asString(json['paidByMemberId']),
      isFromPool: asBool(json['isFromPool']),
      items: <ExpenseItem>[
        for (final Map<String, Object?> item in asJsonMapList(json['items']))
          ExpenseItem.fromJson(item),
      ],
      participantIds: asStringList(json['participantIds']),
      paidAt: asDateTimeOrNull(json['paidAt']),
    );
  }

  /// 로컬 저장용 식별자.
  final String id;

  /// 지출 이름(예: 훠궈, 맥주집).
  final String title;

  /// 결제 통화 기준 금액. 예: 100 CNY.
  final double originalAmount;

  /// 통화 코드 — 기본 KRW. 해외 결제는 CNY·JPY·TWD·USD 등.
  final String currency;

  /// 환율 방식 — 결제일 · 정산일 · 직접 입력. 원화 지출에서는 쓰지 않는다.
  final RateMode rateMode;

  /// 이 방식에 해당하는 환율(1 단위당 원). 예: 195.0.
  ///
  /// 결제일 고정이면 기록 시점 값이 그대로 저장되고, 정산일 방식이면 비워 두고
  /// 엔진에 정산일 환율을 넘긴다.
  final double? exchangeRate;

  /// 카드 원화 청구액을 직접 넣은 경우(원). 값이 있으면 환율 계산을 덮어쓴다.
  final int? krwOverride;

  /// 차수 라벨 — `1차`, `2차`처럼 사람이 읽는 이름.
  final String? roundLabel;

  /// 개인 선결제한 사람. [isFromPool]이면 쓰지 않는다(공금에서 나감).
  final String? paidByMemberId;

  /// 공금에서 나간 지출인지. `true`면 공금 잔액에서 차감되고 부담액에는 안 들어간다.
  final bool isFromPool;

  /// 영수증 품목. 비어 있으면 [participantIds]로 균등 분배한다.
  final List<ExpenseItem> items;

  /// 지출 전체 참여자. 비어 있으면 모임 인원 전원이 참여한 것으로 본다.
  final List<String> participantIds;

  /// 결제 날짜 — 화면 표시와 결제일 환율 기록에 쓴다.
  final DateTime? paidAt;

  /// 품목별 분배 여부.
  bool get isItemized => items.isNotEmpty;

  /// [clearExchangeRate]·[clearKrwOverride]는 값을 지울 때 쓴다 — 예를 들어 카드
  /// 청구액이 있는 지출을 "정산일 환율"로 되돌리면 청구액을 지우고 환율로 계산한다.
  Expense copyWith({
    String? id,
    String? title,
    double? originalAmount,
    String? currency,
    RateMode? rateMode,
    double? exchangeRate,
    bool clearExchangeRate = false,
    int? krwOverride,
    bool clearKrwOverride = false,
    String? roundLabel,
    String? paidByMemberId,
    bool? isFromPool,
    List<ExpenseItem>? items,
    List<String>? participantIds,
    DateTime? paidAt,
  }) {
    return Expense(
      id: id ?? this.id,
      title: title ?? this.title,
      originalAmount: originalAmount ?? this.originalAmount,
      currency: currency ?? this.currency,
      rateMode: rateMode ?? this.rateMode,
      exchangeRate: clearExchangeRate
          ? null
          : (exchangeRate ?? this.exchangeRate),
      krwOverride: clearKrwOverride ? null : (krwOverride ?? this.krwOverride),
      roundLabel: roundLabel ?? this.roundLabel,
      paidByMemberId: paidByMemberId ?? this.paidByMemberId,
      isFromPool: isFromPool ?? this.isFromPool,
      items: items ?? this.items,
      participantIds: participantIds ?? this.participantIds,
      paidAt: paidAt ?? this.paidAt,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'originalAmount': originalAmount,
      'currency': currency,
      'rateMode': rateMode.json,
      if (exchangeRate != null) 'exchangeRate': exchangeRate,
      if (krwOverride != null) 'krwOverride': krwOverride,
      if (roundLabel != null) 'roundLabel': roundLabel,
      if (paidByMemberId != null) 'paidByMemberId': paidByMemberId,
      'isFromPool': isFromPool,
      if (items.isNotEmpty)
        'items': <Map<String, Object?>>[
          for (final ExpenseItem item in items) item.toJson(),
        ],
      'participantIds': participantIds,
      if (paidAt != null) 'paidAt': dateTimeToJson(paidAt),
    };
  }

  @override
  bool operator ==(Object other) {
    return other is Expense &&
        other.id == id &&
        other.title == title &&
        other.originalAmount == originalAmount &&
        other.currency == currency &&
        other.rateMode == rateMode &&
        other.exchangeRate == exchangeRate &&
        other.krwOverride == krwOverride &&
        other.roundLabel == roundLabel &&
        other.paidByMemberId == paidByMemberId &&
        other.isFromPool == isFromPool &&
        other.paidAt == paidAt &&
        _sameItems(other.items, items) &&
        _sameIds(other.participantIds, participantIds);
  }

  @override
  int get hashCode => Object.hash(
    id,
    title,
    originalAmount,
    currency,
    rateMode,
    exchangeRate,
    krwOverride,
    isFromPool,
    items.length,
  );

  @override
  String toString() =>
      'Expense($id, $title, $originalAmount $currency, pool: $isFromPool)';
}

bool _sameItems(List<ExpenseItem> a, List<ExpenseItem> b) {
  if (a.length != b.length) {
    return false;
  }
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
