import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

/// 칭다오 샘플의 지출·참여자 id — `SampleParties`와 같다.
const String _massage = 'sample-e4';
const String _minsu = 'sample-minsu';
const String _jimin = 'sample-jimin';
const String _hyunwoo = 'sample-hyunwoo';

/// 홈 → 모임 상세 → 정산 결과로 들어간다.
Future<PartyController> _openSettlement(WidgetTester tester) async {
  useTallSurface(tester);
  final PartyController controller = await pumpApp(tester);
  await tester.tap(find.byKey(const Key('home-party-card-sample-chingdao')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('ledger-settle')));
  await tester.pumpAndSettle();
  return controller;
}

Party _party(PartyController controller) =>
    controller.partyById('sample-chingdao')!;

Expense _expense(PartyController controller, String id) =>
    _party(controller).expenses.firstWhere((Expense e) => e.id == id);

void main() {
  group('④ 정산 결과 — 환율 3모드 · 참여자별 정산 · 최소 송금', () {
    testWidgets('지출마다 적용 환율·원화 금액·추정 여부가 뜬다', (WidgetTester tester) async {
      final PartyController controller = await _openSettlement(tester);

      // 마지막 외화 지출(4차)이 펼쳐진 채로 열린다.
      expect(find.byKey(const Key('fx-card-$_massage')), findsOneWidget);
      expect(textOf(tester, const Key('fx-rate-$_massage')), '카드 청구액');
      expect(textOf(tester, const Key('fx-amount-$_massage')), '235,500원');
      // 청구액으로 덮은 지출은 추정이 아니다 — 앰버 배지·주의 문구가 없다.
      expect(find.byKey(Key('fx-tag-$_massage')), findsOneWidget);
      expect(find.text('확정'), findsOneWidget);
      expect(find.byKey(Key('fx-est-note-$_massage')), findsNothing);

      // 접힌 1차는 저장된 결제일 환율 195.00원으로 계산돼 있다.
      expect(textOf(tester, const Key('fx-amount-sample-e1')), '19,500원');
      expect(find.byKey(const Key('fx-tag-sample-e1')), findsOneWidget);

      // 환율 방식 세그먼트 3개가 모두 있다.
      for (final String mode in <String>[
        'paymentDate',
        'settlementDate',
        'manual',
      ]) {
        expect(find.byKey(Key('fx-mode-$_massage-$mode')), findsOneWidget);
      }
      expect(_expense(controller, _massage).rateMode, RateMode.manual);
    });

    testWidgets('참여자별 소비·받음/보냄과 최소 송금이 엔진 값으로 뜬다', (WidgetTester tester) async {
      await _openSettlement(tester);

      expect(find.text('참여자별 정산 · 1원 단위'), findsOneWidget);
      expect(
        textOf(tester, const Key('settlement-spent-$_minsu')),
        '소비 152,600',
      );
      expect(
        textOf(tester, const Key('settlement-balance-$_minsu')),
        '받음 1,300원',
      );
      expect(
        textOf(tester, const Key('settlement-balance-$_jimin')),
        '보냄 2,600원',
      );
      expect(
        textOf(tester, const Key('settlement-balance-$_hyunwoo')),
        '받음 1,300원',
      );

      // 최소 송금 2건: 지민 → 민수, 지민 → 현우
      expect(find.text('최소 2건'), findsOneWidget);
      expect(
        textOf(tester, const Key('settlement-transfer-$_jimin-$_minsu')),
        '1,300원',
      );
      expect(
        textOf(tester, const Key('settlement-transfer-$_jimin-$_hyunwoo')),
        '1,300원',
      );
      expect(textOf(tester, const Key('settlement-zero-sum')), '0원');

      // 하단 요약 — 총 지출·1인 평균·적용 환율 모드
      expect(textOf(tester, const Key('settlement-total')), '453,900원');
      expect(textOf(tester, const Key('settlement-average')), '151,300원');
      expect(
        textOf(tester, const Key('settlement-rate-summary')),
        '결제일 3건 · 청구액 1건',
      );
    });

    testWidgets('정산일 환율로 바꾸면 198.00원으로 다시 계산되고 추정 안내가 뜬다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openSettlement(tester);

      await tester.tap(
        find.byKey(const Key('fx-mode-$_massage-settlementDate')),
      );
      await tester.pumpAndSettle();

      // 청구액이 있으면 지우기 전에 한 번 묻는다.
      expect(find.text('청구액을 지울까요?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('fx-drop-charge-confirm')));
      await tester.pumpAndSettle();

      final Expense changed = _expense(controller, _massage);
      expect(changed.rateMode, RateMode.settlementDate);
      expect(changed.krwOverride, isNull);

      expect(textOf(tester, const Key('fx-rate-$_massage')), '1 CNY = 198.00원');
      expect(textOf(tester, const Key('fx-amount-$_massage')), '237,600원');
      expect(find.byKey(Key('fx-est-note-$_massage')), findsOneWidget);
      expect(
        find.text('환율 변동·카드 수수료로 추정치이며 실제 청구액과 다를 수 있습니다.'),
        findsOneWidget,
      );
      // 총 지출·1인 평균·잔액이 새 환율로 즉시 갱신된다.
      expect(textOf(tester, const Key('settlement-total')), '456,000원');
      expect(
        textOf(tester, const Key('settlement-balance-$_jimin')),
        '보냄 3,300원',
      );
      expect(textOf(tester, const Key('settlement-zero-sum')), '0원');
      expect(
        textOf(tester, const Key('settlement-rate-summary')),
        '결제일 3건 · 정산일 1건',
      );
    });

    testWidgets('직접 입력으로 카드 청구액을 넣으면 그 금액이 그대로 반영된다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openSettlement(tester);

      await tester.tap(find.byKey(const Key('fx-mode-$_massage-manual')));
      await tester.pumpAndSettle();

      expect(find.text('환율 직접 입력'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('fx-edit-charge')), '240000');
      await tester.tap(find.byKey(const Key('fx-edit-save')));
      await tester.pumpAndSettle();

      final Expense changed = _expense(controller, _massage);
      expect(changed.rateMode, RateMode.manual);
      expect(changed.krwOverride, 240000);

      expect(textOf(tester, const Key('fx-amount-$_massage')), '240,000원');
      expect(textOf(tester, const Key('settlement-total')), '458,400원');
      // 청구액이 확정됐으니 추정 문구는 사라진다.
      expect(find.byKey(Key('fx-est-note-$_massage')), findsNothing);
    });

    testWidgets('직접 입력에 환율만 넣으면 환율로 계산한다', (WidgetTester tester) async {
      final PartyController controller = await _openSettlement(tester);

      await tester.tap(find.byKey(const Key('fx-edit-$_massage')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('fx-edit-rate')), '190');
      await tester.enterText(find.byKey(const Key('fx-edit-charge')), '');
      await tester.tap(find.byKey(const Key('fx-edit-save')));
      await tester.pumpAndSettle();

      final Expense changed = _expense(controller, _massage);
      expect(changed.exchangeRate, 190);
      expect(changed.krwOverride, isNull);
      // 1,200 CNY × 190 = 228,000원
      expect(textOf(tester, const Key('fx-amount-$_massage')), '228,000원');
    });

    testWidgets('절사 단위를 10원·100원으로 바꾸면 즉시 저장하고 다시 계산한다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openSettlement(tester);

      expect(find.text('참여자별 정산 · 1원 단위'), findsOneWidget);
      expect(_party(controller).roundingUnit, RoundingUnit.one);

      await tester.tap(find.byKey(const Key('settlement-round-100')));
      await tester.pumpAndSettle();

      expect(_party(controller).roundingUnit, RoundingUnit.hundred);
      expect(find.text('참여자별 정산 · 100원 단위'), findsOneWidget);
      // 절사 뒤에도 잔액 합계는 0원이다(차액은 총무가 흡수).
      expect(textOf(tester, const Key('settlement-zero-sum')), '0원');

      await tester.tap(find.byKey(const Key('settlement-round-10')));
      await tester.pumpAndSettle();
      expect(_party(controller).roundingUnit, RoundingUnit.ten);
      expect(find.text('참여자별 정산 · 10원 단위'), findsOneWidget);
    });

    testWidgets('정산 완료 처리 → 진행 중으로 되돌리기가 저장된다', (WidgetTester tester) async {
      final PartyController controller = await _openSettlement(tester);

      await tester.tap(find.byKey(const Key('settlement-menu')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement-toggle-settle')));
      await tester.pumpAndSettle();

      final Party settled = _party(controller);
      expect(settled.isSettled, isTrue);
      expect(settled.settledAt, isNotNull);
      expect(find.text('완료'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settlement-menu')));
      await tester.pumpAndSettle();
      expect(find.text('진행 중으로 되돌리기'), findsOneWidget);
      await tester.tap(find.byKey(const Key('settlement-toggle-settle')));
      await tester.pumpAndSettle();

      final Party reopened = _party(controller);
      expect(reopened.isSettled, isFalse);
      expect(reopened.settledAt, isNull);
      expect(find.text('완료'), findsNothing);
    });

    testWidgets('복사 버튼이 보낼 돈과 총무 계좌를 클립보드에 넣는다', (WidgetTester tester) async {
      final List<String> copied = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async {
          if (call.method == 'Clipboard.setData') {
            final Map<Object?, Object?> args =
                call.arguments as Map<Object?, Object?>;
            copied.add('${args['text']}');
          }
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      await _openSettlement(tester);

      await tester.tap(find.byKey(const Key('settlement-copy-transfers')));
      await tester.pumpAndSettle();

      expect(copied.last, contains('지민 → 민수 1,300원'));
      expect(copied.last, contains('지민 → 현우 1,300원'));
      expect(copied.last, contains('신한은행 110-123-456789 · 민수'));
      expect(find.text('보낼 돈을 복사했어요'), findsOneWidget);

      await tester.tap(find.byKey(const Key('settlement-copy-account')));
      await tester.pumpAndSettle();

      expect(copied.last, '신한은행 110-123-456789 · 민수');
      expect(find.text('계좌번호를 복사했어요'), findsOneWidget);
    });

    testWidgets('상단 공유·하단 CTA가 공유 미리보기로 이어진다', (WidgetTester tester) async {
      await _openSettlement(tester);

      await tester.tap(find.byKey(const Key('settlement-share')));
      await tester.pumpAndSettle();

      expect(find.text('공유 미리보기'), findsOneWidget);
      expect(find.byKey(const Key('share-save-image')), findsOneWidget);
    });
  });
}
