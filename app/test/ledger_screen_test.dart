import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

/// 칭다오 샘플의 참여자 id — `SampleParties`와 같다.
const String _hyunwoo = 'sample-hyunwoo';
const String _minsu = 'sample-minsu';

Future<PartyController> _openLedger(WidgetTester tester) async {
  useTallSurface(tester);
  final PartyController controller = await pumpApp(tester);
  await tester.tap(find.byKey(const Key('home-party-card-sample-chingdao')));
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  group('② 모임 상세 — 요약 · 차수 · 참여자 토글', () {
    testWidgets('상단 요약에 걷은 공금·총 지출·내 정산이 엔진 계산으로 뜬다', (
      WidgetTester tester,
    ) async {
      await _openLedger(tester);

      expect(find.text('걷은 공금'), findsOneWidget);
      expect(textOf(tester, const Key('ledger-summary-total')), '453,900원');
      expect(textOf(tester, const Key('ledger-my-net')), '1,300원');
      expect(textOf(tester, const Key('ledger-my-net-direction')), '받을 돈');
      // 총무가 2차에서 개인 돈으로 먼저 낸 3,900원 안내
      expect(find.text('총무가 3,900원 먼저 냈어요 · 맥주집 · 원다오'), findsOneWidget);
      // 참여자 칩 3명 + 추가
      expect(
        find.byKey(const Key('ledger-member-sample-minsu')),
        findsOneWidget,
      );
      expect(find.text('+ 추가'), findsOneWidget);
    });

    testWidgets('차수 탭을 누르면 그 차수 지출만 남는다', (WidgetTester tester) async {
      await _openLedger(tester);

      expect(find.text('훠궈 · 용가훠궈'), findsOneWidget);
      expect(find.text('맥주집 · 원다오'), findsOneWidget);
      expect(find.text('야시장 · 타이둥'), findsOneWidget);
      expect(find.text('마사지'), findsOneWidget);

      await tester.tap(find.byKey(const Key('round-tab-2차')));
      await tester.pumpAndSettle();

      expect(find.text('맥주집 · 원다오'), findsOneWidget);
      expect(find.text('훠궈 · 용가훠궈'), findsNothing);
      expect(find.text('야시장 · 타이둥'), findsNothing);

      await tester.tap(find.byKey(const Key('round-tab-all')));
      await tester.pumpAndSettle();

      expect(find.text('훠궈 · 용가훠궈'), findsOneWidget);
      expect(find.text('야시장 · 타이둥'), findsOneWidget);
    });

    testWidgets('참여자 칩을 끄면 정산이 즉시 다시 계산되어 요약이 바뀐다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openLedger(tester);
      final Key hyunwooChip = const Key(
        'expense-chip-sample-e3-sample-hyunwoo',
      );

      expect(textOf(tester, const Key('ledger-my-net')), '1,300원');
      expect(textOf(tester, const Key('ledger-my-net-direction')), '받을 돈');

      // 3차 야시장(195,000원)에서 현우를 뺀다 → 남은 두 명이 나눠 부담이 커진다.
      await tester.tap(find.byKey(hyunwooChip));
      await tester.pumpAndSettle();

      expect(textOf(tester, const Key('ledger-my-net')), '31,200원');
      expect(textOf(tester, const Key('ledger-my-net-direction')), '보낼 돈');
      // 총 지출은 참여자와 무관하게 그대로다.
      expect(textOf(tester, const Key('ledger-summary-total')), '453,900원');

      final Party party = controller.partyById('sample-chingdao')!;
      final Expense nightMarket = party.expenses.firstWhere(
        (Expense expense) => expense.id == 'sample-e3',
      );
      expect(nightMarket.participantIds, <String>[_minsu, 'sample-jimin']);
      // 1차·2차의 인원은 그대로다(차수는 서로 독립).
      final Expense huoguo = party.expenses.firstWhere(
        (Expense expense) => expense.id == 'sample-e1',
      );
      expect(huoguo.participantIds.length, 3);

      // 다시 켜면 원래 금액으로 돌아온다.
      await tester.tap(find.byKey(hyunwooChip));
      await tester.pumpAndSettle();

      expect(textOf(tester, const Key('ledger-my-net')), '1,300원');
      expect(textOf(tester, const Key('ledger-my-net-direction')), '받을 돈');
    });

    testWidgets('2차에서 뺀 사람은 3차에서 다시 켜고, 품목별 지출의 인원도 함께 바뀐다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openLedger(tester);

      // 2차는 이미 현우가 빠져 있다 → `제외` 라벨이 붙는다.
      expect(find.text('제외'), findsOneWidget);

      // 1차(품목별)에서 현우를 빼면 품목 참여자도 함께 좁혀진다.
      await tester.tap(
        find.byKey(const Key('expense-chip-sample-e1-sample-hyunwoo')),
      );
      await tester.pumpAndSettle();

      final Party party = controller.partyById('sample-chingdao')!;
      final Expense huoguo = party.expenses.firstWhere(
        (Expense expense) => expense.id == 'sample-e1',
      );
      expect(huoguo.participantIds, <String>[_minsu, 'sample-jimin']);
      for (final ExpenseItem item in huoguo.items) {
        expect(item.participantIds.contains(_hyunwoo), isFalse);
      }
      expect(find.text('제외'), findsNWidgets(2));
    });

    testWidgets('지출 추가 바텀시트로 넣은 지출이 목록과 요약에 반영된다', (WidgetTester tester) async {
      final PartyController controller = await _openLedger(tester);

      await tester.tap(find.byKey(const Key('ledger-add-expense')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('add-expense-title')), '택시');
      await tester.enterText(
        find.byKey(const Key('add-expense-amount')),
        '100',
      );
      await tester.pump();

      expect(find.text('5차'), findsWidgets);

      await tester.ensureVisible(find.byKey(const Key('add-expense-save')));
      await tester.tap(find.byKey(const Key('add-expense-save')));
      await tester.pumpAndSettle();

      final Party party = controller.partyById('sample-chingdao')!;
      expect(party.expenses.length, 5);
      final Expense taxi = party.expenses.last;
      expect(taxi.title, '택시');
      expect(taxi.currency, CurrencyCodes.cny);
      expect(taxi.exchangeRate, 195);
      expect(taxi.roundLabel, '5차');
      expect(taxi.isFromPool, isTrue);

      // 100 CNY × 195 = 19,500원이 더해진다.
      expect(textOf(tester, const Key('ledger-summary-total')), '473,400원');
      expect(find.text('택시'), findsOneWidget);
      expect(find.byKey(const Key('round-tab-5차')), findsOneWidget);
    });

    testWidgets('참여자를 추가하면 칩이 늘고, 길게 눌러 총무를 바꿀 수 있다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openLedger(tester);

      await tester.tap(find.text('+ 추가'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('ledger-add-member-name')),
        '서연',
      );
      await tester.tap(find.byKey(const Key('ledger-add-member-confirm')));
      await tester.pumpAndSettle();

      final Party added = controller.partyById('sample-chingdao')!;
      expect(added.memberCount, 4);
      expect(added.members.last.name, '서연');

      // 지민을 길게 눌러 총무로 바꾼다.
      await tester.longPress(
        find.byKey(const Key('ledger-member-sample-jimin')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ledger-change-leader-confirm')));
      await tester.pumpAndSettle();

      final Party changed = controller.partyById('sample-chingdao')!;
      expect(changed.members.firstWhere((Member m) => m.isLeader).name, '지민');
      expect(changed.members.where((Member m) => m.isLeader).length, 1);
    });

    testWidgets('모임 메뉴에서 지우면 홈 목록에서도 사라진다', (WidgetTester tester) async {
      final PartyController controller = await _openLedger(tester);

      await tester.tap(find.byTooltip('모임 메뉴'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('모임 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ledger-delete-confirm')));
      await tester.pumpAndSettle();

      expect(controller.partyById('sample-chingdao'), isNull);
      expect(controller.parties.length, 0);
      expect(
        find.byKey(const Key('home-party-card-sample-chingdao')),
        findsNothing,
      );
      expect(find.text('완료 0'), findsOneWidget);
      expect(find.text('아직 모임이 없어요'), findsOneWidget);
    });

    testWidgets('정산 결과 보기를 누르면 정산 결과 화면으로 이동한다', (WidgetTester tester) async {
      await _openLedger(tester);

      await tester.tap(find.byKey(const Key('ledger-settle')));
      await tester.pumpAndSettle();

      // 임시 시트 대신 ④ 정산 결과 화면이 열린다.
      expect(find.text('정산 결과'), findsOneWidget);
      expect(find.text('누가 누구에게'), findsOneWidget);
      expect(textOf(tester, const Key('settlement-zero-sum')), '0원');
      expect(
        textOf(tester, const Key('settlement-balance-sample-jimin')),
        '보냄 2,600원',
      );
    });
  });
}
