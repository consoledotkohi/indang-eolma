import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

/// 클립보드에 넣어 둔 글자를 `클립보드 붙여넣기`가 읽게 한다.
void _mockClipboard(WidgetTester tester, String text) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (MethodCall call) async {
      if (call.method == 'Clipboard.getData') {
        return <String, dynamic>{'text': text};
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
}

/// 홈에서 `메모·문자` 퀵바를 눌러 일괄 추가 화면을 연다.
Future<PartyController> _openFromHome(WidgetTester tester) async {
  useTallSurface(tester);
  final PartyController controller = await pumpApp(tester);
  await tester.tap(find.byKey(const Key('home-quick-memo')));
  await tester.pumpAndSettle();
  return controller;
}

/// 모임 상세에서 `+ 지출 추가` → `메모 붙여넣기` 탭으로 연다.
Future<PartyController> _openFromLedger(WidgetTester tester) async {
  useTallSurface(tester);
  final PartyController controller = await pumpApp(tester);
  await tester.tap(find.byKey(const Key('home-party-card-sample-chingdao')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('ledger-add-expense')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('add-expense-tab-memo')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('add-expense-memo')));
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  group('③-c 메모·문자 일괄 추가', () {
    testWidgets('홈 퀵바의 메모·문자가 붙여넣은 3줄을 저장하고 홈으로 돌아온다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openFromHome(tester);
      expect(find.text('메모 일괄 추가'), findsOneWidget);

      _mockClipboard(tester, '뭐뭐 5000\n올영 10384390\n밥밥 393939');
      await tester.tap(find.byKey(const Key('memo-paste')));
      await tester.pumpAndSettle();

      // 줄 수만큼 미리보기가 뜨고 CTA가 건수를 알린다.
      expect(find.byKey(const Key('memo-row-1')), findsOneWidget);
      expect(find.byKey(const Key('memo-row-2')), findsOneWidget);
      expect(find.byKey(const Key('memo-row-3')), findsOneWidget);
      expect(textOf(tester, const Key('memo-count')), '3');
      expect(find.text('3건 지출 한 번에 추가'), findsOneWidget);

      // 저장은 addExpenses 한 번 — 컨트롤러 알림도 1회여야 한다.
      int notified = 0;
      controller.addListener(() => notified++);

      await tester.tap(find.byKey(const Key('memo-save')));
      await tester.pumpAndSettle();

      expect(notified, 1);
      final Party party = controller.partyById('sample-chingdao')!;
      expect(party.expenses.length, 7);
      final List<Expense> added = party.expenses.skip(4).toList();
      expect(added.map((Expense expense) => expense.title), <String>[
        '뭐뭐',
        '올영',
        '밥밥',
      ]);
      expect(added.map((Expense expense) => expense.originalAmount), <double>[
        5000,
        10384390,
        393939,
      ]);
      for (final Expense expense in added) {
        // 통화 표시가 없는 줄은 모임 기본 통화(칭다오 = CNY)로 읽는다.
        expect(expense.currency, CurrencyCodes.cny);
        // 차수가 없는 줄은 모임의 다음 차수(5차)로 들어간다.
        expect(expense.roundLabel, '5차');
        expect(expense.exchangeRate, 195);
        expect(expense.isFromPool, isTrue);
        expect(expense.participantIds.length, 3);
      }

      // 화면이 닫히고 홈에 건수 스낵바가 뜬다.
      expect(find.text('인당얼마'), findsOneWidget);
      expect(find.text('3건 지출을 추가했어요'), findsOneWidget);
    });

    testWidgets('예시 불러오기로 미리보기를 만들고 줄마다 이름·금액·통화·차수·참여자를 고친다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openFromHome(tester);

      await tester.tap(find.byKey(const Key('memo-example')));
      await tester.pumpAndSettle();
      expect(find.text('3건 지출 한 번에 추가'), findsOneWidget);

      // 1번째 줄: 이름·금액을 고치고 통화를 CNY, 차수를 5차로 바꾼다.
      await tester.enterText(find.byKey(const Key('memo-title-1')), '커피');
      await tester.enterText(find.byKey(const Key('memo-amount-1')), '4500');
      await tester.pump();
      await tester.tap(find.byKey(const Key('memo-currency-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('CNY').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('memo-round-1')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('5차').last);
      await tester.pumpAndSettle();

      // 2번째 줄: 현우를 뺀다.
      await tester.tap(find.byKey(const Key('memo-member-2-sample-hyunwoo')));
      await tester.pumpAndSettle();

      // 3번째 줄: 지운다.
      await tester.tap(find.byKey(const Key('memo-delete-3')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('memo-row-3')), findsNothing);
      expect(find.text('2건 지출 한 번에 추가'), findsOneWidget);

      await tester.tap(find.byKey(const Key('memo-save')));
      await tester.pumpAndSettle();

      final Party party = controller.partyById('sample-chingdao')!;
      expect(party.expenses.length, 6);
      final Expense coffee = party.expenses[4];
      expect(coffee.title, '커피');
      expect(coffee.originalAmount, 4500);
      expect(coffee.currency, CurrencyCodes.cny);
      expect(coffee.roundLabel, '5차');
      // 모임 기본 통화(CNY)에 모임 기본 환율(195)이 붙는다.
      expect(coffee.exchangeRate, 195);

      final Expense second = party.expenses[5];
      expect(second.title, '카페');
      expect(second.roundLabel, '5차');
      expect(second.participantIds, <String>['sample-minsu', 'sample-jimin']);
    });

    testWidgets('읽지 못한 줄과 합계 줄은 앰버 경고로 알려 준다', (WidgetTester tester) async {
      await _openFromHome(tester);

      await tester.enterText(
        find.byKey(const Key('memo-input')),
        '뭐뭐 5000\n점심은 김밥\n합계 8,000원',
      );
      await tester.pumpAndSettle();

      expect(find.text('1건 지출 한 번에 추가'), findsOneWidget);
      expect(find.byKey(const Key('memo-unparsed')), findsOneWidget);
      expect(find.text('확인할 줄 2개'), findsOneWidget);
      expect(find.text('2번째 줄 · 점심은 김밥'), findsOneWidget);
      expect(find.text('3번째 줄 · 합계 8,000원'), findsOneWidget);
      expect(find.text('금액을 찾지 못했어요'), findsOneWidget);
    });

    testWidgets('아무 줄도 읽지 못하면 저장 버튼이 잠기고 안내 카드가 뜬다', (
      WidgetTester tester,
    ) async {
      await _openFromHome(tester);

      await tester.enterText(find.byKey(const Key('memo-input')), '메모만 적음');
      await tester.pumpAndSettle();

      expect(find.text('읽은 지출이 없어요'), findsOneWidget);
      final FilledButton save = tester.widget<FilledButton>(
        find.byKey(const Key('memo-save')),
      );
      expect(save.onPressed, isNull);
    });

    testWidgets('뒤로 닫으면 지출을 저장하지 않는다', (WidgetTester tester) async {
      final PartyController controller = await _openFromHome(tester);

      await tester.tap(find.byKey(const Key('memo-example')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('memo-back')));
      await tester.pumpAndSettle();

      expect(controller.partyById('sample-chingdao')!.expenses.length, 4);
      expect(find.text('인당얼마'), findsOneWidget);
    });

    testWidgets('모임 상세의 지출 추가 시트 메모 탭에서도 열리고 목록·요약에 바로 반영된다', (
      WidgetTester tester,
    ) async {
      final PartyController controller = await _openFromLedger(tester);
      expect(find.text('메모 일괄 추가'), findsOneWidget);

      // 모임 통화가 CNY여도 `원`을 적은 줄은 원화로 저장된다.
      await tester.enterText(
        find.byKey(const Key('memo-input')),
        '택시 12,000원\n훠궈 10',
      );
      await tester.pumpAndSettle();
      expect(find.text('2건 지출 한 번에 추가'), findsOneWidget);

      await tester.tap(find.byKey(const Key('memo-save')));
      await tester.pumpAndSettle();

      final Party party = controller.partyById('sample-chingdao')!;
      expect(party.expenses.length, 6);
      final Expense taxi = party.expenses[4];
      expect(taxi.currency, CurrencyCodes.krw);
      expect(taxi.originalAmount, 12000);
      final Expense huoguo = party.expenses[5];
      expect(huoguo.currency, CurrencyCodes.cny);
      expect(huoguo.originalAmount, 10);
      expect(huoguo.exchangeRate, 195);

      // 목록·요약: 453,900 + 12,000 + 1,950 = 467,850원
      expect(find.text('택시'), findsOneWidget);
      expect(textOf(tester, const Key('ledger-summary-total')), '467,850원');
      expect(find.text('2건 지출을 추가했어요'), findsOneWidget);
    });

    testWidgets('진행 중 모임이 여럿이면 고르는 시트가 먼저 뜬다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await controller.createParty(
        title: '두 번째 모임',
        memberNames: <String>['가', '나'],
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('home-quick-memo')));
      await tester.pumpAndSettle();

      expect(find.text('어느 모임에 넣을까요?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('memo-pick-sample-chingdao')));
      await tester.pumpAndSettle();
      expect(find.text('메모 일괄 추가'), findsOneWidget);
    });

    testWidgets('진행 중 모임이 없으면 안내만 띄운다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(
        tester,
        seedSamples: false,
      );

      await tester.tap(find.byKey(const Key('home-quick-memo')));
      await tester.pumpAndSettle();

      expect(find.text('메모 일괄 추가'), findsNothing);
      expect(find.text('진행 중인 모임이 없어요 · 새 모임을 먼저 만들어 주세요'), findsOneWidget);
      expect(controller.parties, isEmpty);
    });
  });
}
