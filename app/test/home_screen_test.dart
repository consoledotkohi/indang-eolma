import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/core/storage/sample_parties.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

void main() {
  group('① 홈 / 모임 목록', () {
    testWidgets('진행 중 모임 카드에 정산 엔진 결과(총 지출·내 정산)가 뜬다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      final PartyController controller = await pumpApp(tester);

      final Party party = controller.inProgress.single;
      expect(find.byKey(Key('home-party-card-${party.id}')), findsOneWidget);
      expect(find.text('453,900원'), findsOneWidget);
      expect(find.text('1,300원'), findsOneWidget);
      expect(find.text('내가 받을 돈'), findsOneWidget);
      expect(find.text('민수 · 지민 · 현우 · 3명 · 지출 4개'), findsOneWidget);
    });

    testWidgets('새 모임 바텀시트에서 만든 모임이 홈 목록 맨 위에 붙는다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final int before = controller.parties.length;

      await tester.tap(find.byKey(const Key('home-new-party')));
      await tester.pumpAndSettle();
      expect(find.text('새 모임'), findsWidgets);

      await tester.enterText(
        find.byKey(const Key('new-party-title')),
        '테스트 모임',
      );
      await tester.enterText(find.byKey(const Key('new-party-pool')), '100000');
      await tester.pump();
      // 1인당 100,000원 × 3명 = 총 공금 300,000원
      expect(find.text('총 공금 3명 · 300,000원'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('new-party-create')));
      await tester.tap(find.byKey(const Key('new-party-create')));
      await tester.pumpAndSettle();

      expect(controller.parties.length, before + 1);
      final Party created = controller.inProgress.first;
      expect(created.title, '테스트 모임');
      expect(created.memberCount, 3);
      expect(created.pooledFundKrw, 300000);
      expect(created.leader?.name, '민수');
      expect(created.expenses, isEmpty);

      expect(find.text('테스트 모임'), findsOneWidget);
      // 공금 300,000원을 걷고 아무것도 안 썼으니 총무가 200,000원을 돌려줄 차례다.
      expect(find.text('내가 보낼 돈'), findsOneWidget);
      expect(find.text('0원'), findsOneWidget);
    });

    testWidgets('참여자를 지우고 이름을 바꾸면 그대로 모임이 만들어진다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      final PartyController controller = await pumpApp(tester);

      await tester.tap(find.byKey(const Key('home-new-party')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('new-party-title')),
        '둘이서 점심',
      );
      await tester.enterText(find.byKey(const Key('new-party-member-0')), '수진');
      await tester.enterText(
        find.byKey(const Key('new-party-member-1')),
        ' 태호 ',
      );
      await tester.tap(find.byTooltip('참여자 빼기').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-party-create')));
      await tester.pumpAndSettle();

      final Party created = controller.inProgress.first;
      expect(created.title, '둘이서 점심');
      expect(created.members.map((Member member) => member.name), <String>[
        '수진',
        '태호',
      ]);
      expect(created.pooledFundKrw, isNull);
    });

    testWidgets('모임명을 비우면 만들지 않고 안내를 보여 준다', (WidgetTester tester) async {
      usePhoneSurface(tester);
      final PartyController controller = await pumpApp(tester);
      final int before = controller.parties.length;

      await tester.tap(find.byKey(const Key('home-new-party')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('new-party-create')));
      await tester.pumpAndSettle();

      expect(find.text('모임명을 적어 주세요'), findsOneWidget);
      expect(controller.parties.length, before);
    });

    testWidgets('퀵바의 영수증 스캔은 검수 화면을 열고, 나머지는 안내를 띄운다', (
      WidgetTester tester,
    ) async {
      usePhoneSurface(tester);
      await pumpApp(tester);

      // 진행 중 모임이 하나뿐이라 고르지 않고, 사진 소스 → 샘플로 검수 화면이 열린다.
      await tester.tap(find.text('영수증 스캔'));
      await tester.pumpAndSettle();
      expect(find.text('영수증 사진'), findsOneWidget);
      await tester.tap(find.byKey(const Key('receipt-source-sample')));
      await tester.pumpAndSettle();
      expect(find.text('영수증 확인'), findsOneWidget);
      expect(find.text('투썸플레이스 영수증 · 3품목'), findsOneWidget);

      await tester.tap(find.byKey(const Key('scan-review-back')));
      await tester.pumpAndSettle();
      expect(find.text('인당얼마'), findsOneWidget);

      await tester.tap(find.text('1/N 계산'));
      await tester.pump();
      expect(find.text('1/N 계산은 다음 업데이트에서 붙습니다'), findsOneWidget);
    });

    testWidgets('샘플 모임은 기획서 검증 사례와 같은 금액이다', (WidgetTester tester) async {
      final List<Party> samples = SampleParties.build();
      final Party chingdao = samples.first;

      expect(samples.length, 1);
      expect(chingdao.title, '칭다오 2박3일 여행');
      expect(chingdao.poolTotalKrw, 450000);
      expect(chingdao.expenses.length, 4);
      expect(chingdao.leader?.name, '민수');
      expect(samples.where((Party party) => party.isSettled).length, 0);
    });
  });
}
