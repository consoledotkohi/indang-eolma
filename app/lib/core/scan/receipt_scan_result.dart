/// 영수증 인식 결과 — 프록시(Gemini Vision)가 돌려주는 JSON의 정규화된 모델.
///
/// 순수 Dart라 `dart test`로도 그대로 검증할 수 있다. 화면은 이 모델을
/// `ScanDraft`로 옮겨 편집하고, 확정할 때 [Expense]·[ExpenseItem]으로 저장한다.
library;

import '../models/currency.dart';
import '../models/json_utils.dart';

/// 영수증의 품목 1줄 — 이름 · 수량 · 단가.
class ReceiptScanItem {
  const ReceiptScanItem({
    required this.name,
    required this.unitAmount,
    this.quantity = 1,
  });

  /// 프록시 응답의 품목 한 줄을 읽는다. 이름·수량·단가의 키 이름이 조금씩 달라도
  /// 받아 주도록 별칭을 둔다(`qty`, `quantity` / `amount`, `unitAmount`, `price`).
  factory ReceiptScanItem.fromJson(Map<String, Object?> json) {
    final Object? rawName = json['name'] ?? json['title'] ?? json['item'];
    final String name = rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : '품목';
    final Object? rawQuantity =
        json['quantity'] ?? json['qty'] ?? json['count'];
    final num? quantity = rawQuantity is num
        ? rawQuantity
        : (rawQuantity is String ? num.tryParse(rawQuantity) : null);
    final Object? rawAmount =
        json['unitAmount'] ??
        json['amount'] ??
        json['price'] ??
        json['unitPrice'];
    final num? amount = rawAmount is num
        ? rawAmount
        : (rawAmount is String
              ? num.tryParse(rawAmount.replaceAll(',', ''))
              : null);

    return ReceiptScanItem(
      name: name,
      unitAmount: (amount ?? 0).toDouble() < 0 ? 0 : (amount ?? 0).toDouble(),
      quantity: quantity == null || quantity < 1 ? 1 : quantity.round(),
    );
  }

  /// 품목 이름(예: 소고기 세트).
  final String name;

  /// 단가 — 결제 통화 기준. 예: 58 CNY.
  final double unitAmount;

  /// 수량. 1 이상.
  final int quantity;

  /// 이 줄의 합계 = 단가 × 수량.
  double get lineAmount => unitAmount * quantity;

  ReceiptScanItem copyWith({String? name, double? unitAmount, int? quantity}) {
    return ReceiptScanItem(
      name: name ?? this.name,
      unitAmount: unitAmount ?? this.unitAmount,
      quantity: quantity ?? this.quantity,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'name': name,
      'quantity': quantity,
      'unitAmount': unitAmount,
    };
  }
}

/// 영수증 1장의 인식 결과.
class ReceiptScanResult {
  const ReceiptScanResult({
    required this.storeName,
    required this.currency,
    required this.items,
    required this.totalAmount,
    this.confidence,
    this.isDemo = false,
    this.rateLimit,
  });

  /// 프록시 응답(JSON)을 정규화한다.
  ///
  /// - `storeName`이 비면 `영수증`, `currency`가 ISO-4217 꼴이 아니면 [fallbackCurrency].
  /// - `totalAmount`가 없거나 0 이하이면 품목 합계로 채운다.
  /// - `confidence`는 0~1로 자른다(없으면 null).
  factory ReceiptScanResult.fromJson(
    Map<String, Object?> json, {
    String fallbackCurrency = CurrencyCodes.krw,
    bool isDemo = false,
  }) {
    final Object? rawStore =
        json['storeName'] ?? json['store'] ?? json['merchant'];
    final String storeName = rawStore is String && rawStore.trim().isNotEmpty
        ? rawStore.trim()
        : '영수증';

    final String currency = _normalizeCurrency(
      json['currency'],
      fallback: fallbackCurrency,
    );

    final List<ReceiptScanItem> items = <ReceiptScanItem>[
      for (final Map<String, Object?> item in _asMapList(json['items']))
        ReceiptScanItem.fromJson(item),
    ];

    final Object? rawTotal = json['totalAmount'] ?? json['total'];
    final num? total = rawTotal is num
        ? rawTotal
        : (rawTotal is String
              ? num.tryParse(rawTotal.replaceAll(',', ''))
              : null);
    final double itemSum = items.fold<double>(
      0,
      (double sum, ReceiptScanItem item) => sum + item.lineAmount,
    );

    final Object? rawConfidence = json['confidence'];
    final num? confidence = rawConfidence is num ? rawConfidence : null;

    return ReceiptScanResult(
      storeName: storeName,
      currency: currency,
      items: items,
      totalAmount: total != null && total > 0 ? total.toDouble() : itemSum,
      confidence: confidence?.clamp(0, 1).toDouble(),
      isDemo: isDemo,
      rateLimit: ReceiptRateLimit.tryParse(
        json['rateLimit'] ?? json['rate_limit'],
      ),
    );
  }

  /// 가게 이름(사용자가 화면에서 고칠 수 있다 — 지출명이 된다).
  final String storeName;

  /// 결제 통화 코드(ISO-4217).
  final String currency;

  /// 인식된 품목.
  final List<ReceiptScanItem> items;

  /// 영수증에 찍힌 결제 총액 — 결제 통화 기준.
  final double totalAmount;

  /// Gemini가 함께 준 신뢰도(0~1). 없으면 null.
  final double? confidence;

  /// 프록시가 설정되지 않았을 때 쓴 시안용 샘플인지.
  final bool isDemo;

  /// 프록시가 알려 준 오늘 남은 스캔 횟수. 응답에 없으면 null.
  final ReceiptRateLimit? rateLimit;

  /// 품목 합계 — 사용자가 품목을 고치면 이 값이 합계가 된다.
  double get itemTotal => items.fold<double>(
    0,
    (double sum, ReceiptScanItem item) => sum + item.lineAmount,
  );

  /// 품목 수.
  int get itemCount => items.length;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'storeName': storeName,
      'currency': currency,
      'items': <Map<String, Object?>>[
        for (final ReceiptScanItem item in items) item.toJson(),
      ],
      'totalAmount': totalAmount,
      if (confidence != null) 'confidence': confidence,
      if (rateLimit != null) 'rateLimit': rateLimit!.toJson(),
    };
  }
}

/// 프록시가 알려 준 1일 스캔 한도와 오늘 남은 횟수 — 앱 배지의 기준.
///
/// 워커는 성공(200)과 한도 초과(429) 응답 모두에 같은 모양으로 담아 준다.
class ReceiptRateLimit {
  const ReceiptRateLimit({
    required this.limit,
    required this.remaining,
    this.resetSeconds,
  });

  /// 응답의 `rateLimit`을 읽는다. 모양이 다르면 null(배지는 앱이 센 값을 쓴다).
  static ReceiptRateLimit? tryParse(Object? raw) {
    if (raw is! Map<Object?, Object?>) {
      return null;
    }
    final Map<String, Object?> json = <String, Object?>{
      for (final MapEntry<Object?, Object?> entry in raw.entries)
        if (entry.key is String) entry.key! as String: entry.value,
    };
    final int limit = asInt(json['limit'], fallback: 0);
    final int remaining = asInt(json['remaining'], fallback: -1);
    if (limit <= 0 || remaining < 0) {
      return null;
    }
    return ReceiptRateLimit(
      limit: limit,
      remaining: remaining.clamp(0, limit),
      resetSeconds: asIntOrNull(json['resetSeconds']),
    );
  }

  /// 하루 한도.
  final int limit;

  /// 오늘 남은 횟수.
  final int remaining;

  /// 한도가 초기화되기까지 남은 초.
  final int? resetSeconds;

  Map<String, Object?> toJson() => <String, Object?>{
    'limit': limit,
    'remaining': remaining,
    if (resetSeconds != null) 'resetSeconds': resetSeconds,
  };

  @override
  bool operator ==(Object other) =>
      other is ReceiptRateLimit &&
      other.limit == limit &&
      other.remaining == remaining &&
      other.resetSeconds == resetSeconds;

  @override
  int get hashCode => Object.hash(limit, remaining, resetSeconds);
}

/// 통화 코드 정규화 — 대문자 3글자만 받는다.
String _normalizeCurrency(Object? raw, {required String fallback}) {
  if (raw is String) {
    final String code = raw.trim().toUpperCase();
    if (RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
      return code;
    }
  }
  return fallback;
}

/// JSON 배열(맵 목록)을 안전하게 읽는다.
List<Map<String, Object?>> _asMapList(Object? raw) {
  if (raw is! List<Object?>) {
    return const <Map<String, Object?>>[];
  }
  return <Map<String, Object?>>[
    for (final Object? entry in raw)
      if (entry is Map<Object?, Object?>)
        <String, Object?>{
          for (final MapEntry<Object?, Object?> pair in entry.entries)
            if (pair.key is String) pair.key! as String: pair.value,
        },
  ];
}
