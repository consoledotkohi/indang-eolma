import 'dart:math' as math;

import '../models/models.dart';

/// 정산 엔진 — 화면·저장소와 분리된 순수 함수.
///
/// 기획서 v1.1 §6 「정산 · 환율 로직」의 4단계를 그대로 구현한다.
///
/// ```
/// Paidᵢ − Spendᵢ = Netᵢ        Σ Netᵢ = 0
/// Net > 0 이면 받을 돈, Net < 0 이면 보낼 돈
/// ```
///
/// 기획서 §6의 표는 총무 쪽에서 `Spend − Paid`로 적어 −1,300을 "받음"으로 보여 주는데,
/// 같은 값을 부호만 뒤집은 것이다(화면에 "받음/보냄"을 그대로 적기 위해 이쪽 부호를 쓴다).
///
/// 1. **Spend** — 지출마다 환율 방식(①결제일 ②정산일 ③직접 입력/청구액)으로 원화
///    환산하고, 품목별이면 품목 금액 비율로, 아니면 참여자 수로 나눠 합산한다.
/// 2. **Paid** — 낸 공금 + 개인 카드 선결제(총무·타 멤버 모두).
/// 3. **총무 잔여 현금 보정** — `Remain = 걷은 공금 − 공금 결제 합`. 남은 현금은
///    총무가 들고 있으므로 총무의 Paid에서 차감한다. 공금이 모자라면 Remain이 음수가
///    되어 총무의 Paid가 그만큼 늘어난다(= 부족분 대납).
/// 4. **순액 정산** — 절사 단위를 적용한 뒤 최소 송금 목록을 만든다.
///
/// 어떤 입력에서도 `sum(spentKrw) == 총 지출`, `sum(netKrw) == 0`을 보장한다.
/// 나누어떨어지지 않는 잔여 원은 "최대 잔여법"으로 앞 순서 참여자부터 1원씩 받고,
/// 절사(10·100원) 차액은 총무가 흡수한다.
abstract final class SettlementEngine {
  /// 모임을 정산한다.
  ///
  /// [expenses]를 생략하면 [Party.expenses]로 계산한다.
  /// [paymentRates]·[settlementRates]는 통화 코드 → 환율(1 단위당 원)이며,
  /// 지출에 저장된 환율([Expense.exchangeRate])이 있으면 그 값이 우선한다.
  /// 단, 정산일 방식은 "정산하는 날 환율"이므로 [settlementRates]가 우선한다.
  /// [roundingUnit]을 생략하면 [Party.roundingUnit]을 쓴다.
  static SettlementResult calculate({
    required Party party,
    List<Expense>? expenses,
    Map<String, double> paymentRates = const <String, double>{},
    Map<String, double> settlementRates = const <String, double>{},
    RoundingUnit? roundingUnit,
  }) {
    final List<Expense> targets = expenses ?? party.expenses;
    final List<String> memberIds = party.memberIds;
    final Set<String> known = memberIds.toSet();

    final Map<String, int> spent = <String, int>{
      for (final String id in memberIds) id: 0,
    };
    final Map<String, int> paid = <String, int>{
      for (final String id in memberIds) id: 0,
    };

    final Map<String, int> krwByExpenseId = <String, int>{};
    final Map<String, int> krwByItemId = <String, int>{};
    final Set<String> estimatedExpenseIds = <String>{};
    final Map<RateMode, int> rateModeCounts = <RateMode, int>{};

    int totalSpent = 0;
    int poolSpent = 0;

    for (final Expense expense in targets) {
      final _Converted converted = _convert(
        expense,
        party,
        paymentRates,
        settlementRates,
      );
      krwByExpenseId[expense.id] = converted.krw;
      totalSpent += converted.krw;
      if (converted.estimated) {
        estimatedExpenseIds.add(expense.id);
      }
      rateModeCounts[converted.appliedMode] =
          (rateModeCounts[converted.appliedMode] ?? 0) + 1;
      if (expense.isFromPool) {
        poolSpent += converted.krw;
      } else {
        final String? payerId = expense.paidByMemberId;
        if (payerId == null) {
          throw ArgumentError.value(
            expense.id,
            'paidByMemberId',
            '공금이 아닌 지출에는 결제자(paidByMemberId)가 필요합니다.',
          );
        }
        if (!known.contains(payerId)) {
          throw ArgumentError.value(
            payerId,
            'paidByMemberId',
            '모임 인원에 없는 결제자입니다.',
          );
        }
        paid[payerId] = (paid[payerId] ?? 0) + converted.krw;
      }

      // ── 참여자별 부담 배분 ──────────────────────────────────────────
      final List<String> expenseParticipants = _participants(
        expense.participantIds,
        memberIds,
        known,
        field: 'participantIds',
      );

      if (expense.isItemized) {
        final List<double> weights = <double>[
          for (final ExpenseItem item in expense.items) item.originalAmount,
        ];
        final List<int> itemKrw = splitByWeights(converted.krw, weights);
        for (int i = 0; i < expense.items.length; i++) {
          final ExpenseItem item = expense.items[i];
          krwByItemId[item.id] = itemKrw[i];
          final List<String> itemParticipants = _participants(
            item.participantIds,
            expenseParticipants,
            known,
            field: 'items[${item.id}].participantIds',
          );
          final List<int> shares = splitEvenly(
            itemKrw[i],
            itemParticipants.length,
          );
          for (int j = 0; j < itemParticipants.length; j++) {
            final String id = itemParticipants[j];
            spent[id] = (spent[id] ?? 0) + shares[j];
          }
        }
      } else {
        final List<int> shares = splitEvenly(
          converted.krw,
          expenseParticipants.length,
        );
        for (int i = 0; i < expenseParticipants.length; i++) {
          final String id = expenseParticipants[i];
          spent[id] = (spent[id] ?? 0) + shares[i];
        }
      }
    }

    // ── 공금 납부와 총무 잔여 현금 보정 ────────────────────────────────
    final Map<String, int> poolPaid = _poolContributions(party);
    int poolTotal = 0;
    poolPaid.forEach((String id, int amount) {
      paid[id] = (paid[id] ?? 0) + amount;
      poolTotal += amount;
    });

    final int remainingPool = poolTotal - poolSpent;
    final String? leaderId = _leaderId(party);
    if (leaderId != null) {
      // 남은 공금은 총무가 현금으로 들고 있다 → 총무의 선지출에서 빼 준다.
      // 공금이 모자랐다면(음수) 총무가 개인 돈으로 대납한 것이므로 더해 준다.
      paid[leaderId] = (paid[leaderId] ?? 0) - remainingPool;
    }

    // ── 순액 정산 + 절사 ─────────────────────────────────────────────
    final RoundingUnit unit = roundingUnit ?? party.roundingUnit;
    final List<MemberBalance> balances = <MemberBalance>[
      for (final Member member in party.members)
        MemberBalance(
          memberId: member.id,
          spentKrw: spent[member.id] ?? 0,
          paidKrw: paid[member.id] ?? 0,
          exactNetKrw: (paid[member.id] ?? 0) - (spent[member.id] ?? 0),
          netKrw: unit.round((paid[member.id] ?? 0) - (spent[member.id] ?? 0)),
        ),
    ];

    final List<MemberBalance> rounded = _absorbRounding(
      balances,
      unit,
      leaderId,
    );

    final SettlementResult result = SettlementResult(
      totalSpentKrw: totalSpent,
      averagePerHeadKrw: memberIds.isEmpty
          ? 0
          : (totalSpent / memberIds.length).round(),
      pooledFundKrw: party.poolTotalKrw,
      poolSpentKrw: poolSpent,
      remainingPoolKrw: remainingPool,
      roundingUnit: unit,
      balances: rounded,
      transfers: minimizeTransfers(rounded),
      hasEstimatedExchange: estimatedExpenseIds.isNotEmpty,
      krwByExpenseId: krwByExpenseId,
      krwByItemId: krwByItemId,
      estimatedExpenseIds: estimatedExpenseIds,
      rateModeCounts: rateModeCounts,
    );

    assert(
      result.balanceSumKrw == 0,
      '정산 합계는 항상 0원이어야 합니다: ${result.balanceSumKrw}',
    );
    return result;
  }

  /// 지출 1건의 원화 금액(원)을 미리 보여 준다(지출 추가 화면 ④의 합계).
  ///
  /// 원장을 계산하지 않고 환산만 하므로, 저장 전 미리보기에 그대로 쓸 수 있다.
  static int convertToKrw({
    required Expense expense,
    required Party party,
    Map<String, double> paymentRates = const <String, double>{},
    Map<String, double> settlementRates = const <String, double>{},
  }) {
    return _convert(expense, party, paymentRates, settlementRates).krw;
  }

  /// 지출 1건에 적용되는 환율(1 단위당 원) — [calculate]와 같은 해석 규칙을 쓴다.
  ///
  /// 화면이 카드에 `1 CNY = 198.00원`을 그대로 적기 위한 값이다. 원화 지출이나
  /// 카드 청구액([Expense.krwOverride])으로 덮은 지출은 환율을 쓰지 않으므로 null.
  static double? resolveRate({
    required Expense expense,
    required Party party,
    Map<String, double> paymentRates = const <String, double>{},
    Map<String, double> settlementRates = const <String, double>{},
  }) {
    if (expense.krwOverride != null || expense.currency == CurrencyCodes.krw) {
      return null;
    }
    return _resolveRate(expense, party, paymentRates, settlementRates);
  }

  /// [total]원을 [count]명에게 균등 분배한다. 잔여 원은 앞 순서부터 1원씩 더 준다.
  ///
  /// 예) 10,000원 ÷ 3명 → `[3334, 3333, 3333]` (합계 10,000).
  static List<int> splitEvenly(int total, int count) {
    if (count <= 0) {
      return const <int>[];
    }
    final int base = total ~/ count;
    final int remainder = total % count;
    return <int>[
      for (int i = 0; i < count; i++) base + (i < remainder ? 1 : 0),
    ];
  }

  /// [total]원을 [weights] 비율로 나눈다(최대 잔여법).
  ///
  /// 품목별 더치페이에서 품목 금액 비율로 세금·봉사료까지 자동 배분하기 위한 함수다.
  /// 나누어떨어지지 않는 잔여 원은 소수부가 큰 품목부터, 같으면 앞 순서부터 받는다.
  /// 결과 합계는 항상 [total]과 같다.
  static List<int> splitByWeights(int total, List<double> weights) {
    if (weights.isEmpty) {
      return const <int>[];
    }
    double weightSum = 0;
    for (final double weight in weights) {
      weightSum += weight;
    }
    if (weightSum <= 0) {
      return splitEvenly(total, weights.length);
    }

    final List<int> out = <int>[];
    final List<double> fractions = <double>[];
    int assigned = 0;
    for (final double weight in weights) {
      final double exact = total * weight / weightSum;
      final int base = exact.floor();
      out.add(base);
      fractions.add(exact - base);
      assigned += base;
    }

    final List<int> order = <int>[for (int i = 0; i < weights.length; i++) i];
    order.sort((int a, int b) {
      final int byFraction = fractions[b].compareTo(fractions[a]);
      return byFraction != 0 ? byFraction : a.compareTo(b);
    });

    int left = total - assigned;
    int cursor = 0;
    while (left > 0) {
      out[order[cursor % order.length]] += 1;
      left -= 1;
      cursor += 1;
    }
    // 부동소수 오차로 1원 넘게 배정된 경우(실무에서 거의 없음) 되돌린다.
    while (left < 0) {
      out[order.last] -= 1;
      left += 1;
    }
    return out;
  }

  /// 받을 사람(+)과 보낼 사람(−)을 큰 금액 순으로 맞붙여 최소 이체 목록을 만든다.
  ///
  /// 탐욕적 정산(Greedy Debt Simplification) — 남은 금액이 큰 사람부터 서로 채우므로
  /// 이체 건수는 (순액이 0이 아닌 사람 수 − 1)을 넘지 않는다. 금액이 같으면 모임
  /// 순서가 앞선 사람을 먼저 쓴다(같은 입력이면 언제나 같은 결과).
  static List<Transfer> minimizeTransfers(List<MemberBalance> balances) {
    final List<_Pending> debtors = <_Pending>[];
    final List<_Pending> creditors = <_Pending>[];
    for (int i = 0; i < balances.length; i++) {
      final MemberBalance balance = balances[i];
      if (balance.netKrw < 0) {
        debtors.add(_Pending(balance.memberId, i, -balance.netKrw));
      } else if (balance.netKrw > 0) {
        creditors.add(_Pending(balance.memberId, i, balance.netKrw));
      }
    }

    int byAmount(_Pending a, _Pending b) {
      final int byValue = b.amount.compareTo(a.amount);
      return byValue != 0 ? byValue : a.order.compareTo(b.order);
    }

    debtors.sort(byAmount);
    creditors.sort(byAmount);

    final List<Transfer> transfers = <Transfer>[];
    int i = 0;
    int j = 0;
    while (i < debtors.length && j < creditors.length) {
      final int amount = math.min(debtors[i].amount, creditors[j].amount);
      if (amount > 0) {
        transfers.add(
          Transfer(
            fromMemberId: debtors[i].memberId,
            toMemberId: creditors[j].memberId,
            amountKrw: amount,
          ),
        );
        debtors[i].amount -= amount;
        creditors[j].amount -= amount;
      }
      if (debtors[i].amount == 0) {
        i++;
      }
      if (creditors[j].amount == 0) {
        j++;
      }
    }
    return transfers;
  }

  // ── 내부 ───────────────────────────────────────────────────────────

  /// 절사 차액을 총무에게 몰아 합계 0원을 유지한다.
  static List<MemberBalance> _absorbRounding(
    List<MemberBalance> balances,
    RoundingUnit unit,
    String? leaderId,
  ) {
    if (unit.unit == 1) {
      return balances;
    }
    int residual = 0;
    for (final MemberBalance balance in balances) {
      residual += balance.netKrw;
    }
    if (residual == 0) {
      return balances;
    }

    // 총무가 흡수한다. 총무가 없으면 원장에서 가장 많이 낸 사람이 흡수한다.
    int target = -1;
    for (int i = 0; i < balances.length; i++) {
      if (balances[i].memberId == leaderId) {
        target = i;
        break;
      }
    }
    if (target < 0) {
      for (int i = 0; i < balances.length; i++) {
        if (target < 0 || balances[i].paidKrw > balances[target].paidKrw) {
          target = i;
        }
      }
    }
    if (target < 0) {
      return balances;
    }

    final List<MemberBalance> out = <MemberBalance>[...balances];
    final MemberBalance leader = out[target];
    out[target] = leader.copyWith(netKrw: leader.netKrw - residual);
    return out;
  }

  /// 지출 1건을 원화로 환산한다.
  static _Converted _convert(
    Expense expense,
    Party party,
    Map<String, double> paymentRates,
    Map<String, double> settlementRates,
  ) {
    if (expense.originalAmount < 0) {
      throw ArgumentError.value(
        expense.originalAmount,
        'originalAmount',
        '지출 금액은 0 이상이어야 합니다.',
      );
    }

    final int? override = expense.krwOverride;
    if (override != null) {
      if (override < 0) {
        throw ArgumentError.value(
          override,
          'krwOverride',
          '카드 청구액은 0 이상이어야 합니다.',
        );
      }
      return _Converted(
        krw: override,
        estimated: false,
        appliedMode: expense.rateMode,
      );
    }

    if (expense.currency == CurrencyCodes.krw) {
      return _Converted(
        krw: expense.originalAmount.round(),
        estimated: false,
        appliedMode: expense.rateMode,
      );
    }

    final double? rate = _resolveRate(
      expense,
      party,
      paymentRates,
      settlementRates,
    );
    if (rate == null) {
      throw StateError(
        '환율을 찾을 수 없습니다: ${expense.id} (${expense.currency}, '
        '${expense.rateMode.label})',
      );
    }
    if (rate <= 0) {
      throw ArgumentError.value(rate, 'exchangeRate', '환율은 0보다 커야 합니다.');
    }

    return _Converted(
      krw: (expense.originalAmount * rate).round(),
      estimated: true,
      appliedMode: expense.rateMode,
    );
  }

  /// 환율 3모드 해석 — 저장된 지출 환율 → 넘겨받은 환율 → 모임 기본 환율.
  static double? _resolveRate(
    Expense expense,
    Party party,
    Map<String, double> paymentRates,
    Map<String, double> settlementRates,
  ) {
    return switch (expense.rateMode) {
      // ③ 직접 입력: 지출에 적어 둔 환율이 최종.
      RateMode.manual => expense.exchangeRate ?? party.defaultExchangeRate,
      // ① 결제일: 결제한 날 고시 환율로 고정.
      RateMode.paymentDate =>
        expense.exchangeRate ??
            paymentRates[expense.currency] ??
            party.defaultExchangeRate,
      // ② 정산일: 정산하는 날 환율로 다시 계산.
      RateMode.settlementDate =>
        settlementRates[expense.currency] ??
            expense.exchangeRate ??
            party.defaultExchangeRate,
    };
  }

  /// 공금 납부액 — 인당 공금과 다른 예외 납부를 허용한다.
  static Map<String, int> _poolContributions(Party party) {
    final List<String> memberIds = party.memberIds;
    final Map<String, int> out = <String, int>{
      for (final String id in memberIds) id: 0,
    };
    if (memberIds.isEmpty) {
      return out;
    }

    final List<String> explicit = <String>[];
    int explicitSum = 0;
    for (final Member member in party.members) {
      final int? paidPool = member.poolPaidKrw;
      if (paidPool != null) {
        explicit.add(member.id);
        explicitSum += paidPool;
        out[member.id] = paidPool;
      }
    }

    final List<String> rest = <String>[
      for (final String id in memberIds)
        if (!explicit.contains(id)) id,
    ];
    int remaining = party.poolTotalKrw - explicitSum;
    if (remaining < 0) {
      remaining = 0;
    }

    if (rest.isEmpty) {
      // 인원 전원이 예외 납부를 지정한 경우: 남는 금액은 총무 몫으로 본다.
      final String? leaderId = _leaderId(party);
      if (leaderId != null && remaining > 0) {
        out[leaderId] = (out[leaderId] ?? 0) + remaining;
      }
      return out;
    }

    final List<int> shares = splitEvenly(remaining, rest.length);
    for (int i = 0; i < rest.length; i++) {
      out[rest[i]] = (out[rest[i]] ?? 0) + shares[i];
    }
    return out;
  }

  /// 참여자 목록을 검증해 돌려준다. 비어 있으면 [fallback]을 쓴다.
  static List<String> _participants(
    List<String> raw,
    List<String> fallback,
    Set<String> known, {
    required String field,
  }) {
    final List<String> ids = raw.isEmpty ? fallback : raw;
    if (ids.isEmpty) {
      throw ArgumentError.value(
        raw,
        field,
        '참여자가 없는 지출은 나눌 수 없습니다. 모임 인원을 먼저 정해 주세요.',
      );
    }
    final Set<String> seen = <String>{};
    for (final String id in ids) {
      if (!known.contains(id)) {
        throw ArgumentError.value(id, field, '모임 인원에 없는 참여자입니다.');
      }
      if (!seen.add(id)) {
        throw ArgumentError.value(id, field, '참여자가 중복되었습니다.');
      }
    }
    return ids;
  }

  /// 총무 id — [Member.isLeader]가 없으면 첫 번째 참여자를 총무로 본다.
  static String? _leaderId(Party party) {
    for (final Member member in party.members) {
      if (member.isLeader) {
        return member.id;
      }
    }
    return party.members.isEmpty ? null : party.members.first.id;
  }
}

/// 환산 결과 — 금액, 추정치 여부, 적용한 환율 방식.
class _Converted {
  const _Converted({
    required this.krw,
    required this.estimated,
    required this.appliedMode,
  });

  final int krw;
  final bool estimated;
  final RateMode appliedMode;
}

/// 송금 매칭 중간 상태.
class _Pending {
  _Pending(this.memberId, this.order, this.amount);

  final String memberId;
  final int order;
  int amount;
}
