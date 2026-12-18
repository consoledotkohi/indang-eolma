import '../models/models.dart';

/// 첫 실행용 샘플 모임: 체험에 필요한 핵심 1개만 둔다.
///
/// `칭다오 2박3일 여행`은 기획서 v1.1 §6 검증 사례와 같은 값으로,
/// 공금·차수·품목별·해외환율 정산의 핵심 케이스가 모두 들어 있다:
/// 걷은 공금 450,000원 · 총 지출 453,900원 · 총무가 1,300원 받을 돈.
///
/// 금액을 고치면 `test/settlement_engine_test.dart`의 같은 사례와
/// `test/home_screen_test.dart`의 기대값도 함께 고친다.
abstract final class SampleParties {
  /// 샘플 모임 1건을 새로 만든다(매 호출이 독립된 객체).
  static List<Party> build() {
    return <Party>[_chingdao()];
  }

  // ── 진행 중: 칭다오 2박3일 여행 ──────────────────────────────────
  static const String _minsu = 'sample-minsu';
  static const String _jimin = 'sample-jimin';
  static const String _hyunwoo = 'sample-hyunwoo';

  static List<Member> _chingdaoMembers() {
    return const <Member>[
      Member(id: _minsu, name: '민수', isLeader: true),
      Member(id: _jimin, name: '지민'),
      Member(id: _hyunwoo, name: '현우'),
    ];
  }

  static List<String> get _all => const <String>[_minsu, _jimin, _hyunwoo];

  static Party _chingdao() {
    return Party(
      id: 'sample-chingdao',
      title: '칭다오 2박3일 여행',
      createdAt: DateTime(2026, 12, 13, 9, 41),
      members: _chingdaoMembers(),
      pooledFundKrw: 450000,
      currency: CurrencyCodes.cny,
      defaultRateMode: RateMode.paymentDate,
      defaultExchangeRate: 195,
      leaderAccount: const Account(
        bankName: '신한은행',
        accountNumber: '110-123-456789',
        holderName: '민수',
      ),
      expenses: <Expense>[
        // 1차 훠궈 · 100 CNY · 공금 · 품목별(음료는 현우 제외)
        Expense(
          id: 'sample-e1',
          title: '훠궈 · 용가훠궈',
          originalAmount: 100,
          currency: CurrencyCodes.cny,
          rateMode: RateMode.paymentDate,
          exchangeRate: 195,
          roundLabel: '1차',
          isFromPool: true,
          participantIds: _all,
          paidAt: DateTime(2026, 12, 13, 19, 30),
          items: const <ExpenseItem>[
            ExpenseItem(
              id: 'sample-i1',
              name: '소고기 세트',
              originalAmount: 58,
              participantIds: <String>[_minsu, _jimin, _hyunwoo],
            ),
            ExpenseItem(
              id: 'sample-i2',
              name: '채소 세트',
              originalAmount: 22,
              participantIds: <String>[_minsu, _jimin, _hyunwoo],
            ),
            ExpenseItem(
              id: 'sample-i3',
              name: '음료 · 공깃밥',
              originalAmount: 20,
              participantIds: <String>[_minsu, _jimin],
            ),
          ],
        ),
        // 2차 맥주집 · 20 CNY · 총무 개인 선결제 · 현우 제외
        Expense(
          id: 'sample-e2',
          title: '맥주집 · 원다오',
          originalAmount: 20,
          currency: CurrencyCodes.cny,
          rateMode: RateMode.paymentDate,
          exchangeRate: 195,
          roundLabel: '2차',
          paidByMemberId: _minsu,
          participantIds: const <String>[_minsu, _jimin],
          paidAt: DateTime(2026, 12, 13, 22, 10),
        ),
        // 3차 야시장 · 1,000 CNY · 공금
        Expense(
          id: 'sample-e3',
          title: '야시장 · 타이둥',
          originalAmount: 1000,
          currency: CurrencyCodes.cny,
          rateMode: RateMode.paymentDate,
          exchangeRate: 195,
          roundLabel: '3차',
          isFromPool: true,
          participantIds: _all,
          paidAt: DateTime(2026, 12, 14, 20),
        ),
        // 4차 마사지 · 1,200 CNY · 카드 청구액으로 덮음
        Expense(
          id: 'sample-e4',
          title: '마사지',
          originalAmount: 1200,
          currency: CurrencyCodes.cny,
          rateMode: RateMode.manual,
          krwOverride: 235500,
          roundLabel: '4차',
          isFromPool: true,
          participantIds: _all,
          paidAt: DateTime(2026, 12, 15, 15),
        ),
      ],
    );
  }
}
