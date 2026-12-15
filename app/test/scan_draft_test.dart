import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/scan/receipt_scan_result.dart';
import 'package:indang_eolma/core/scan/scan_draft.dart';
import 'package:indang_eolma/core/scan/scan_presets.dart';

/// 검수 상태 테스트용 모임 — 민수(총무) · 지민 · 현우 3명, CNY 195원.
Party buildParty() {
  return Party(
    id: 'p-test',
    title: '칭다오 2박3일 여행',
    createdAt: DateTime(2026, 12, 13),
    members: const <Member>[
      Member(id: 'm1', name: '민수', isLeader: true),
      Member(id: 'm2', name: '지민'),
      Member(id: 'm3', name: '현우'),
    ],
    currency: CurrencyCodes.cny,
    defaultExchangeRate: 195,
    expenses: const <Expense>[],
  );
}

ScanDraft buildDraft({Party? party}) {
  final Party target = party ?? buildParty();
  return ScanDraft.fromResult(
    result: ScanPresets.demoReceipt(),
    party: target,
    roundLabel: '1차',
    excludedLastMemberItemIds: const <String>{'item-2'},
  );
}

void main() {
  group('ScanDraft — 합계·환산', () {
    test('시안 프리셋으로 100 CNY · 19,500원 · 1인 6,500원이 나온다', () {
      final ScanDraft draft = buildDraft();

      expect(draft.storeName, '훠궈');
      expect(draft.currency, CurrencyCodes.cny);
      expect(draft.items.length, 3);
      expect(draft.items[2].quantity, 2);
      expect(draft.items[2].lineAmount, 20);
      expect(draft.total, 100);
      expect(draft.rate, 195);
      expect(draft.krwTotal, 19500);
      expect(draft.perHeadKrw, 6500);
      expect(draft.validationError, isNull);
    });

    test('줄 금액을 고치면 합계와 1인 금액이 즉시 다시 계산된다', () {
      final ScanDraft draft = buildDraft();

      draft.setLineAmount(0, 60);
      expect(draft.items[0].unitAmount, 60);
      expect(draft.total, 102);
      expect(draft.krwTotal, 19890);
      expect(draft.perHeadKrw, 6630);

      // 수량이 2인 품목의 줄 금액을 바꾸면 단가는 절반이 된다.
      draft.setLineAmount(2, 30);
      expect(draft.items[2].unitAmount, 15);
      expect(draft.total, 112);
      expect(draft.krwTotal, 21840);
    });

    test('수량·단가를 고치면 그 줄과 합계가 함께 바뀐다', () {
      final ScanDraft draft = buildDraft();

      draft.setQuantity(0, 3);
      expect(draft.items[0].lineAmount, 174);
      expect(draft.total, 216);

      draft.setUnitAmount(0, 10);
      expect(draft.items[0].lineAmount, 30);
      expect(draft.total, 72);

      // 수량은 1 밑으로 내려가지 않고, 단가는 0 밑으로 내려가지 않는다.
      draft.setQuantity(1, 0);
      expect(draft.items[1].quantity, 1);
      draft.setUnitAmount(1, -5);
      expect(draft.items[1].unitAmount, 0);
    });

    test('원화로 바꾸면 환율이 빠지고 합계가 그대로 원이 된다', () {
      final ScanDraft draft = buildDraft();
      draft.setCurrency(CurrencyCodes.krw, party: buildParty());

      expect(draft.isKrw, isTrue);
      expect(draft.rate, isNull);
      expect(draft.appliedRate, isNull);
      expect(draft.krwTotal, 100);
      expect(draft.perHeadKrw, 33);
    });

    test('통화를 바꾸면 기준 환율표에서 그 통화 환율을 다시 잡는다', () {
      final ScanDraft draft = buildDraft();
      draft.setCurrency(CurrencyCodes.usd, party: buildParty());

      expect(draft.currency, CurrencyCodes.usd);
      expect(draft.rate, 1470);
      expect(draft.krwTotal, 147000);
    });
  });

  group('ScanDraft — 참여자', () {
    test('데모 힌트를 준 품목만 마지막 참여자가 빠진다', () {
      final ScanDraft draft = buildDraft();

      expect(draft.items[0].participantIds, <String>['m1', 'm2', 'm3']);
      expect(draft.items[2].participantIds, <String>['m1', 'm2']);
      // 지출 전체 참여자는 품목 참여자의 합집합이다.
      expect(draft.participantIds, <String>['m1', 'm2', 'm3']);
      expect(draft.participantCount, 3);
    });

    test('품목 참여자를 좁히면 지출 참여자도 따라 줄어든다', () {
      final ScanDraft draft = buildDraft();

      draft.setItemParticipants(0, <String>{'m1', 'm2'});
      draft.setItemParticipants(1, <String>{'m1'});
      draft.setItemParticipants(2, <String>{'m1', 'm2'});

      expect(draft.participantIds, <String>['m1', 'm2']);
      expect(draft.participantCount, 2);
      // 모임 순서를 지킨다.
      expect(draft.items[0].participantIds, <String>['m1', 'm2']);
    });

    test('전체 엔빵으로 바꾸면 모두가 참여자가 된다', () {
      final ScanDraft draft = buildDraft();

      draft.setItemized(false);
      expect(draft.participantIds, <String>['m1', 'm2', 'm3']);
      for (final ScanDraftItem item in draft.items) {
        expect(item.participantIds, <String>['m1', 'm2', 'm3']);
      }
      expect(draft.itemized, isFalse);
    });

    test('품목을 더하고 지울 수 있다', () {
      final ScanDraft draft = buildDraft();

      final ScanDraftItem added = draft.addItem(name: '탄산수');
      draft.setUnitAmount(draft.items.indexOf(added), 8);
      expect(draft.items.length, 4);
      expect(draft.total, 108);

      draft.removeItem(3);
      expect(draft.items.length, 3);
      expect(draft.total, 100);
      // 없는 위치를 지워도 조용히 넘어간다.
      draft.removeItem(9);
      expect(draft.items.length, 3);
    });
  });

  group('ScanDraft — 저장할 지출로 바꾸기', () {
    test('품목별이면 품목 목록·참여자를 그대로 담는다', () {
      final Party party = buildParty();
      final ScanDraft draft = buildDraft(party: party);

      final Expense expense = draft.toExpense(
        party: party,
        id: 'e-1',
        paidAt: DateTime(2026, 12, 15, 21),
      );

      expect(expense.id, 'e-1');
      expect(expense.title, '훠궈');
      expect(expense.originalAmount, 100);
      expect(expense.currency, CurrencyCodes.cny);
      expect(expense.exchangeRate, 195);
      expect(expense.rateMode, RateMode.paymentDate);
      expect(expense.roundLabel, '1차');
      expect(expense.isFromPool, isTrue);
      expect(expense.paidByMemberId, isNull);
      expect(expense.items.length, 3);
      expect(expense.items[2].name, '음료 · 공깃밥');
      expect(expense.items[2].originalAmount, 20);
      expect(expense.items[2].quantity, 2);
      expect(expense.items[2].participantIds, <String>['m1', 'm2']);
      expect(expense.participantIds, <String>['m1', 'm2', 'm3']);
      expect(expense.paidAt, DateTime(2026, 12, 15, 21));
    });

    test('결제자를 고르면 공금이 아니라 개인 선결제로 저장한다', () {
      final Party party = buildParty();
      final ScanDraft draft = buildDraft(party: party)
        ..payerMemberId = 'm2'
        ..roundLabel = '2차';

      final Expense expense = draft.toExpense(party: party, id: 'e-2');
      expect(expense.isFromPool, isFalse);
      expect(expense.paidByMemberId, 'm2');
      expect(expense.roundLabel, '2차');
    });

    test('전체 엔빵이면 품목을 저장하지 않는다(인원수 균등 분배)', () {
      final Party party = buildParty();
      final ScanDraft draft = buildDraft(party: party)..setItemized(false);

      final Expense expense = draft.toExpense(party: party, id: 'e-3');
      expect(expense.items, isEmpty);
      expect(expense.isItemized, isFalse);
      expect(expense.originalAmount, 100);
      expect(expense.participantIds, <String>['m1', 'm2', 'm3']);
    });

    test('이름이 빈 품목은 `품목`으로 저장한다', () {
      final Party party = buildParty();
      final ScanDraft draft = buildDraft(party: party);
      draft.renameItem(0, '   ');
      final Expense expense = draft.toExpense(party: party, id: 'e-4');
      expect(expense.items.first.name, '품목');
    });
  });

  group('ScanDraft — 저장 전 확인', () {
    test('가게명·금액·참여자가 비면 안내 문구를 돌려준다', () {
      final ScanDraft draft = buildDraft()..storeName = '  ';
      expect(draft.validationError, '가게 이름을 적어 주세요');

      draft.storeName = '훠궈';
      for (final ScanDraftItem item in draft.items.toList()) {
        draft.setUnitAmount(draft.items.indexOf(item), 0);
      }
      expect(draft.validationError, '금액을 적어 주세요');

      draft.setUnitAmount(0, 10);
      draft.setItemParticipants(0, <String>{});
      draft.setItemParticipants(1, <String>{});
      draft.setItemParticipants(2, <String>{});
      expect(draft.validationError, '참여자를 한 명 이상 골라 주세요');
      expect(
        draft.toExpense(party: buildParty(), id: 'e-5').participantIds,
        isEmpty,
      );
    });

    test('품목을 모두 지우면 품목 추가 안내가 뜬다', () {
      final ScanDraft draft = buildDraft();
      draft
        ..removeItem(2)
        ..removeItem(1)
        ..removeItem(0);
      expect(draft.validationError, '품목을 하나 이상 추가해 주세요');
    });

    test('환율이 없으면 외화일 때만 막는다', () {
      final Party party = buildParty();
      final ScanDraft draft = buildDraft(party: party)..rate = null;
      expect(draft.validationError, '환율을 확인해 주세요');

      draft.setCurrency(CurrencyCodes.krw, party: party);
      expect(draft.validationError, isNull);
    });
  });

  group('ReceiptScanResult — 프록시 응답 정규화', () {
    test('금액이 문자열·쉼표여도 읽고, 총액이 없으면 품목 합계를 쓴다', () {
      final ReceiptScanResult result = ReceiptScanResult.fromJson(
        <String, Object?>{
          'storeName': '  ',
          'currency': 'cny',
          'items': <Map<String, Object?>>[
            <String, Object?>{'name': 'A', 'qty': '2', 'unitAmount': '1,500'},
            <String, Object?>{'amount': 3000},
          ],
        },
      );

      expect(result.storeName, '영수증');
      expect(result.currency, CurrencyCodes.cny);
      expect(result.items[0].quantity, 2);
      expect(result.items[0].unitAmount, 1500);
      expect(result.items[1].name, '품목');
      expect(result.itemTotal, 6000);
      expect(result.totalAmount, 6000);
    });

    test('통화 표기가 이상하면 떨어뜨리고 힌트를 쓴다', () {
      final ReceiptScanResult result = ReceiptScanResult.fromJson(
        <String, Object?>{'currency': '위안', 'totalAmount': 10},
        fallbackCurrency: CurrencyCodes.jpy,
      );
      expect(result.currency, CurrencyCodes.jpy);
    });
  });
}
