import 'json_utils.dart';
import 'rate_mode.dart';
import 'rounding_unit.dart';

/// 참여자 1명의 원장 — 기획서 v1.1 §6 「Spend − Paid = Net」.
///
/// 부호 규칙은 화면 문구와 같다. [netKrw]가 양수면 **받을 돈**, 음수면 **보낼 돈**이다.
/// (기획서 예시 표는 총무 쪽에서 `Spend − Paid`로 적어 −1,300을 "받음"으로 표시하는데,
/// 같은 값을 부호만 뒤집은 것이다.)
class MemberBalance {
  const MemberBalance({
    required this.memberId,
    required this.spentKrw,
    required this.paidKrw,
    required this.exactNetKrw,
    required this.netKrw,
  });

  factory MemberBalance.fromJson(Map<String, Object?> json) {
    final int exactNet = asInt(json['exactNetKrw']);
    return MemberBalance(
      memberId: asString(json['memberId']),
      spentKrw: asInt(json['spentKrw']),
      paidKrw: asInt(json['paidKrw']),
      exactNetKrw: exactNet,
      netKrw: asInt(json['netKrw'], fallback: exactNet),
    );
  }

  /// 참여자 id.
  final String memberId;

  /// 실제 소비(부담) 금액 — 참여한 지출·품목을 나눈 몫의 합(원, 1원 단위).
  final int spentKrw;

  /// 선지출 금액 — 낸 공금 + 개인 카드로 먼저 낸 금액. 총무는 잔여 공금(또는 대납)이
  /// 여기서 조정되어 음수가 될 수 있다(공금을 들고 있는 만큼 부담이 적다).
  final int paidKrw;

  /// 절사 전 순정산액(원) = [paidKrw] − [spentKrw]. 합계는 항상 0.
  final int exactNetKrw;

  /// 화면·송금에 쓰는 순정산액(원). 절사 단위가 1원이면 [exactNetKrw]와 같다.
  final int netKrw;

  /// 절사로 조정된 금액(원) = [netKrw] − [exactNetKrw]. 절사 차액은 총무가 흡수한다.
  int get roundingAdjustmentKrw => netKrw - exactNetKrw;

  /// 받을 돈이 있는지.
  bool get isReceiving => netKrw > 0;

  /// 보낼 돈이 있는지.
  bool get isSending => netKrw < 0;

  /// 정산이 끝난(주고받을 것이 없는) 사람인지.
  bool get isSettled => netKrw == 0;

  MemberBalance copyWith({
    String? memberId,
    int? spentKrw,
    int? paidKrw,
    int? exactNetKrw,
    int? netKrw,
  }) {
    return MemberBalance(
      memberId: memberId ?? this.memberId,
      spentKrw: spentKrw ?? this.spentKrw,
      paidKrw: paidKrw ?? this.paidKrw,
      exactNetKrw: exactNetKrw ?? this.exactNetKrw,
      netKrw: netKrw ?? this.netKrw,
    );
  }

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'memberId': memberId,
      'spentKrw': spentKrw,
      'paidKrw': paidKrw,
      'exactNetKrw': exactNetKrw,
      'netKrw': netKrw,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is MemberBalance &&
        other.memberId == memberId &&
        other.spentKrw == spentKrw &&
        other.paidKrw == paidKrw &&
        other.exactNetKrw == exactNetKrw &&
        other.netKrw == netKrw;
  }

  @override
  int get hashCode =>
      Object.hash(memberId, spentKrw, paidKrw, exactNetKrw, netKrw);

  @override
  String toString() =>
      'MemberBalance($memberId, spent: $spentKrw, paid: $paidKrw, net: $netKrw)';
}

/// 송금 1건 — 받는 사람·보내는 사람·금액만 남긴 최소 이체.
class Transfer {
  const Transfer({
    required this.fromMemberId,
    required this.toMemberId,
    required this.amountKrw,
  });

  factory Transfer.fromJson(Map<String, Object?> json) {
    return Transfer(
      fromMemberId: asString(json['fromMemberId']),
      toMemberId: asString(json['toMemberId']),
      amountKrw: asInt(json['amountKrw']),
    );
  }

  /// 보내는 사람(순정산액 음수).
  final String fromMemberId;

  /// 받는 사람(순정산액 양수).
  final String toMemberId;

  /// 보낼 금액(원).
  final int amountKrw;

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'fromMemberId': fromMemberId,
      'toMemberId': toMemberId,
      'amountKrw': amountKrw,
    };
  }

  @override
  bool operator ==(Object other) {
    return other is Transfer &&
        other.fromMemberId == fromMemberId &&
        other.toMemberId == toMemberId &&
        other.amountKrw == amountKrw;
  }

  @override
  int get hashCode => Object.hash(fromMemberId, toMemberId, amountKrw);

  @override
  String toString() => 'Transfer($fromMemberId → $toMemberId, $amountKrw원)';
}

/// 모임 1건의 정산 결과 — 화면 ③·⑤와 영수증 카드가 그대로 읽는 값.
///
/// 불변 스냅샷이라 정산 완료 후 저장해 두면 나중에 같은 영수증을 다시 그릴 수 있다.
class SettlementResult {
  const SettlementResult({
    required this.totalSpentKrw,
    required this.averagePerHeadKrw,
    required this.pooledFundKrw,
    required this.poolSpentKrw,
    required this.remainingPoolKrw,
    required this.roundingUnit,
    required this.balances,
    required this.transfers,
    required this.hasEstimatedExchange,
    required this.krwByExpenseId,
    required this.krwByItemId,
    required this.estimatedExpenseIds,
    required this.rateModeCounts,
  });

  factory SettlementResult.fromJson(Map<String, Object?> json) {
    final Map<String, int> krwByExpense = <String, int>{};
    asJsonMap(json['krwByExpenseId']).forEach((String key, Object? value) {
      krwByExpense[key] = asInt(value);
    });
    final Map<String, int> krwByItem = <String, int>{};
    asJsonMap(json['krwByItemId']).forEach((String key, Object? value) {
      krwByItem[key] = asInt(value);
    });
    final Map<RateMode, int> modeCounts = <RateMode, int>{};
    asJsonMap(json['rateModeCounts']).forEach((String key, Object? value) {
      final RateMode? mode = RateMode.tryParse(key);
      if (mode != null) {
        modeCounts[mode] = asInt(value);
      }
    });

    return SettlementResult(
      totalSpentKrw: asInt(json['totalSpentKrw']),
      averagePerHeadKrw: asInt(json['averagePerHeadKrw']),
      pooledFundKrw: asInt(json['pooledFundKrw']),
      poolSpentKrw: asInt(json['poolSpentKrw']),
      remainingPoolKrw: asInt(json['remainingPoolKrw']),
      roundingUnit: RoundingUnit.parse(json['roundingUnit']),
      balances: <MemberBalance>[
        for (final Map<String, Object?> balance in asJsonMapList(
          json['balances'],
        ))
          MemberBalance.fromJson(balance),
      ],
      transfers: <Transfer>[
        for (final Map<String, Object?> transfer in asJsonMapList(
          json['transfers'],
        ))
          Transfer.fromJson(transfer),
      ],
      hasEstimatedExchange: asBool(json['hasEstimatedExchange']),
      krwByExpenseId: krwByExpense,
      krwByItemId: krwByItem,
      estimatedExpenseIds: asStringList(json['estimatedExpenseIds']).toSet(),
      rateModeCounts: modeCounts,
    );
  }

  /// 총 지출(원) — 모임 ③·⑤ 상단과 영수증 카드의 총액.
  final int totalSpentKrw;

  /// 1인 평균(원) — 총 지출 ÷ 인원(반올림).
  final int averagePerHeadKrw;

  /// 걷은 공금 총액(원).
  final int pooledFundKrw;

  /// 공금에서 나간 지출 합계(원).
  final int poolSpentKrw;

  /// 잔여 공금(원) = 걷은 공금 − 공금 결제 합.
  ///
  /// 양수면 총무가 현금을 들고 있어 정산에서 돌려줄 돈이 있고,
  /// 음수면 총무가 그만큼 개인 돈으로 대납했다.
  final int remainingPoolKrw;

  /// 적용한 절사 단위.
  final RoundingUnit roundingUnit;

  /// 참여자별 원장(모임 인원 순서 유지).
  final List<MemberBalance> balances;

  /// 최소 송금 목록.
  final List<Transfer> transfers;

  /// 추정 환율(결제일·정산일 환율)로 계산한 지출이 하나라도 있는지.
  /// 카드 청구액([Expense.krwOverride])으로 덮은 지출은 추정이 아니다.
  final bool hasEstimatedExchange;

  /// 지출 id → 원화 환산 금액(원).
  final Map<String, int> krwByExpenseId;

  /// 품목 id → 품목 원화 금액(원).
  final Map<String, int> krwByItemId;

  /// 추정 환율로 계산한 지출 id 목록 — "추정" 배지를 붙일 곳.
  final Set<String> estimatedExpenseIds;

  /// 적용 환율 방식별 지출 건수 — "결제일 2건 · 정산일 1건 · 청구액 1건" 요약.
  final Map<RateMode, int> rateModeCounts;

  /// 잔액 합계(원) — 항상 0이어야 하는 검증값.
  int get balanceSumKrw {
    int sum = 0;
    for (final MemberBalance balance in balances) {
      sum += balance.netKrw;
    }
    return sum;
  }

  /// 정산 후 잔액 합계가 0원인지(불변식).
  bool get isBalanced => balanceSumKrw == 0;

  /// 보낼 돈이 있는 사람 수.
  int get sendingCount =>
      balances.where((MemberBalance b) => b.isSending).length;

  /// 받을 돈이 있는 사람 수.
  int get receivingCount =>
      balances.where((MemberBalance b) => b.isReceiving).length;

  /// id로 참여자 원장을 찾는다. 없으면 null.
  MemberBalance? balanceOf(String memberId) {
    for (final MemberBalance balance in balances) {
      if (balance.memberId == memberId) {
        return balance;
      }
    }
    return null;
  }

  /// 지출 1건의 원화 금액(원). 없으면 null.
  int? krwOfExpense(String expenseId) => krwByExpenseId[expenseId];

  /// 추정 환율로 계산한 지출인지.
  bool isEstimatedExpense(String expenseId) =>
      estimatedExpenseIds.contains(expenseId);

  Map<String, Object?> toJson() {
    return <String, Object?>{
      'totalSpentKrw': totalSpentKrw,
      'averagePerHeadKrw': averagePerHeadKrw,
      'pooledFundKrw': pooledFundKrw,
      'poolSpentKrw': poolSpentKrw,
      'remainingPoolKrw': remainingPoolKrw,
      'roundingUnit': roundingUnit.json,
      'balances': <Map<String, Object?>>[
        for (final MemberBalance balance in balances) balance.toJson(),
      ],
      'transfers': <Map<String, Object?>>[
        for (final Transfer transfer in transfers) transfer.toJson(),
      ],
      'hasEstimatedExchange': hasEstimatedExchange,
      'krwByExpenseId': krwByExpenseId,
      'krwByItemId': krwByItemId,
      'estimatedExpenseIds': estimatedExpenseIds.toList(),
      'rateModeCounts': <String, int>{
        for (final MapEntry<RateMode, int> entry in rateModeCounts.entries)
          entry.key.json: entry.value,
      },
    };
  }

  @override
  String toString() =>
      'SettlementResult(total: $totalSpentKrw, transfers: ${transfers.length}건, '
      '합계: $balanceSumKrw)';
}
