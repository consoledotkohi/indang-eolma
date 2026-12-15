/// 영수증 검수 화면의 편집 상태 — 순수 Dart(Flutter 위젯 없음).
///
/// 화면은 이 객체만 고치고(`setState`), 합계·1인 금액은 항상 여기서 다시 계산한다.
/// 확정할 때 [toExpense]가 [Expense]·[ExpenseItem]으로 바꿔 준다.
library;

import '../models/models.dart';
import '../utils/exchange_rates.dart';
import 'receipt_scan_result.dart';

/// 검수 화면의 품목 1줄(편집 가능).
class ScanDraftItem {
  ScanDraftItem({
    required this.id,
    required this.name,
    required this.unitAmount,
    this.quantity = 1,
    required this.participantIds,
  });

  /// 저장된 품목 1줄을 읽는다 — 이름도 금액도 없는 빈 줄은 되살리지 않는다.
  ///
  /// [index]는 id가 비어 있을 때 새로 붙일 번호다(예전 포맷·손상된 파일 방어).
  static ScanDraftItem? fromJson(Map<String, Object?> json, {int index = 0}) {
    final String name = asString(json['name']);
    final double unitAmount = asDoubleOrNull(json['unitAmount']) ?? 0;
    if (name.trim().isEmpty && unitAmount <= 0) {
      return null;
    }
    final int quantity = asInt(json['quantity'], fallback: 1);
    final String id = asString(json['id']).trim();
    return ScanDraftItem(
      id: id.isEmpty ? 'item-restored-$index' : id,
      name: name,
      unitAmount: unitAmount < 0 ? 0 : unitAmount,
      quantity: quantity < 1 ? 1 : quantity,
      participantIds: asStringList(json['participantIds']),
    );
  }

  /// 로컬 식별자 — [ExpenseItem.id]가 된다.
  final String id;

  /// 품목 이름.
  String name;

  /// 단가(결제 통화).
  double unitAmount;

  /// 수량(1 이상).
  int quantity;

  /// 이 품목을 나눌 참여자 id 목록.
  List<String> participantIds;

  /// 이 줄 합계 = 단가 × 수량.
  double get lineAmount => unitAmount * quantity;

  /// 파일에 쓰는 모양.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'id': id,
      'name': name,
      'unitAmount': unitAmount,
      'quantity': quantity,
      'participantIds': participantIds,
    };
  }
}

/// 영수증 1장의 검수 상태.
class ScanDraft {
  ScanDraft({
    required this.storeName,
    required this.currency,
    required List<String> memberIds,
    required this.items,
    required this.roundLabel,
    this.rate,
    this.payerMemberId,
    this.itemized = true,
  }) : memberIds = List<String>.of(memberIds);

  /// 인식 결과로 검수 상태를 만든다.
  ///
  /// 품목 참여자는 기본으로 모임 인원 전원이다. [excludedLastMemberItemIds]에 든
  /// 품목만 마지막 참여자를 뺀다(시안 ③의 `현우 제외 · 2명 나눔`을 그대로 보여 주기
  /// 위한 데모용 힌트 — 프록시 응답에는 참여자 정보가 없다).
  factory ScanDraft.fromResult({
    required ReceiptScanResult result,
    required Party party,
    required String roundLabel,
    Set<String> excludedLastMemberItemIds = const <String>{},
  }) {
    final List<String> memberIds = party.memberIds;
    final List<String> withoutLast = memberIds.length <= 1
        ? memberIds
        : memberIds.sublist(0, memberIds.length - 1);
    final int stamp = DateTime.now().microsecondsSinceEpoch;

    final List<ScanDraftItem> items = <ScanDraftItem>[
      for (int i = 0; i < result.items.length; i++)
        ScanDraftItem(
          id: 'item-$stamp-$i',
          name: result.items[i].name,
          unitAmount: result.items[i].unitAmount,
          quantity: result.items[i].quantity,
          participantIds: excludedLastMemberItemIds.contains('item-$i')
              ? <String>[...withoutLast]
              : <String>[...memberIds],
        ),
    ];

    return ScanDraft(
      storeName: result.storeName,
      currency: result.currency,
      memberIds: memberIds,
      items: items,
      roundLabel: roundLabel,
      rate: rateFor(currency: result.currency, party: party),
      payerMemberId: null,
      itemized: true,
    );
  }

  /// 통화의 적용 환율 — 모임 기본값이 같은 통화면 그것, 아니면 기준 환율표.
  ///
  /// 원화면 null(환율을 쓰지 않는다).
  static double? rateFor({required String currency, required Party party}) {
    if (currency == CurrencyCodes.krw) {
      return null;
    }
    if (party.currency == currency && party.defaultExchangeRate != null) {
      return party.defaultExchangeRate;
    }
    return ExchangeRates.of(currency) ?? party.defaultExchangeRate;
  }

  /// 저장된 검수 초안을 읽는다. 되살릴 내용이 없으면 null.
  ///
  /// 참여자 id는 저장 당시 모임 인원을 담는다. 모임 인원이 그새 바뀌었으면
  /// 화면이 [syncMembers]로 지금 인원에 맞춘다.
  static ScanDraft? fromJson(Map<String, Object?> json) {
    final String storeName = asString(json['storeName']);
    final List<ScanDraftItem> items = <ScanDraftItem>[];
    final List<Map<String, Object?>> rows = asJsonMapList(json['items']);
    for (int i = 0; i < rows.length; i++) {
      final ScanDraftItem? item = ScanDraftItem.fromJson(rows[i], index: i);
      if (item != null) {
        items.add(item);
      }
    }
    if (items.isEmpty && storeName.trim().isEmpty) {
      return null;
    }
    final String currency = asString(
      json['currency'],
      fallback: CurrencyCodes.krw,
    );
    final String payerMemberId = asString(json['payerMemberId']).trim();
    return ScanDraft(
      storeName: storeName,
      currency: currency.isEmpty ? CurrencyCodes.krw : currency,
      memberIds: asStringList(json['memberIds']),
      items: items,
      roundLabel: asString(json['roundLabel']),
      rate: asDoubleOrNull(json['rate']),
      payerMemberId: payerMemberId.isEmpty ? null : payerMemberId,
      itemized: asBool(json['itemized'], fallback: true),
    );
  }

  /// 가게 이름 — 저장하면 지출명이 된다.
  String storeName;

  /// 결제 통화 코드.
  String currency;

  /// 이 모임의 참여자 id(모임 순서).
  final List<String> memberIds;

  /// 인식된 품목(편집 가능).
  final List<ScanDraftItem> items;

  /// 차수 라벨(`1차`).
  String roundLabel;

  /// 1 통화 단위당 원. 원화면 null.
  double? rate;

  /// 결제자 — null이면 공금.
  String? payerMemberId;

  /// 품목별로 나눌지. `false`면 전체 엔빵(인원수로 균등 분배).
  bool itemized;

  /// 파일에 쓰는 모양 — 다시 열면 이 값 그대로 검수 화면이 된다.
  Map<String, Object?> toJson() {
    return <String, Object?>{
      'storeName': storeName,
      'currency': currency,
      'memberIds': memberIds,
      'roundLabel': roundLabel,
      if (rate != null) 'rate': rate,
      'payerMemberId': payerMemberId,
      'itemized': itemized,
      'items': <Map<String, Object?>>[
        for (final ScanDraftItem item in items) item.toJson(),
      ],
    };
  }

  /// 저장된 초안의 참여자 id를 지금 모임 인원에 맞춘다.
  ///
  /// 초안을 저장한 뒤 인원이 빠지거나 더해졌을 수 있다. 없는 사람 id는 버리고,
  /// 품목의 참여자가 한 명도 남지 않으면 모임 전원으로 되돌린다(검수 화면에서
  /// 다시 고를 수 있게).
  void syncMembers(List<String> memberIds) {
    this.memberIds
      ..clear()
      ..addAll(memberIds);
    for (final ScanDraftItem item in items) {
      final List<String> kept = <String>[
        for (final String id in memberIds)
          if (item.participantIds.contains(id)) id,
      ];
      item.participantIds = kept.isEmpty && item.participantIds.isNotEmpty
          ? <String>[...memberIds]
          : kept;
    }
    if (payerMemberId != null && !memberIds.contains(payerMemberId)) {
      payerMemberId = null;
    }
  }

  /// 원화를 쓰는지.
  bool get isKrw => currency == CurrencyCodes.krw;

  /// 결제 통화 기준 합계 = 품목 합계.
  double get total => items.fold<double>(
    0,
    (double sum, ScanDraftItem item) => sum + item.lineAmount,
  );

  /// 적용 환율(외화일 때).
  double? get appliedRate => isKrw ? null : rate;

  /// 원화 합계 — 환율이 없으면 0.
  int get krwTotal {
    if (isKrw) {
      return total.round();
    }
    final double? applied = rate;
    if (applied == null || applied <= 0) {
      return 0;
    }
    return (total * applied).round();
  }

  /// 1인 금액(원) — 원장과 같은 방식으로 나머지를 앞 순서에 1원씩 준다.
  int get perHeadKrw => memberIds.isEmpty ? 0 : krwTotal ~/ memberIds.length;

  /// 지출 전체 참여자 — 품목 참여자의 합집합. 품목이 없으면 모임 인원 전원.
  List<String> get participantIds {
    if (!itemized) {
      return <String>[...memberIds];
    }
    final Set<String> union = <String>{};
    for (final ScanDraftItem item in items) {
      union.addAll(item.participantIds);
    }
    return <String>[
      for (final String id in memberIds)
        if (union.contains(id)) id,
    ];
  }

  /// 참여 인원 수.
  int get participantCount => participantIds.length;

  /// 저장 가능한 상태인지. 문제가 있으면 안내 문구를 돌려준다.
  String? get validationError {
    if (storeName.trim().isEmpty) {
      return '가게 이름을 적어 주세요';
    }
    if (items.isEmpty) {
      return '품목을 하나 이상 추가해 주세요';
    }
    if (total <= 0) {
      return '금액을 적어 주세요';
    }
    if (!isKrw && (rate == null || rate! <= 0)) {
      return '환율을 확인해 주세요';
    }
    if (participantIds.isEmpty) {
      return '참여자를 한 명 이상 골라 주세요';
    }
    return null;
  }

  /// 품목 이름을 바꾼다.
  void renameItem(int index, String name) {
    items[index].name = name;
  }

  /// 수량을 바꾼다(1 이상).
  void setQuantity(int index, int quantity) {
    items[index].quantity = quantity < 1 ? 1 : quantity;
  }

  /// 단가를 바꾼다(0 이상).
  void setUnitAmount(int index, double unitAmount) {
    items[index].unitAmount = unitAmount < 0 ? 0 : unitAmount;
  }

  /// 이 줄 금액(단가 × 수량)을 바꾼다 — 수량은 그대로 두고 단가를 역산한다.
  void setLineAmount(int index, double lineAmount) {
    final int quantity = items[index].quantity;
    items[index].unitAmount = lineAmount < 0 ? 0 : lineAmount / quantity;
  }

  /// 품목 참여자를 바꾼다(모임 순서 유지).
  void setItemParticipants(int index, Set<String> participantIds) {
    items[index].participantIds = <String>[
      for (final String id in memberIds)
        if (participantIds.contains(id)) id,
    ];
  }

  /// 품목을 하나 더한다 — 이름은 비우고 참여자는 전원.
  ScanDraftItem addItem({String name = ''}) {
    final ScanDraftItem item = ScanDraftItem(
      id: 'item-${DateTime.now().microsecondsSinceEpoch}-${items.length}',
      name: name,
      unitAmount: 0,
      participantIds: <String>[...memberIds],
    );
    items.add(item);
    return item;
  }

  /// 품목을 지운다.
  void removeItem(int index) {
    if (index < 0 || index >= items.length) {
      return;
    }
    items.removeAt(index);
  }

  /// 품목별 ↔ 전체 엔빵 전환. 전체 엔빵으로 돌리면 품목 참여자를 전원으로 맞춘다.
  void setItemized(bool value) {
    itemized = value;
    if (!value) {
      for (final ScanDraftItem item in items) {
        item.participantIds = <String>[...memberIds];
      }
    }
  }

  /// 통화를 바꾸고 그 통화의 환율로 다시 맞춘다(같은 통화면 환율 유지).
  void setCurrency(String next, {required Party party}) {
    if (next == currency) {
      return;
    }
    currency = next;
    rate = rateFor(currency: next, party: party);
  }

  /// 확정된 지출 — [PartyController.addExpense]에 그대로 넘긴다.
  ///
  /// 품목별이면 [Expense.items]로 품목 목록을 저장한다. 전체 엔빵이면 품목을
  /// 저장하지 않는다 — 정산 엔진은 품목이 있으면 품목 금액 비율로 나누므로,
  /// 인원수 균등 분배(전체 엔빵)와 결과가 달라지기 때문이다.
  Expense toExpense({
    required Party party,
    required String id,
    DateTime? paidAt,
  }) {
    final List<String> participants = participantIds;
    return Expense(
      id: id,
      title: storeName.trim(),
      originalAmount: total,
      currency: currency,
      rateMode: party.defaultRateMode,
      exchangeRate: appliedRate,
      roundLabel: roundLabel.trim().isEmpty ? null : roundLabel.trim(),
      paidByMemberId: payerMemberId,
      isFromPool: payerMemberId == null,
      items: itemized
          ? <ExpenseItem>[
              for (final ScanDraftItem item in items)
                ExpenseItem(
                  id: item.id,
                  name: item.name.trim().isEmpty ? '품목' : item.name.trim(),
                  originalAmount: item.lineAmount,
                  quantity: item.quantity,
                  participantIds: <String>[
                    for (final String memberId in participants)
                      if (item.participantIds.contains(memberId)) memberId,
                  ],
                ),
            ]
          : const <ExpenseItem>[],
      participantIds: participants,
      paidAt: paidAt ?? DateTime.now(),
    );
  }
}
