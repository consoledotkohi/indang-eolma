import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/engine/settlement_engine.dart';
import 'package:indang_eolma/core/models/models.dart';

// ── 칭다오 2박3일 픽스처 (기획서 v1.1 §6·§8, 시안 ④) ────────────────────────
const String _minsu = 'm1'; // 총무
const String _jimin = 'm2';
const String _hyunwoo = 'm3';
const List<String> _all = <String>[_minsu, _jimin, _hyunwoo];

Member _member(String id, String name, {bool leader = false, int? pool}) {
  return Member(id: id, name: name, isLeader: leader, poolPaidKrw: pool);
}

List<Member> _chingdaoMembers() {
  return <Member>[
    _member(_minsu, '민수', leader: true),
    _member(_jimin, '지민'),
    _member(_hyunwoo, '현우'),
  ];
}

/// 1차 훠궈 · 100 CNY · 품목별(음료는 현우 제외).
Expense _huoguo({int krwOverride = 0}) {
  return Expense(
    id: 'e1',
    title: '훠궈',
    originalAmount: 100,
    currency: CurrencyCodes.cny,
    rateMode: RateMode.paymentDate,
    exchangeRate: 195,
    krwOverride: krwOverride == 0 ? null : krwOverride,
    roundLabel: '1차',
    isFromPool: true,
    participantIds: _all,
    paidAt: DateTime(2026, 12, 13, 19, 30),
    items: const <ExpenseItem>[
      ExpenseItem(
        id: 'i1',
        name: '소고기 세트',
        originalAmount: 58,
        participantIds: _all,
      ),
      ExpenseItem(
        id: 'i2',
        name: '채소 세트',
        originalAmount: 22,
        participantIds: _all,
      ),
      ExpenseItem(
        id: 'i3',
        name: '음료 · 공깃밥',
        originalAmount: 20,
        participantIds: <String>[_minsu, _jimin],
      ),
    ],
  );
}

/// 2차 맥주집 · 20 CNY · 총무 개인 선결제 · 현우 제외.
Expense _beer() {
  return Expense(
    id: 'e2',
    title: '맥주집',
    originalAmount: 20,
    currency: CurrencyCodes.cny,
    rateMode: RateMode.paymentDate,
    exchangeRate: 195,
    roundLabel: '2차',
    paidByMemberId: _minsu,
    participantIds: <String>[_minsu, _jimin],
    paidAt: DateTime(2026, 12, 13, 22, 10),
  );
}

/// 3차 야시장 · 1,000 CNY · 공금.
Expense _nightMarket() {
  return Expense(
    id: 'e3',
    title: '야시장',
    originalAmount: 1000,
    currency: CurrencyCodes.cny,
    rateMode: RateMode.paymentDate,
    exchangeRate: 195,
    roundLabel: '3차',
    isFromPool: true,
    participantIds: _all,
    paidAt: DateTime(2026, 12, 14, 20),
  );
}

/// 4차 마사지 · 1,200 CNY · 카드 청구액 235,500원.
Expense _massage({
  RateMode mode = RateMode.manual,
  int? krwOverride = 235500,
  double? exchangeRate,
}) {
  return Expense(
    id: 'e4',
    title: '마사지',
    originalAmount: 1200,
    currency: CurrencyCodes.cny,
    rateMode: mode,
    exchangeRate: exchangeRate,
    krwOverride: krwOverride,
    roundLabel: '4차',
    isFromPool: true,
    participantIds: _all,
    paidAt: DateTime(2026, 12, 15, 15),
  );
}

Party _chingdao({List<Expense>? expenses, int? pooledFundKrw = 450000}) {
  return Party(
    id: 'p1',
    title: '칭다오 2박3일',
    createdAt: DateTime(2026, 12, 13, 9, 41),
    members: _chingdaoMembers(),
    pooledFundKrw: pooledFundKrw,
    currency: CurrencyCodes.cny,
    defaultRateMode: RateMode.paymentDate,
    defaultExchangeRate: 195,
    leaderAccount: const Account(
      bankName: '신한은행',
      accountNumber: '110-123-456789',
      holderName: '민수',
    ),
    expenses:
        expenses ?? <Expense>[_huoguo(), _beer(), _nightMarket(), _massage()],
  );
}

int _sum(Iterable<int> values) {
  int total = 0;
  for (final int value in values) {
    total += value;
  }
  return total;
}

MemberBalance _balanceOf(SettlementResult result, String memberId) {
  final MemberBalance? balance = result.balanceOf(memberId);
  expect(balance, isNotNull, reason: '$memberId 원장이 없습니다');
  return balance!;
}

/// 송금 목록이 원장대로 정확히 정산되는지 확인한다(부호 포함).
void _expectTransfersSettle(SettlementResult result) {
  final Map<String, int> moved = <String, int>{
    for (final MemberBalance balance in result.balances) balance.memberId: 0,
  };
  for (final Transfer transfer in result.transfers) {
    expect(transfer.amountKrw, greaterThan(0), reason: '0원 송금은 만들지 않는다');
    moved[transfer.fromMemberId] =
        (moved[transfer.fromMemberId] ?? 0) - transfer.amountKrw;
    moved[transfer.toMemberId] =
        (moved[transfer.toMemberId] ?? 0) + transfer.amountKrw;
  }
  for (final MemberBalance balance in result.balances) {
    // netKrw > 0(받을 돈) → 송금으로 받은 금액이 netKrw와 같아야 한다.
    expect(moved[balance.memberId], balance.netKrw);
  }
}

void main() {
  group('모델 JSON 직렬화', () {
    test('Party → toJson → fromJson 왕복에서 값이 그대로 유지된다', () {
      final Party party = _chingdao();

      final Party restored = Party.fromJson(party.toJson());

      expect(restored, party);
      expect(restored.members.first.isLeader, isTrue);
      expect(restored.pooledFundKrw, 450000);
      expect(restored.roundingUnit, RoundingUnit.one);
      expect(restored.defaultRateMode, RateMode.paymentDate);
      expect(restored.leaderAccount?.accountNumber, '110-123-456789');
      expect(restored.expenses.length, 4);
      expect(restored.expenses.first.items.length, 3);
      expect(restored.expenses.first.items.last.participantIds, <String>[
        _minsu,
        _jimin,
      ]);
      expect(restored.expenses[3].krwOverride, 235500);
      expect(restored.expenses[1].paidByMemberId, _minsu);
    });

    test('Member·Expense·Account copyWith는 지정한 값만 바꾼다', () {
      const Member member = Member(id: 'm1', name: '민수', isLeader: true);
      final Member renamed = member.copyWith(name: '민수2');
      expect(renamed.name, '민수2');
      expect(renamed.id, 'm1');
      expect(renamed.isLeader, isTrue);

      final Expense beer = _beer();
      final Expense fromPool = beer.copyWith(isFromPool: true);
      expect(fromPool.isFromPool, isTrue);
      expect(fromPool.paidByMemberId, _minsu);
      expect(fromPool.originalAmount, 20);

      const Account account = Account(
        bankName: '신한은행',
        accountNumber: '110-123-456789',
      );
      expect(account.copyWith(holderName: '민수').holderName, '민수');
      expect(Account.fromJson(account.toJson()), account);
    });

    test('SettlementResult도 저장·복원할 수 있다(정산 완료 스냅샷)', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: _chingdao(),
      );

      final SettlementResult restored = SettlementResult.fromJson(
        result.toJson(),
      );

      expect(restored.totalSpentKrw, result.totalSpentKrw);
      expect(restored.averagePerHeadKrw, result.averagePerHeadKrw);
      expect(restored.remainingPoolKrw, result.remainingPoolKrw);
      expect(restored.roundingUnit, result.roundingUnit);
      expect(restored.balances, result.balances);
      expect(restored.transfers, result.transfers);
      expect(restored.hasEstimatedExchange, isTrue);
      expect(restored.krwByExpenseId, result.krwByExpenseId);
      expect(restored.krwByItemId, result.krwByItemId);
      expect(restored.estimatedExpenseIds, result.estimatedExpenseIds);
      expect(restored.rateModeCounts, result.rateModeCounts);
      expect(restored.balanceSumKrw, 0);
    });

    test('모르는 문자열·누락 필드도 안전하게 읽는다', () {
      final Party party = Party.fromJson(<String, Object?>{
        'id': 'p9',
        'title': '빈 모임',
        'createdAt': '2026-12-15T09:41:00.000',
        'members': <Object?>[],
        'roundingUnit': 'unknown-unit',
        'defaultRateMode': 'nope',
        'pooledFundKrw': '300000',
      });

      expect(party.memberCount, 0);
      expect(party.pooledFundKrw, 300000);
      expect(party.roundingUnit, RoundingUnit.one);
      expect(party.defaultRateMode, RateMode.paymentDate);
    });
  });

  group('기본 균등 분배 · 차수별 인원', () {
    test('나누어떨어지지 않는 금액도 합계가 정확히 일치한다(10,000원 ÷ 3명)', () {
      final Party party = Party(
        id: 'p2',
        title: '1/N 테스트',
        createdAt: DateTime(2026, 12, 1),
        members: _chingdaoMembers(),
        pooledFundKrw: 30000,
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '점심',
            originalAmount: 10000,
            isFromPool: true,
            participantIds: _all,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(
        result.balances.map((MemberBalance b) => b.spentKrw).toList(),
        <int>[3334, 3333, 3333],
      );
      expect(_sum(result.balances.map((MemberBalance b) => b.spentKrw)), 10000);
      expect(_sum(result.balances.map((MemberBalance b) => b.paidKrw)), 10000);
      expect(result.balanceSumKrw, 0);
      expect(result.isBalanced, isTrue);
      _expectTransfersSettle(result);
    });

    test('공금을 정확히 다 쓴 모임은 송금이 없다', () {
      final Party party = Party(
        id: 'p3',
        title: '정확 소진',
        createdAt: DateTime(2026, 12, 1),
        members: _chingdaoMembers(),
        pooledFundKrw: 300000,
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '숙소',
            originalAmount: 300000,
            isFromPool: true,
            participantIds: _all,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(result.remainingPoolKrw, 0);
      expect(result.balances.map((MemberBalance b) => b.netKrw).toList(), <int>[
        0,
        0,
        0,
      ]);
      expect(result.transfers, isEmpty);
    });

    test('2차에서 빠진 사람은 부담에서 제외되고 3차에서 다시 포함된다', () {
      final Party party = Party(
        id: 'p4',
        title: '차수 테스트',
        createdAt: DateTime(2026, 12, 2),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'r1',
            title: '1차',
            originalAmount: 30000,
            roundLabel: '1차',
            paidByMemberId: _minsu,
            participantIds: _all,
          ),
          const Expense(
            id: 'r2',
            title: '2차',
            originalAmount: 20000,
            roundLabel: '2차',
            paidByMemberId: _jimin,
            participantIds: <String>[_minsu, _jimin],
          ),
          const Expense(
            id: 'r3',
            title: '3차',
            originalAmount: 30000,
            roundLabel: '3차',
            paidByMemberId: _minsu,
            participantIds: _all,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      // 1차 10,000 + 2차 10,000 + 3차 10,000 / 1차 10,000 + 2차 10,000 + 3차 10,000
      // / 1차 10,000 + 3차 10,000(2차 제외)
      expect(_balanceOf(result, _minsu).spentKrw, 30000);
      expect(_balanceOf(result, _jimin).spentKrw, 30000);
      expect(_balanceOf(result, _hyunwoo).spentKrw, 20000);
      expect(_balanceOf(result, _minsu).paidKrw, 60000);
      expect(_balanceOf(result, _jimin).paidKrw, 20000);
      expect(_balanceOf(result, _hyunwoo).paidKrw, 0);
      expect(_balanceOf(result, _minsu).netKrw, 30000);
      expect(_balanceOf(result, _jimin).netKrw, -10000);
      expect(_balanceOf(result, _hyunwoo).netKrw, -20000);
      expect(result.transfers.length, 2);
      _expectTransfersSettle(result);
    });

    test('참여자를 지정하지 않은 지출은 모임 인원 전원이 나눈다', () {
      final Party party = Party(
        id: 'p5',
        title: '전원 기본',
        createdAt: DateTime(2026, 12, 2),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '택시',
            originalAmount: 9000,
            paidByMemberId: _minsu,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(
        result.balances.map((MemberBalance b) => b.spentKrw).toList(),
        <int>[3000, 3000, 3000],
      );
    });
  });

  group('품목별 더치페이', () {
    test('품목마다 참여자를 따로 두면 그 사람들끼리만 나눈다(음료 제외)', () {
      final Party party = Party(
        id: 'p6',
        title: '품목별',
        createdAt: DateTime(2026, 12, 3),
        members: _chingdaoMembers(),
        expenses: <Expense>[_huoguo()],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(result.krwByExpenseId['e1'], 19500);
      expect(result.krwByItemId['i1'], 11310); // 소고기 58 CNY
      expect(result.krwByItemId['i2'], 4290); // 채소 22 CNY
      expect(result.krwByItemId['i3'], 3900); // 음료 20 CNY

      // 소고기·채소는 3명(3,770·1,430), 음료는 2명(1,950)
      expect(_balanceOf(result, _minsu).spentKrw, 7150);
      expect(_balanceOf(result, _jimin).spentKrw, 7150);
      expect(_balanceOf(result, _hyunwoo).spentKrw, 5200);
      expect(_sum(result.balances.map((MemberBalance b) => b.spentKrw)), 19500);
      expect(_balanceOf(result, _minsu).paidKrw, 19500); // 공금 결제 → 부담 아님
    });

    test('참여자를 비운 품목은 상위 지출 참여자를 상속한다', () {
      final Party party = Party(
        id: 'p7',
        title: '품목 상속',
        createdAt: DateTime(2026, 12, 3),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '회식',
            originalAmount: 30000,
            paidByMemberId: _minsu,
            participantIds: <String>[_minsu, _jimin, _hyunwoo],
            items: <ExpenseItem>[
              ExpenseItem(id: 'a', name: '삼겹살', originalAmount: 20000),
              ExpenseItem(
                id: 'b',
                name: '소주',
                originalAmount: 10000,
                participantIds: <String>[_minsu, _jimin],
              ),
            ],
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      // 삼겹살 20,000 ÷ 3 = 6,667 / 6,667 / 6,666, 소주 10,000 ÷ 2 = 5,000
      expect(_balanceOf(result, _minsu).spentKrw, 11667);
      expect(_balanceOf(result, _jimin).spentKrw, 11667);
      expect(_balanceOf(result, _hyunwoo).spentKrw, 6666);
      expect(_sum(result.balances.map((MemberBalance b) => b.spentKrw)), 30000);
    });

    test('splitByWeights는 품목 금액 비율대로 배분하고 합계를 보존한다', () {
      expect(
        SettlementEngine.splitByWeights(19500, <double>[58, 22, 20]),
        <int>[11310, 4290, 3900],
      );
      expect(SettlementEngine.splitByWeights(10000, <double>[1, 1, 1]), <int>[
        3334,
        3333,
        3333,
      ]);
      expect(SettlementEngine.splitByWeights(1000, <double>[0, 0]), <int>[
        500,
        500,
      ]);
      expect(SettlementEngine.splitEvenly(10000, 3), <int>[3334, 3333, 3333]);
    });
  });

  group('칭다오 2박3일 검증 사례 (기획서 §6)', () {
    test('총 지출 453,900원 · 3인 순액 · 최소 송금 2건이 기획서와 일치한다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: _chingdao(),
      );

      // 지출 4건의 원화 환산
      expect(result.krwByExpenseId['e1'], 19500);
      expect(result.krwByExpenseId['e2'], 3900);
      expect(result.krwByExpenseId['e3'], 195000);
      expect(result.krwByExpenseId['e4'], 235500);

      // 총액·평균·공금
      expect(result.totalSpentKrw, 453900);
      expect(result.averagePerHeadKrw, 151300);
      expect(result.pooledFundKrw, 450000);
      expect(result.poolSpentKrw, 450000);
      expect(result.remainingPoolKrw, 0);

      // 소비 Spend
      expect(_balanceOf(result, _minsu).spentKrw, 152600);
      expect(_balanceOf(result, _jimin).spentKrw, 152600);
      expect(_balanceOf(result, _hyunwoo).spentKrw, 148700);

      // 부담 Paid — 총무 공금 150,000 + 2차 선결제 3,900
      expect(_balanceOf(result, _minsu).paidKrw, 153900);
      expect(_balanceOf(result, _jimin).paidKrw, 150000);
      expect(_balanceOf(result, _hyunwoo).paidKrw, 150000);

      // 순액 Net — 양수는 받을 돈, 음수는 보낼 돈
      expect(_balanceOf(result, _minsu).netKrw, 1300);
      expect(_balanceOf(result, _jimin).netKrw, -2600);
      expect(_balanceOf(result, _hyunwoo).netKrw, 1300);
      expect(_balanceOf(result, _minsu).isReceiving, isTrue);
      expect(_balanceOf(result, _jimin).isSending, isTrue);

      // 최소 송금 2건
      expect(result.transfers.length, 2);
      expect(result.sendingCount, 1);
      expect(result.receivingCount, 2);
      expect(result.transfers, <Transfer>[
        const Transfer(
          fromMemberId: _jimin,
          toMemberId: _minsu,
          amountKrw: 1300,
        ),
        const Transfer(
          fromMemberId: _jimin,
          toMemberId: _hyunwoo,
          amountKrw: 1300,
        ),
      ]);

      // 잔액 합계 0원 · 추정 환율 고지 · 적용 환율 요약
      expect(result.balanceSumKrw, 0);
      expect(result.isBalanced, isTrue);
      expect(result.hasEstimatedExchange, isTrue);
      expect(result.estimatedExpenseIds, <String>{'e1', 'e2', 'e3'});
      expect(result.rateModeCounts[RateMode.paymentDate], 3);
      expect(result.rateModeCounts[RateMode.manual], 1);
      _expectTransfersSettle(result);
    });

    test('4차를 정산일 환율(196.25)로 계산해도 같은 금액·같은 송금이 나온다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: _chingdao(
          expenses: <Expense>[
            _huoguo(),
            _beer(),
            _nightMarket(),
            _massage(mode: RateMode.settlementDate, krwOverride: null),
          ],
        ),
        settlementRates: <String, double>{CurrencyCodes.cny: 196.25},
      );

      expect(result.krwByExpenseId['e4'], 235500); // 1,200 × 196.25
      expect(result.totalSpentKrw, 453900);
      expect(_balanceOf(result, _minsu).netKrw, 1300);
      expect(_balanceOf(result, _jimin).netKrw, -2600);
      expect(_balanceOf(result, _hyunwoo).netKrw, 1300);
      expect(result.transfers.length, 2);
      expect(result.rateModeCounts[RateMode.settlementDate], 1);
      expect(result.estimatedExpenseIds.contains('e4'), isTrue);
      _expectTransfersSettle(result);
    });

    test('정산일 환율이 198이면 4차가 237,600원으로 늘고 총무가 2,100원 대납한다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: _chingdao(
          expenses: <Expense>[
            _huoguo(),
            _beer(),
            _nightMarket(),
            _massage(mode: RateMode.settlementDate, krwOverride: null),
          ],
        ),
        settlementRates: <String, double>{CurrencyCodes.cny: 198},
      );

      expect(result.krwByExpenseId['e4'], 237600);
      expect(result.totalSpentKrw, 456000);
      // 공금 450,000을 452,100원 썼으므로 총무가 2,100원 대납
      expect(result.remainingPoolKrw, -2100);
      expect(_balanceOf(result, _minsu).paidKrw, 156000);
      expect(_balanceOf(result, _minsu).spentKrw, 153300);
      expect(_balanceOf(result, _minsu).netKrw, 2700);
      expect(_balanceOf(result, _jimin).netKrw, -3300);
      expect(_balanceOf(result, _hyunwoo).netKrw, 600);
      expect(result.balanceSumKrw, 0);
      _expectTransfersSettle(result);
    });
  });

  group('공금 잔액 · 대납', () {
    test('공금이 남으면 총무가 들고 있다가 각자에게 돌려준다', () {
      final Party party = Party(
        id: 'p8',
        title: '공금 남음',
        createdAt: DateTime(2026, 12, 4),
        members: _chingdaoMembers(),
        pooledFundKrw: 450000,
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '숙소',
            originalAmount: 300000,
            isFromPool: true,
            participantIds: _all,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(result.remainingPoolKrw, 150000);
      expect(_balanceOf(result, _minsu).paidKrw, 0); // 공금 150,000 − 잔여 150,000
      expect(_balanceOf(result, _minsu).netKrw, -100000);
      expect(_balanceOf(result, _jimin).netKrw, 50000);
      expect(_balanceOf(result, _hyunwoo).netKrw, 50000);
      expect(result.transfers, <Transfer>[
        const Transfer(
          fromMemberId: _minsu,
          toMemberId: _jimin,
          amountKrw: 50000,
        ),
        const Transfer(
          fromMemberId: _minsu,
          toMemberId: _hyunwoo,
          amountKrw: 50000,
        ),
      ]);
      _expectTransfersSettle(result);
    });

    test('공금을 안 낸 인원(예외 납부)도 정확히 계산된다', () {
      final Party party = Party(
        id: 'p9',
        title: '예외 납부',
        createdAt: DateTime(2026, 12, 4),
        members: <Member>[
          _member(_minsu, '민수', leader: true, pool: 200000),
          _member(_jimin, '지민', pool: 0),
          _member(_hyunwoo, '현우'),
        ],
        pooledFundKrw: 300000, // 총무 200,000 + 나머지 100,000을 현우가 납부
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '숙소',
            originalAmount: 300000,
            isFromPool: true,
            participantIds: _all,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(_balanceOf(result, _minsu).paidKrw, 200000);
      expect(_balanceOf(result, _jimin).paidKrw, 0);
      expect(_balanceOf(result, _hyunwoo).paidKrw, 100000);
      expect(_balanceOf(result, _minsu).netKrw, 100000);
      expect(_balanceOf(result, _jimin).netKrw, -100000);
      expect(_balanceOf(result, _hyunwoo).netKrw, 0);
      expect(result.remainingPoolKrw, 0);
      expect(result.balanceSumKrw, 0);
      _expectTransfersSettle(result);
    });

    test('타 멤버가 개인 카드로 선결제해도 그 사람 선지출로 잡힌다', () {
      final Party party = Party(
        id: 'p10',
        title: '타 멤버 선결제',
        createdAt: DateTime(2026, 12, 4),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '숙소',
            originalAmount: 90000,
            paidByMemberId: _hyunwoo,
            participantIds: _all,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(_balanceOf(result, _hyunwoo).paidKrw, 90000);
      expect(_balanceOf(result, _hyunwoo).netKrw, 60000);
      expect(_balanceOf(result, _minsu).netKrw, -30000);
      expect(_balanceOf(result, _jimin).netKrw, -30000);
      expect(result.transfers.length, 2);
      _expectTransfersSettle(result);
    });
  });

  group('환율 3모드 (기획서 §7)', () {
    Party soloExpense(Expense expense, {double? defaultRate}) {
      return Party(
        id: 'p11',
        title: '환율 모드',
        createdAt: DateTime(2026, 12, 5),
        members: _chingdaoMembers(),
        defaultExchangeRate: defaultRate,
        expenses: <Expense>[expense],
      );
    }

    Expense cny100({
      required RateMode mode,
      double? exchangeRate,
      int? krwOverride,
    }) {
      return Expense(
        id: 'f1',
        title: '1차 훠궈',
        originalAmount: 100,
        currency: CurrencyCodes.cny,
        rateMode: mode,
        exchangeRate: exchangeRate,
        krwOverride: krwOverride,
        paidByMemberId: _minsu,
        participantIds: _all,
      );
    }

    test('① 결제일 환율 195 → 19,500원 · 1인 6,500원', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: soloExpense(
          cny100(mode: RateMode.paymentDate, exchangeRate: 195),
        ),
      );

      expect(result.totalSpentKrw, 19500);
      expect(
        result.balances.map((MemberBalance b) => b.spentKrw).toList(),
        <int>[6500, 6500, 6500],
      );
      expect(result.hasEstimatedExchange, isTrue);
      expect(result.rateModeCounts[RateMode.paymentDate], 1);
    });

    test('② 정산일 환율 198 → 19,800원 · 1인 6,600원', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: soloExpense(cny100(mode: RateMode.settlementDate)),
        settlementRates: <String, double>{CurrencyCodes.cny: 198},
      );

      expect(result.totalSpentKrw, 19800);
      expect(
        result.balances.map((MemberBalance b) => b.spentKrw).toList(),
        <int>[6600, 6600, 6600],
      );
      expect(result.rateModeCounts[RateMode.settlementDate], 1);
    });

    test('③ 직접 입력 환율 196.25 → 19,625원을 1원 단위로 나눈다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: soloExpense(cny100(mode: RateMode.manual, exchangeRate: 196.25)),
      );

      expect(result.totalSpentKrw, 19625);
      expect(
        result.balances.map((MemberBalance b) => b.spentKrw).toList(),
        <int>[6542, 6542, 6541],
      );
      expect(result.balanceSumKrw, 0);
    });

    test('③ 카드 청구액 20,120원 → 1인 6,707원(추정 아님)', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: soloExpense(cny100(mode: RateMode.manual, krwOverride: 20120)),
        settlementRates: <String, double>{CurrencyCodes.cny: 250},
      );

      expect(result.totalSpentKrw, 20120);
      expect(
        result.balances.map((MemberBalance b) => b.spentKrw).toList(),
        <int>[6707, 6707, 6706],
      );
      // 청구액으로 덮은 지출은 추정치가 아니다.
      expect(result.hasEstimatedExchange, isFalse);
      expect(result.estimatedExpenseIds, isEmpty);
    });

    test('지출별 환율이 없으면 모임 기본 환율로 폴백한다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: soloExpense(
          cny100(mode: RateMode.paymentDate),
          defaultRate: 195,
        ),
      );

      expect(result.totalSpentKrw, 19500);
    });

    test('세 모드가 섞여도 합계는 0원이다', () {
      final Party party = Party(
        id: 'p12',
        title: '혼합 모드',
        createdAt: DateTime(2026, 12, 5),
        members: _chingdaoMembers(),
        pooledFundKrw: 60000,
        defaultExchangeRate: 195,
        expenses: <Expense>[
          cny100(mode: RateMode.paymentDate, exchangeRate: 195), // 19,500
          cny100(mode: RateMode.settlementDate).copyWith(
            id: 'f2',
            title: '2차',
            originalAmount: 60,
          ), // 60 × 198 = 11,880
          cny100(
            mode: RateMode.manual,
            krwOverride: 9000,
          ).copyWith(id: 'f3', title: '3차', isFromPool: true), // 청구액 9,000
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(
        party: party,
        settlementRates: <String, double>{CurrencyCodes.cny: 198},
      );

      // 19,500(결제일) + 11,880(정산일) + 9,000(청구액, 공금)
      expect(result.totalSpentKrw, 40380);
      expect(result.krwByExpenseId['f2'], 11880);
      expect(result.rateModeCounts[RateMode.paymentDate], 1);
      expect(result.rateModeCounts[RateMode.settlementDate], 1);
      expect(result.rateModeCounts[RateMode.manual], 1);
      expect(result.balanceSumKrw, 0);
      _expectTransfersSettle(result);
    });
  });

  group('절사 단위 (1 · 10 · 100원)', () {
    Party roundingParty() {
      return Party(
        id: 'p13',
        title: '절사',
        createdAt: DateTime(2026, 12, 6),
        members: _chingdaoMembers(),
        pooledFundKrw: 30000,
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '점심',
            originalAmount: 10000,
            isFromPool: true,
            participantIds: _all,
          ),
        ],
      );
    }

    test('RoundingUnit.round는 0에서 먼 쪽으로 반올림한다', () {
      expect(RoundingUnit.one.round(6667), 6667);
      expect(RoundingUnit.ten.round(6667), 6670);
      expect(RoundingUnit.ten.round(6664), 6660);
      expect(RoundingUnit.ten.round(-13334), -13330);
      expect(RoundingUnit.hundred.round(6667), 6700);
      expect(RoundingUnit.hundred.round(-13334), -13300);
      expect(RoundingUnit.hundred.round(50), 100);
      expect(RoundingUnit.hundred.round(49), 0);
    });

    test('1원 단위는 반올림 없이 1원까지 맞춘다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: roundingParty(),
      );

      expect(_balanceOf(result, _minsu).netKrw, -13334);
      expect(_balanceOf(result, _jimin).netKrw, 6667);
      expect(result.balanceSumKrw, 0);
    });

    test('10원 단위로 절사하면 총무가 차액을 흡수해 합계 0원을 지킨다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: roundingParty(),
        roundingUnit: RoundingUnit.ten,
      );

      expect(_balanceOf(result, _minsu).exactNetKrw, -13334);
      expect(_balanceOf(result, _minsu).netKrw, -13340); // 차액 10원 흡수
      expect(_balanceOf(result, _jimin).netKrw, 6670);
      expect(_balanceOf(result, _hyunwoo).netKrw, 6670);
      expect(result.balanceSumKrw, 0);
      for (final MemberBalance balance in result.balances) {
        if (balance.memberId != _minsu) {
          expect(balance.netKrw % 10, 0);
          expect(balance.roundingAdjustmentKrw.abs(), lessThanOrEqualTo(5));
        }
      }
      expect(result.transfers, <Transfer>[
        const Transfer(
          fromMemberId: _minsu,
          toMemberId: _jimin,
          amountKrw: 6670,
        ),
        const Transfer(
          fromMemberId: _minsu,
          toMemberId: _hyunwoo,
          amountKrw: 6670,
        ),
      ]);
      _expectTransfersSettle(result);
    });

    test('100원 단위로 절사해도 송금 합계가 원장과 맞는다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: roundingParty(),
        roundingUnit: RoundingUnit.hundred,
      );

      expect(_balanceOf(result, _minsu).toJson()['netKrw'], -13400);
      expect(_balanceOf(result, _jimin).netKrw, 6700);
      expect(_balanceOf(result, _hyunwoo).netKrw, 6700);
      expect(result.balanceSumKrw, 0);
      expect(result.transfers.length, 2);
      _expectTransfersSettle(result);
    });

    test('모임에 저장된 절사 단위를 그대로 쓴다', () {
      final SettlementResult result = SettlementEngine.calculate(
        party: roundingParty().copyWith(roundingUnit: RoundingUnit.ten),
      );

      expect(result.roundingUnit, RoundingUnit.ten);
      expect(_balanceOf(result, _jimin).netKrw, 6670);
    });
  });

  group('경계 케이스', () {
    test('참여자가 1명이면 혼자 낸 돈은 그대로 돌아온다', () {
      final Party party = Party(
        id: 'p14',
        title: '혼자',
        createdAt: DateTime(2026, 12, 7),
        members: <Member>[_member(_minsu, '민수', leader: true)],
        pooledFundKrw: 100000,
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '기념품',
            originalAmount: 12345,
            isFromPool: true,
            participantIds: <String>[_minsu],
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(_balanceOf(result, _minsu).spentKrw, 12345);
      expect(_balanceOf(result, _minsu).paidKrw, 12345);
      expect(_balanceOf(result, _minsu).netKrw, 0);
      expect(result.remainingPoolKrw, 87655);
      expect(result.transfers, isEmpty);
    });

    test('지출이 0건이면 모두 0원이고 송금도 없다', () {
      final Party party = Party(
        id: 'p15',
        title: '빈 모임',
        createdAt: DateTime(2026, 12, 7),
        members: _chingdaoMembers(),
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(result.totalSpentKrw, 0);
      expect(result.averagePerHeadKrw, 0);
      expect(result.remainingPoolKrw, 0);
      expect(result.transfers, isEmpty);
      expect(result.hasEstimatedExchange, isFalse);
      expect(result.balanceSumKrw, 0);
    });

    test('인원도 지출도 없어도 계산이 깨지지 않는다', () {
      final Party party = Party(
        id: 'p16',
        title: '빈 껍데기',
        createdAt: DateTime(2026, 12, 7),
        members: const <Member>[],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(result.balances, isEmpty);
      expect(result.averagePerHeadKrw, 0);
      expect(result.transfers, isEmpty);
      expect(result.balanceSumKrw, 0);
    });

    test('공금만 걷고 아무것도 안 썼으면 전액 돌려준다', () {
      final Party party = Party(
        id: 'p17',
        title: '공금만',
        createdAt: DateTime(2026, 12, 7),
        members: _chingdaoMembers(),
        pooledFundKrw: 450000,
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(result.remainingPoolKrw, 450000);
      expect(_balanceOf(result, _minsu).netKrw, -300000);
      expect(_balanceOf(result, _jimin).netKrw, 150000);
      expect(_balanceOf(result, _hyunwoo).netKrw, 150000);
      expect(result.transfers.length, 2);
      _expectTransfersSettle(result);
    });

    test('0원 지출은 아무 원장도 흔들지 않는다', () {
      final Party party = Party(
        id: 'p18',
        title: '0원',
        createdAt: DateTime(2026, 12, 7),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '무료 시식',
            originalAmount: 0,
            paidByMemberId: _minsu,
            participantIds: _all,
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);

      expect(result.totalSpentKrw, 0);
      expect(result.transfers, isEmpty);
      expect(result.balanceSumKrw, 0);
    });
  });

  group('잘못된 입력은 이유를 남기고 막는다', () {
    test('모임 인원에 없는 참여자는 ArgumentError', () {
      final Party party = Party(
        id: 'p19',
        title: '오류',
        createdAt: DateTime(2026, 12, 8),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '지출',
            originalAmount: 3000,
            paidByMemberId: _minsu,
            participantIds: <String>[_minsu, 'ghost'],
          ),
        ],
      );

      expect(
        () => SettlementEngine.calculate(party: party),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('공금 지출이 아닌데 결제자가 없으면 ArgumentError', () {
      final Party party = Party(
        id: 'p20',
        title: '오류',
        createdAt: DateTime(2026, 12, 8),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '지출',
            originalAmount: 3000,
            participantIds: _all,
          ),
        ],
      );

      expect(
        () => SettlementEngine.calculate(party: party),
        throwsA(isA<ArgumentError>()),
      );
    });

    test('해외 지출에 환율이 어디에도 없으면 StateError', () {
      final Party party = Party(
        id: 'p21',
        title: '환율 없음',
        createdAt: DateTime(2026, 12, 8),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '지출',
            originalAmount: 100,
            currency: CurrencyCodes.cny,
            paidByMemberId: _minsu,
            participantIds: _all,
          ),
        ],
      );

      expect(
        () => SettlementEngine.calculate(party: party),
        throwsA(isA<StateError>()),
      );
    });

    test('참여자가 중복되면 ArgumentError', () {
      final Party party = Party(
        id: 'p22',
        title: '중복',
        createdAt: DateTime(2026, 12, 8),
        members: _chingdaoMembers(),
        expenses: <Expense>[
          const Expense(
            id: 'x1',
            title: '지출',
            originalAmount: 3000,
            paidByMemberId: _minsu,
            participantIds: <String>[_minsu, _minsu],
          ),
        ],
      );

      expect(
        () => SettlementEngine.calculate(party: party),
        throwsA(isA<ArgumentError>()),
      );
    });
  });

  group('최소 송금 매칭', () {
    test('복잡한 원장도 (0이 아닌 인원 − 1)건 이하로 정리된다', () {
      final Party party = Party(
        id: 'p23',
        title: '5인',
        createdAt: DateTime(2026, 12, 9),
        members: const <Member>[
          Member(id: 'a', name: 'A', isLeader: true),
          Member(id: 'b', name: 'B'),
          Member(id: 'c', name: 'C'),
          Member(id: 'd', name: 'D'),
          Member(id: 'e', name: 'E'),
        ],
        expenses: const <Expense>[
          Expense(
            id: 'x1',
            title: '1차',
            originalAmount: 50000,
            paidByMemberId: 'a',
            participantIds: <String>['a', 'b', 'c', 'd', 'e'],
          ),
          Expense(
            id: 'x2',
            title: '2차',
            originalAmount: 12000,
            paidByMemberId: 'd',
            participantIds: <String>['d', 'e'],
          ),
          Expense(
            id: 'x3',
            title: '3차',
            originalAmount: 9000,
            paidByMemberId: 'e',
            participantIds: <String>['a', 'e'],
          ),
        ],
      );

      final SettlementResult result = SettlementEngine.calculate(party: party);
      final int involved = result.balances
          .where((MemberBalance b) => b.netKrw != 0)
          .length;

      expect(result.balanceSumKrw, 0);
      expect(result.transfers.length, lessThanOrEqualTo(involved - 1));
      expect(result.transfers.length, lessThan(involved));
      _expectTransfersSettle(result);
    });

    test('같은 입력이면 언제나 같은 송금 목록이 나온다(결정론)', () {
      final Party party = _chingdao();
      final SettlementResult first = SettlementEngine.calculate(party: party);
      final SettlementResult second = SettlementEngine.calculate(party: party);

      expect(second.transfers, first.transfers);
      expect(second.balances, first.balances);
    });

    test('원장이 모두 0이면 송금 목록이 비어 있다', () {
      expect(
        SettlementEngine.minimizeTransfers(const <MemberBalance>[]),
        isEmpty,
      );
      expect(
        SettlementEngine.minimizeTransfers(const <MemberBalance>[
          MemberBalance(
            memberId: 'a',
            spentKrw: 1000,
            paidKrw: 1000,
            exactNetKrw: 0,
            netKrw: 0,
          ),
        ]),
        isEmpty,
      );
    });
  });
}
