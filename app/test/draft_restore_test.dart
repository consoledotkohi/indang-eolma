import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/scan/receipt_proxy_client.dart';
import 'package:indang_eolma/core/scan/scan_draft.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/features/scan_review/scan_review_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/fake_transport.dart';
import 'support/jpeg_fixture.dart';
import 'support/pump_app.dart';

const String _chingdao = 'sample-chingdao';
const String _jimin = 'sample-jimin';
const String _hyunwoo = 'sample-hyunwoo';

/// 홈 퀵바 `메모·문자`로 메모 일괄 추가 화면을 연다(진행 중 모임 1개).
Future<void> _openMemo(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('home-quick-memo')));
  await tester.pumpAndSettle();
}

/// 홈 퀵바 `영수증 스캔`으로 검수 화면을 연다(사진 소스 시트 → 샘플 영수증).
Future<void> _openScan(WidgetTester tester) async {
  await tester.tap(find.text('영수증 스캔'));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('receipt-source-sample')));
  await tester.pumpAndSettle();
}

/// 검수 화면 라우트를 직접 밀어 넣는다(새 사진 스캔 테스트용).
Future<void> _pushScanWithPhoto(
  WidgetTester tester,
  ReceiptProxyClient client,
) async {
  final NavigatorState navigator = tester.state<NavigatorState>(
    find.byType(Navigator).first,
  );
  unawaited(
    navigator.push(
      ScanReviewScreen.route(
        _chingdao,
        imageBytes: buildTestJpeg(),
        client: client,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 입력창(TextField)에 지금 들어 있는 글자.
String _fieldText(WidgetTester tester, Key key) {
  return tester.widget<TextField>(find.byKey(key)).controller?.text ?? '';
}

Party _party(PartyController controller) => controller.partyById(_chingdao)!;

void main() {
  group('Commit 7 — 메모 일괄 추가 임시 저장·복구', () {
    testWidgets('쓰다 뒤로 나갔다 다시 열면 고친 값 그대로 복구되고, 초안 비우기로 새로 시작한다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openMemo(tester);

      await tester.tap(find.byKey(const Key('memo-example')));
      await tester.pumpAndSettle();
      expect(textOf(tester, const Key('memo-count')), '3');

      // 1번째 줄 이름·금액을 고치고, 결제자를 지민으로, 2번째 줄에서 현우를 뺀다.
      await tester.enterText(find.byKey(const Key('memo-title-1')), '커피');
      await tester.enterText(find.byKey(const Key('memo-amount-1')), '4500');
      await tester.pump();
      await tester.tap(find.byKey(const Key('memo-payer-$_jimin')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('memo-member-2-$_hyunwoo')));
      await tester.pumpAndSettle();
      // 3번째 줄은 지운다.
      await tester.tap(find.byKey(const Key('memo-delete-3')));
      await tester.pumpAndSettle();

      // 뒤로 나가면 그 자리에서 초안이 저장된다(디바운스를 기다리지 않아도).
      await tester.tap(find.byKey(const Key('memo-back')));
      await tester.pumpAndSettle();

      final MemoDraft stored = controller.memoDraft(_chingdao)!;
      expect(stored.payerId, _jimin);
      expect(stored.lines.length, 2);
      expect(stored.lines.first.title, '커피');
      expect(stored.lines.first.amount, 4500);
      expect(stored.lines.last.participantIds, <String>[
        'sample-minsu',
        _jimin,
      ]);

      // 다시 열면 배너와 함께 고친 값이 그대로 돌아온다.
      await _openMemo(tester);
      expect(find.byKey(const Key('memo-draft-banner')), findsOneWidget);
      expect(find.text('작성 중이던 메모를 불러왔어요'), findsOneWidget);
      expect(textOf(tester, const Key('memo-count')), '2');
      expect(_fieldText(tester, const Key('memo-title-1')), '커피');
      expect(_fieldText(tester, const Key('memo-amount-1')), '4,500');
      expect(_fieldText(tester, const Key('memo-title-2')), '카페');
      expect(find.byKey(const Key('memo-row-3')), findsNothing);

      // 복구한 값 그대로 저장된다.
      await tester.tap(find.byKey(const Key('memo-save')));
      await tester.pumpAndSettle();

      final Party party = _party(controller);
      expect(party.expenses.length, 6);
      final Expense coffee = party.expenses[4];
      expect(coffee.title, '커피');
      expect(coffee.originalAmount, 4500);
      expect(coffee.paidByMemberId, _jimin);
      final Expense second = party.expenses[5];
      expect(second.title, '카페');
      expect(second.participantIds, <String>['sample-minsu', _jimin]);

      // 저장을 마치면 그 모임의 메모 초안은 지워진다.
      expect(controller.memoDraft(_chingdao), isNull);
      await _openMemo(tester);
      expect(find.byKey(const Key('memo-draft-banner')), findsNothing);
      expect(textOf(tester, const Key('memo-count')), '0');
    });

    testWidgets('초안 비우기를 누르면 저장된 초안과 화면 값이 함께 비워진다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openMemo(tester);

      await tester.tap(find.byKey(const Key('memo-example')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('memo-back')));
      await tester.pumpAndSettle();
      expect(controller.memoDraft(_chingdao), isNotNull);

      await _openMemo(tester);
      expect(find.byKey(const Key('memo-draft-banner')), findsOneWidget);

      await tester.tap(find.byKey(const Key('memo-draft-clear')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('memo-draft-banner')), findsNothing);
      expect(controller.memoDraft(_chingdao), isNull);
      expect(textOf(tester, const Key('memo-count')), '0');
      expect(_fieldText(tester, const Key('memo-input')), isEmpty);
      expect(find.byKey(const Key('memo-row-1')), findsNothing);
      expect(find.text('지출 한 번에 추가'), findsOneWidget);

      // 비운 뒤 나가도 초안이 되살아나지 않는다.
      await tester.tap(find.byKey(const Key('memo-back')));
      await tester.pumpAndSettle();
      expect(controller.memoDraft(_chingdao), isNull);
    });

    testWidgets('아무것도 쓰지 않고 나가면 초안을 남기지 않는다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);

      await _openMemo(tester);
      await tester.tap(find.byKey(const Key('memo-back')));
      await tester.pumpAndSettle();

      expect(controller.drafts.isEmpty, isTrue);
      expect(controller.memoDraft(_chingdao), isNull);
    });

    testWidgets('타자를 멈추면 250ms 뒤에 화면을 닫지 않아도 저장된다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openMemo(tester);

      await tester.enterText(find.byKey(const Key('memo-input')), '김밥 3000');
      await tester.pump();
      // 디바운스가 끝나기 전에는 아직 저장하지 않는다.
      expect(controller.memoDraft(_chingdao), isNull);

      await tester.pump(const Duration(milliseconds: 300));

      final MemoDraft stored = controller.memoDraft(_chingdao)!;
      expect(stored.sourceText, '김밥 3000');
      expect(stored.lines.single.title, '김밥');
    });

    testWidgets('초안은 모임별로 따로 저장된다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final Party created = await controller.createParty(
        title: '판교 점심',
        memberNames: <String>['민수', '지민'],
      );
      await tester.pumpAndSettle();

      // 새 모임 상세 → 지출 추가 시트 → 메모 탭.
      await tester.tap(find.byKey(Key('home-party-card-${created.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('ledger-add-expense')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-expense-tab-memo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('add-expense-memo')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('memo-input')), '김밥 3000');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('memo-back')));
      await tester.pumpAndSettle();

      expect(controller.memoDraft(created.id)?.lines.single.title, '김밥');
      expect(controller.memoDraft(_chingdao), isNull);
    });
  });

  group('Commit 7 — 영수증 검수 임시 저장·복구', () {
    testWidgets('품목을 고치다 나갔다 다시 열면 그대로 복구되고, 새로 시작으로 초안을 버린다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openScan(tester);

      await tester.enterText(
        find.byKey(const Key('scan-item-name-0')),
        '아메리카노 라지',
      );
      await tester.enterText(find.byKey(const Key('scan-item-amount-0')), '6000');
      await tester.pump();
      await tester.tap(find.byKey(const Key('scan-review-payer')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-option-$_jimin')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('scan-review-back')));
      await tester.pumpAndSettle();

      final ScanDraft stored = controller.scanDraft(_chingdao)!;
      expect(stored.storeName, '투썸플레이스');
      expect(stored.items.first.name, '아메리카노 라지');
      expect(stored.items.first.unitAmount, 3000);
      expect(stored.payerMemberId, _jimin);

      await _openScan(tester);
      expect(find.byKey(const Key('scan-draft-banner')), findsOneWidget);
      expect(find.text('작성 중이던 영수증 검수를 불러왔어요'), findsOneWidget);
      expect(_fieldText(tester, const Key('scan-item-name-0')), '아메리카노 라지');
      expect(textOf(tester, const Key('scan-review-total')), '18,000원');
      expect(find.text('지민'), findsOneWidget);

      // 새로 시작 — 초안을 지우고 새 영수증 상태로 돌아간다.
      await tester.tap(find.byKey(const Key('scan-draft-clear')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('scan-draft-banner')), findsNothing);
      expect(controller.scanDraft(_chingdao), isNull);
      expect(_fieldText(tester, const Key('scan-item-name-0')), '아메리카노');
      expect(textOf(tester, const Key('scan-review-total')), '21,000원');
      expect(find.text('공금'), findsOneWidget);
    });

    testWidgets('저장을 마치면 그 모임의 검수 초안이 지워진다', (WidgetTester tester) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final int before = _party(controller).expenses.length;

      await _openScan(tester);
      await tester.enterText(
        find.byKey(const Key('scan-item-name-0')),
        '아메리카노 라지',
      );
      await tester.pump();
      await tester.tap(find.byKey(const Key('scan-review-confirm')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('scan-review-confirm-save')));
      await tester.pumpAndSettle();

      final Party party = _party(controller);
      expect(party.expenses.length, before + 1);
      expect(party.expenses.last.items.first.name, '아메리카노 라지');
      expect(controller.scanDraft(_chingdao), isNull);

      await _openScan(tester);
      expect(find.byKey(const Key('scan-draft-banner')), findsNothing);
      expect(_fieldText(tester, const Key('scan-item-name-0')), '아메리카노');
    });

    testWidgets('검수 값을 고치고 멈추면 250ms 뒤에 화면을 닫지 않아도 저장된다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);
      await _openScan(tester);

      await tester.enterText(find.byKey(const Key('scan-item-amount-2')), '30');
      await tester.pump();
      expect(controller.scanDraft(_chingdao), isNull);

      await tester.pump(const Duration(milliseconds: 300));

      final ScanDraft stored = controller.scanDraft(_chingdao)!;
      expect(stored.items.last.lineAmount, 30);
      expect(stored.storeName, '투썸플레이스');
    });

    testWidgets('새 사진으로 들어오면 저장된 초안 대신 인식 결과를 보여 준다', (
      WidgetTester tester,
    ) async {
      useTallSurface(tester);
      final PartyController controller = await pumpApp(tester);

      // 먼저 프리셋으로 초안을 하나 남긴다.
      await _openScan(tester);
      await tester.enterText(find.byKey(const Key('scan-item-amount-0')), '60');
      await tester.pump();
      await tester.tap(find.byKey(const Key('scan-review-back')));
      await tester.pumpAndSettle();
      expect(controller.scanDraft(_chingdao), isNotNull);

      await _pushScanWithPhoto(
        tester,
        ReceiptProxyClient(
          baseUrl: 'https://proxy.example.workers.dev',
          transport: jsonTransport(
            successBody(
              storeName: '이자카야',
              total: 2400,
              items: <Map<String, Object?>>[
                <String, Object?>{
                  'name': '사케',
                  'quantity': 2,
                  'unitAmount': 800,
                },
                <String, Object?>{'name': '안주 세트', 'unitAmount': 800},
              ],
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('scan-draft-banner')), findsNothing);
      expect(find.text('이자카야 영수증 · 2품목'), findsOneWidget);
      expect(textOf(tester, const Key('scan-review-total')), '468,000원');
    });
  });
}
