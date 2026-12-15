import '../models/models.dart';

/// 첫 실행용 샘플 모임 — 시안 ①·②를 그대로 확인할 수 있는 데이터.
///
/// 1번은 기획서 v1.1 §6 검증 사례(칭다오 2박3일)와 같은 값이다:
/// 걷은 공금 450,000원 · 총 지출 453,900원 · 총무가 1,300원 받을 돈.
/// 나머지 3건은 시안 ①의 완료 목록(판교 팀 회식 · 제주 · 워크숍)을 옮겼다.
///
/// 금액을 고치면 `test/settlement_engine_test.dart`의 같은 사례와
/// `test/home_screen_test.dart`의 기대값도 함께 고친다.
abstract final class SampleParties {
  /// 샘플 모임 4건을 새로 만든다(매 호출이 독립된 객체).
  static List<Party> build() {
    return <Party>[_chingdao(), _pangyoDinner(), _jeju(), _gangneung()];
  }

  // ── ① 진행 중: 칭다오 2박3일 여행 ──────────────────────────────────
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

  // ── ② 완료 목록 ────────────────────────────────────────────────────
  static Party _pangyoDinner() {
    const String leader = 'sample-hoesik-1';
    const List<String> people = <String>[
      leader,
      'sample-hoesik-2',
      'sample-hoesik-3',
      'sample-hoesik-4',
      'sample-hoesik-5',
      'sample-hoesik-6',
      'sample-hoesik-7',
      'sample-hoesik-8',
    ];
    const List<String> names = <String>[
      '민수',
      '지민',
      '현우',
      '서연',
      '도윤',
      '하윤',
      '지호',
      '수아',
    ];
    return Party(
      id: 'sample-pangyo',
      title: '판교 팀 회식 1~3차',
      createdAt: DateTime(2026, 11, 28, 18, 20),
      isSettled: true,
      settledAt: DateTime(2026, 12, 2, 10, 15),
      pooledFundKrw: 320000,
      members: <Member>[
        for (int i = 0; i < people.length; i++)
          Member(id: people[i], name: names[i], isLeader: i == 0),
      ],
      expenses: <Expense>[
        const Expense(
          id: 'sample-h1',
          title: '고깃집',
          originalAmount: 248000,
          roundLabel: '1차',
          isFromPool: true,
          participantIds: people,
        ),
        const Expense(
          id: 'sample-h2',
          title: '2차 호프',
          originalAmount: 96000,
          roundLabel: '2차',
          paidByMemberId: leader,
          participantIds: people,
        ),
      ],
    );
  }

  static Party _jeju() {
    const String leader = 'sample-jeju-1';
    const List<String> people = <String>[
      leader,
      'sample-jeju-2',
      'sample-jeju-3',
      'sample-jeju-4',
    ];
    return Party(
      id: 'sample-jeju',
      title: '제주 1박2일',
      createdAt: DateTime(2026, 11, 6, 8, 0),
      isSettled: true,
      settledAt: DateTime(2026, 11, 8, 21, 40),
      pooledFundKrw: 400000,
      members: const <Member>[
        Member(id: leader, name: '지민', isLeader: true),
        Member(id: 'sample-jeju-2', name: '현우'),
        Member(id: 'sample-jeju-3', name: '서연'),
        Member(id: 'sample-jeju-4', name: '도윤'),
      ],
      expenses: <Expense>[
        const Expense(
          id: 'sample-j1',
          title: '렌터카',
          originalAmount: 186000,
          roundLabel: '1차',
          isFromPool: true,
          participantIds: people,
        ),
        const Expense(
          id: 'sample-j2',
          title: '흑돼지',
          originalAmount: 176000,
          roundLabel: '2차',
          isFromPool: true,
          participantIds: people,
        ),
      ],
    );
  }

  static Party _gangneung() {
    const String leader = 'sample-gangneung-1';
    const List<String> people = <String>[
      leader,
      'sample-gangneung-2',
      'sample-gangneung-3',
      'sample-gangneung-4',
      'sample-gangneung-5',
      'sample-gangneung-6',
    ];
    return Party(
      id: 'sample-gangneung',
      title: '워크숍 · 강릉',
      createdAt: DateTime(2026, 9, 10, 9, 0),
      isSettled: true,
      settledAt: DateTime(2026, 9, 12, 19, 5),
      pooledFundKrw: 360000,
      members: const <Member>[
        Member(id: leader, name: '현우', isLeader: true),
        Member(id: 'sample-gangneung-2', name: '민수'),
        Member(id: 'sample-gangneung-3', name: '지민'),
        Member(id: 'sample-gangneung-4', name: '하윤'),
        Member(id: 'sample-gangneung-5', name: '지호'),
        Member(id: 'sample-gangneung-6', name: '수아'),
      ],
      expenses: <Expense>[
        const Expense(
          id: 'sample-g1',
          title: '숙소',
          originalAmount: 300000,
          roundLabel: '1차',
          isFromPool: true,
          participantIds: people,
        ),
        const Expense(
          id: 'sample-g2',
          title: '회의실 · 커피',
          originalAmount: 72000,
          roundLabel: '2차',
          isFromPool: true,
          participantIds: people,
        ),
      ],
    );
  }
}
