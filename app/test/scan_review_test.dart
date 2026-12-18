import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/scan/receipt_proxy_client.dart';
import 'package:indang_eolma/core/scan/scan_presets.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/features/scan_review/scan_review_screen.dart';
import 'package:indang_eolma/features/scan_review/scan_review_widgets.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';
import 'support/jpeg_fixture.dart';
import 'support/pump_app.dart';

const String _chingdao = 'sample-chingdao';
const String _hyunwoo = 'sample-hyunwoo';
const String _jimin = 'sample-jimin';

/// 모임 상세를 거치지 않고 홈 퀵바로 검수 화면을 연다.
///
/// `영수증 스캔` → 사진 소스 시트 → `예시 영수증으로 체험하기` 순서다(서버 없이 화면만 본다).
Future<void> _openScanFromHome(WidgetTester tester) async {
  await tester.tap(find.text('영수증 스캔'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('receipt-source-sample')));
  await tester.pumpAndSettle();
}

/// 검수 화면 라우트를 직접 밀어 넣는다(사진 스캔·결과 주입 테스트용).
Future<void> _pushScan(
  WidgetTester tester,
  String partyId, {
  ReceiptProxyClient? client,
  bool withImage = false,
}) async {
  final NavigatorState navigator = tester.state<NavigatorState>(
    find.byType(Navigator).first,
  );
  unawaited(
    navigator.push(
      ScanReviewScreen.route(
        partyId,
        client: client,
        imageBytes: withImage ? buildTestJpeg() : null,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 확인 → 2단계 시트 → 저장까지.
Future<void> _confirmAndSave(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('scan-review-confirm')));
  await tester.pumpAndSettle();
  expect(find.text('이 내역을 추가할까요?'), findsOneWidget);
  await tester.tap(find.byKey(const Key('scan-review-confirm-save')));
  await tester.pumpAndSettle();
}

Party _party(PartyController controller) => controller.partyById(_chingdao)!;

void main() {
  group('③-b 영수증 검수 — 화면 구성', () {
    testWidgets('홈 퀵바 `영수증 스캔`으로 검수 화면이 열리고 예시 값이 뜬다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);
      await _openScanFromHome(tester);

      expect(find.text('영수증 확인'), findsOneWidget);
      expect(textOf(tester, const Key('scan-review-step')), '1 / 2');
      expect(find.text('투썸플레이스 영수증 · 3품목'), findsOneWidget);
      expect(find.text('21,000원 · 방금 스캔 · 3명'), findsOneWidget);
      // 예시로 연 화면은 서버로 나간 사진이 없다. 전송 배지를 흐리지 않는다.
      expect(find.byKey(const Key('scan-review-sample-badge')), findsOneWidget);
      expect(find.text('예시 영수증 · 서버 전송 없음'), findsOneWidget);
      expect(find.text('EXIF 제거 · 암호화 전송 완료'), findsNothing);

      // 필수 안내 문구는 한 글자도 줄이지 않는다(두 줄로 나눠 그린다).
      expect(scanReviewNoticeLines.join(' '), scanReviewNotice);
      for (final String line in scanReviewNoticeLines) {
        expect(find.text(line), findsOneWidget);
      }
      expect(find.text('값을 눌러 바로 고칠 수 있어요 · 확인 전에는 저장되지 않아요'), findsOneWidget);

      // 품목 3줄과 참여자 줄(현우만 빠진 음료).
      expect(find.text('인식된 품목 3', findRichText: true), findsOneWidget);
      expect(find.text('아메리카노'), findsOneWidget);
      expect(find.text('카페라떼'), findsOneWidget);
      expect(find.text('치즈 케이크'), findsOneWidget);
      expect(textOf(tester, const Key('scan-item-split-label-0')), '3명 나눔');
      expect(
        textOf(tester, const Key('scan-item-split-label-2')),
        '현우 제외 · 2명 나눔',
      );

      // 합계 · 환율 · 1인 금액. 예시는 원화 결제라 환율이 없다.
      expect(textOf(tester, const Key('scan-review-total')), '21,000원');
      expect(
        textOf(tester, const Key('scan-review-rate')),
        '원화 결제 · 환율 없음',
      );
      expect(find.byKey(const Key('scan-review-rate-note')), findsNothing);
      expect(find.byKey(const Key('scan-review-currency')), findsNothing);
      expect(textOf(tester, const Key('scan-review-per-head')), '1인 7,000원');

      // 결제자 공금 · 차수 5차(샘플 모임은 4차까지 있다) · 참여 3명.
      expect(find.text('공금'), findsOneWidget);
      expect(find.text('5차'), findsOneWidget);
      expect(find.text('3명'), findsOneWidget);
      expect(find.byKey(const Key('scan-review-confirm')), findsOneWidget);
    });

    testWidgets('진행 중 모임이 없으면 안내만 띄우고 화면을 열지 않는다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      for (final Party party in controller.parties.toList()) {
        await controller.deleteParty(party.id);
      }
      await tester.pumpAndSettle();

      await tester.tap(find.text('영수증 스캔'));
      await tester.pumpAndSettle();

      expect(find.text('진행 중인 모임이 없어요 · 새 모임을 먼저 만들어 주세요'), findsOneWidget);
      expect(find.text('영수증 사진'), findsNothing);
      expect(find.text('영수증 확인'), findsNothing);
    });

    testWidgets('진행 중 모임이 여럿이면 고르는 시트를 먼저 띄운다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final Party created = await controller.createParty(
        title: '판교 점심',
        memberNames: <String>['민수', '지민'],
      );
      await controller.addExpense(
        party: created,
        expense: Expense(
          id: 'e-created-1',
          title: '김밥',
          originalAmount: 12000,
          isFromPool: true,
          paidAt: DateTime(2026, 12, 15),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('영수증 스캔'));
      await tester.pumpAndSettle();

      expect(find.text('어느 모임에 넣을까요?'), findsOneWidget);
      expect(find.byKey(Key('scan-pick-${created.id}')), findsOneWidget);
      expect(find.byKey(const Key('scan-pick-$_chingdao')), findsOneWidget);

      await tester.tap(find.byKey(Key('scan-pick-${created.id}')));
      await tester.pumpAndSettle();

      // 모임을 고른 뒤에 사진 소스 시트가 뜬다.
      expect(find.text('영수증 사진'), findsOneWidget);
      await tester.tap(find.byKey(const Key('receipt-source-sample')));
      await tester.pumpAndSettle();

      expect(find.text('영수증 확인'), findsOneWidget);
      // 새 모임은 지출이 없으니 1차다.
      expect(find.text('1차'), findsOneWidget);
    });
  });

  group('③-b 영수증 검수 — 품목 인라인 수정', () {
    testWidgets('금액을 인라인으로 고치면 합계·1인 금액이 바로 다시 계산된다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);
      await _openScanFromHome(tester);

      expect(textOf(tester, const Key('scan-review-total')), '21,000원');

      // 수량 2인 아메리카노 줄 금액을 12,000원으로 고치면 단가는 6,000원이 된다.
      await tester.enterText(
        find.byKey(const Key('scan-item-amount-0')),
        '12000',
      );
      await tester.pump();

      expect(textOf(tester, const Key('scan-review-total')), '24,000원');
      expect(textOf(tester, const Key('scan-review-per-head')), '1인 8,000원');

      // 치즈 케이크 줄 금액을 10,000원으로 고치면 합계가 바로 바뀐다.
      await tester.enterText(
        find.byKey(const Key('scan-item-amount-2')),
        '10000',
      );
      await tester.pump();

      expect(textOf(tester, const Key('scan-review-total')), '27,000원');
    });

    testWidgets('이름을 인라인으로 고치면 그대로 저장된다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openScanFromHome(tester);

      await tester.enterText(
        find.byKey(const Key('scan-item-name-0')),
        '소고기 모둠',
      );
      await tester.pump();
      await _confirmAndSave(tester);

      final Expense saved = _party(controller).expenses.last;
      expect(saved.items.first.name, '소고기 모둠');
    });

    testWidgets('품목 수정 시트에서 단가·수량을 바꾸면 합계와 줄이 함께 바뀐다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);
      await _openScanFromHome(tester);

      await tester.tap(find.byKey(const Key('scan-item-edit-1')));
      await tester.pumpAndSettle();
      expect(find.text('품목 수정'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('scan-item-edit-unit')),
        '3000',
      );
      await tester.pump();
      expect(find.text('줄 합계 3,000원'), findsOneWidget);

      await tester.tap(find.byKey(const Key('scan-item-edit-qty-plus')));
      await tester.pump();
      expect(textOf(tester, const Key('scan-item-edit-qty')), '2');
      expect(find.text('줄 합계 6,000원'), findsOneWidget);

      await tester.tap(find.byKey(const Key('scan-item-edit-apply')));
      await tester.pumpAndSettle();

      // 9,000 + 6,000 + 7,000 = 22,000원
      expect(textOf(tester, const Key('scan-review-total')), '22,000원');
      expect(textOf(tester, const Key('scan-item-qty-1')), '×2');
    });

    testWidgets('품목을 직접 추가하고 지울 수 있다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(tester);
      await _openScanFromHome(tester);

      await tester.tap(find.byKey(const Key('scan-review-add-item')));
      await tester.pumpAndSettle();
      expect(find.text('품목 수정'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('scan-item-edit-name')),
        '탄산수',
      );
      await tester.enterText(
        find.byKey(const Key('scan-item-edit-unit')),
        '3000',
      );
      await tester.tap(find.byKey(const Key('scan-item-edit-apply')));
      await tester.pumpAndSettle();

      expect(find.text('탄산수'), findsOneWidget);
      expect(textOf(tester, const Key('scan-review-total')), '24,000원');

      await tester.tap(find.byKey(const Key('scan-item-edit-3')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-item-edit-delete')));
      await tester.pumpAndSettle();

      expect(find.text('탄산수'), findsNothing);
      expect(textOf(tester, const Key('scan-review-total')), '21,000원');
    });

    testWidgets('품목 참여자를 바꾸면 나눔 문구와 저장된 품목 참여자가 바뀐다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openScanFromHome(tester);

      await tester.tap(find.byKey(const Key('scan-item-split-0')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('scan-item-split-member-$_hyunwoo')),
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('scan-item-split-apply')));
      await tester.pumpAndSettle();

      expect(
        textOf(tester, const Key('scan-item-split-label-0')),
        '현우 제외 · 2명 나눔',
      );

      await _confirmAndSave(tester);

      final Expense saved = _party(controller).expenses.last;
      expect(saved.items.first.participantIds, isNot(contains(_hyunwoo)));
      expect(saved.items.first.participantIds.length, 2);
    });

    testWidgets('전체 엔빵으로 바꾸면 품목 없이 인원수로 나눠 저장한다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openScanFromHome(tester);

      await tester.tap(find.byKey(const Key('scan-review-split-all')));
      await tester.pumpAndSettle();

      expect(textOf(tester, const Key('scan-item-split-label-2')), '3명 나눔');

      await tester.tap(find.byKey(const Key('scan-review-confirm')));
      await tester.pumpAndSettle();
      expect(
        textOf(tester, const Key('scan-review-confirm-note')),
        '전체 엔빵은 품목 구분 없이 인원수로 나눠 저장해요.',
      );
      await tester.tap(find.byKey(const Key('scan-review-confirm-save')));
      await tester.pumpAndSettle();

      final Expense saved = _party(controller).expenses.last;
      expect(saved.items, isEmpty);
      expect(saved.participantIds.length, 3);
      expect(saved.originalAmount, 21000);
    });
  });

  group('③-b 영수증 검수 — 결제자·차수·통화', () {
    testWidgets('결제자를 고르면 공금이 아니라 그 사람 선결제로 저장된다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openScanFromHome(tester);

      await tester.tap(find.byKey(const Key('scan-review-payer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-option-$_jimin')));
      await tester.pumpAndSettle();

      expect(find.text('지민'), findsOneWidget);

      await _confirmAndSave(tester);

      final Expense saved = _party(controller).expenses.last;
      expect(saved.isFromPool, isFalse);
      expect(saved.paidByMemberId, _jimin);
    });

    testWidgets('차수를 바꾸면 저장된 차수가 바뀐다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openScanFromHome(tester);

      expect(find.text('5차'), findsOneWidget);
      await tester.tap(find.byKey(const Key('scan-review-round')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-option-2차')));
      await tester.pumpAndSettle();

      await _confirmAndSave(tester);

      expect(_party(controller).expenses.last.roundLabel, '2차');
    });

    testWidgets('통화를 원화로 바꾸면 환율·주의 문구가 사라진다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(tester);
      // 외화(CNY) 영수증을 프록시 응답으로 받아 검수 화면을 연다.
      await _pushScan(
        tester,
        _chingdao,
        withImage: true,
        client: ReceiptProxyClient(
          baseUrl: 'https://proxy.example.workers.dev',
          transport: jsonTransport(successBody()),
        ),
      );

      expect(find.byKey(const Key('scan-review-rate-note')), findsOneWidget);
      expect(find.byKey(const Key('scan-review-currency')), findsOneWidget);

      await tester.tap(find.byKey(const Key('scan-review-currency')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-option-KRW')));
      await tester.pumpAndSettle();

      expect(textOf(tester, const Key('scan-review-total')), '100원');
      expect(textOf(tester, const Key('scan-review-rate')), '원화 결제 · 환율 없음');
      expect(find.byKey(const Key('scan-review-rate-note')), findsNothing);
      expect(find.byKey(const Key('scan-review-currency')), findsNothing);
    });
  });

  group('③-b 영수증 검수 — 2단계 확정', () {
    testWidgets('`확인 · 이 내역 추가` → 시트 저장으로 모임에 지출이 붙는다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final int before = _party(controller).expenses.length;

      await _openScanFromHome(tester);
      await tester.tap(find.byKey(const Key('scan-review-confirm')));
      await tester.pumpAndSettle();

      // 확인 전에는 저장되지 않는다.
      expect(_party(controller).expenses.length, before);
      expect(find.text('투썸플레이스'), findsOneWidget);
      expect(find.text('21,000원'), findsWidgets);
      expect(find.text('1,300원'), findsNothing);

      expect(
        textOf(tester, const Key('scan-review-confirm-note')),
        '품목은 지출 안에 그대로 저장돼요.',
      );

      await tester.tap(find.byKey(const Key('scan-review-confirm-save')));
      await tester.pumpAndSettle();

      final Party party = _party(controller);
      expect(party.expenses.length, before + 1);
      final Expense saved = party.expenses.last;
      expect(saved.title, '투썸플레이스');
      expect(saved.originalAmount, 21000);
      expect(saved.currency, CurrencyCodes.krw);
      expect(saved.exchangeRate, isNull);
      expect(saved.roundLabel, '5차');
      expect(saved.isFromPool, isTrue);
      expect(saved.items.length, 3);
      expect(saved.items[0].quantity, 2);
      expect(saved.participantIds, <String>[
        'sample-minsu',
        'sample-jimin',
        _hyunwoo,
      ]);

      // 화면이 닫히고 홈에 안내가 뜬다.
      expect(find.text('영수증 확인'), findsNothing);
      expect(find.text('투썸플레이스 지출을 추가했어요'), findsOneWidget);
      // 정산 엔진이 새 지출을 반영한다(453,900 + 21,000).
      expect(find.text('474,900원'), findsOneWidget);
    });

    testWidgets('2단계 시트에서 취소하면 저장하지 않고 화면에 남는다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final int before = _party(controller).expenses.length;

      await _openScanFromHome(tester);
      await tester.tap(find.byKey(const Key('scan-review-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-review-confirm-cancel')));
      await tester.pumpAndSettle();

      expect(find.text('영수증 확인'), findsOneWidget);
      expect(_party(controller).expenses.length, before);
    });

    testWidgets('`취소`로 나가면 아무것도 저장되지 않는다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final int before = _party(controller).expenses.length;

      await _openScanFromHome(tester);
      await tester.tap(find.byKey(const Key('scan-review-cancel')));
      await tester.pumpAndSettle();

      expect(find.text('영수증 확인'), findsNothing);
      expect(_party(controller).expenses.length, before);
    });

    testWidgets('가게 이름을 비우면 이전 이름을 그대로 둔다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(tester);

      await _openScanFromHome(tester);
      await tester.tap(find.byKey(const Key('scan-review-store')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('scan-review-store-name')),
        ' ',
      );
      await tester.tap(find.byKey(const Key('scan-review-store-save')));
      await tester.pumpAndSettle();

      expect(find.text('투썸플레이스 영수증 · 3품목'), findsOneWidget);
    });

    testWidgets('금액이 0이면 저장하지 않고 안내한다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final int before = _party(controller).expenses.length;

      await _openScanFromHome(tester);
      for (int i = 0; i < 3; i++) {
        await tester.enterText(find.byKey(Key('scan-item-amount-$i')), '0');
      }
      await tester.pump();
      expect(textOf(tester, const Key('scan-review-total')), '0원');

      await tester.tap(find.byKey(const Key('scan-review-confirm')));
      await tester.pumpAndSettle();

      expect(find.text('금액을 적어 주세요'), findsOneWidget);
      expect(find.text('이 내역을 추가할까요?'), findsNothing);
      expect(_party(controller).expenses.length, before);
    });

    testWidgets('가게 이름을 고치면 지출명이 그대로 바뀐다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);

      await _openScanFromHome(tester);
      await tester.tap(find.byKey(const Key('scan-review-store')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('scan-review-store-name')),
        '용가훠궈',
      );
      await tester.tap(find.byKey(const Key('scan-review-store-save')));
      await tester.pumpAndSettle();

      expect(find.text('용가훠궈 영수증 · 3품목'), findsOneWidget);

      await _confirmAndSave(tester);
      expect(_party(controller).expenses.last.title, '용가훠궈');
    });
  });

  group('③-b 영수증 검수 — 원장 진입·프록시 연동', () {
    testWidgets('원장 `+ 지출 추가` 시트의 영수증 스캔 탭으로 들어간다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('home-party-card-$_chingdao')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('ledger-add-expense')));
      await tester.pumpAndSettle();

      // 직접 입력 폼이 먼저 뜬다.
      expect(find.byKey(const Key('add-expense-title')), findsOneWidget);
      await tester.tap(find.byKey(const Key('add-expense-tab-scan')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('add-expense-title')), findsNothing);
      expect(find.text('영수증 사진으로 품목까지'), findsOneWidget);

      await tester.tap(find.byKey(const Key('add-expense-scan')));
      await tester.pumpAndSettle();

      // 사진을 고르기 전에 어디서 가져올지 고른다. 여기서는 예시로 화면만 본다.
      expect(find.text('영수증 사진'), findsOneWidget);
      await tester.tap(find.byKey(const Key('receipt-source-sample')));
      await tester.pumpAndSettle();

      expect(find.text('영수증 확인'), findsOneWidget);
      expect(find.text('투썸플레이스 영수증 · 3품목'), findsOneWidget);
    });

    testWidgets('사진을 보내면 프록시가 읽은 품목으로 검수 화면이 채워진다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);

      final FakeTransport transport = jsonTransport(
        successBody(
          storeName: '이자카야',
          total: 2400,
          items: <Map<String, Object?>>[
            <String, Object?>{'name': '사케', 'quantity': 2, 'unitAmount': 800},
            <String, Object?>{'name': '안주 세트', 'unitAmount': 800},
          ],
        ),
      );
      await _pushScan(
        tester,
        _chingdao,
        withImage: true,
        client: ReceiptProxyClient(
          baseUrl: 'https://proxy.example.workers.dev',
          transport: transport,
        ),
      );

      expect(transport.calls, 1);
      expect(find.text('이자카야 영수증 · 2품목'), findsOneWidget);
      expect(textOf(tester, const Key('scan-review-total')), '468,000원');
      expect(find.text('사케'), findsOneWidget);
    });

    testWidgets('프록시가 실패하면 안내하고, 예시로 보기로 넘어갈 수 있다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      await pumpApp(tester);

      final FakeTransport transport = jsonTransport('', statusCode: 429);
      await _pushScan(
        tester,
        _chingdao,
        withImage: true,
        client: ReceiptProxyClient(
          baseUrl: 'https://proxy.example.workers.dev',
          transport: transport,
        ),
      );

      expect(find.text('오늘 영수증 스캔 횟수를 다 썼어요. 내일 다시 시도해 주세요'), findsOneWidget);

      await tester.tap(find.byKey(const Key('scan-review-use-demo')));
      await tester.pumpAndSettle();

      expect(find.text('투썸플레이스 영수증 · 3품목'), findsOneWidget);
    });

    testWidgets('프록시 설정이 없으면 프리셋으로 바로 검수한다', (WidgetTester tester) async {
      useTallSurface(tester);
      await pumpApp(tester);

      await _pushScan(
        tester,
        _chingdao,
        client: ReceiptProxyClient(transport: jsonTransport('')),
      );

      expect(find.text('투썸플레이스 영수증 · 3품목'), findsOneWidget);
      expect(ScanPresets.demoReceipt().isDemo, isTrue);
    });
  });
}
