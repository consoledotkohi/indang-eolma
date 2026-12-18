import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/engine/settlement_engine.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/share/kakao_app_config.dart';
import 'package:indang_eolma/core/share/settlement_share_content.dart';
import 'package:indang_eolma/core/share/settlement_sharer.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/core/storage/party_repository.dart';
import 'package:indang_eolma/core/utils/exchange_rates.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

/// 공유 결과만 돌려주는 가짜 구현 — 실제 카카오 SDK·네트워크를 타지 않는다.
class _FakeSharer implements SettlementSharer {
  _FakeSharer(this.outcome, {this.pending});

  /// 돌려줄 결과.
  final ShareOutcome outcome;

  /// 주면 이 Completer가 끝날 때까지 공유가 진행 중인 상태로 둔다.
  final Completer<ShareOutcome>? pending;

  /// 화면이 넘긴 카드 글 — 무엇을 보냈는지 확인한다.
  final List<SettlementShareContent> sent = <SettlementShareContent>[];

  @override
  Future<ShareOutcome> share(SettlementShareContent content) {
    sent.add(content);
    return pending?.future ?? Future<ShareOutcome>.value(outcome);
  }
}

/// 홈 → 모임 상세 → 정산 결과 → 공유 미리보기.
Future<PartyController> _openShareCard(
  WidgetTester tester, {
  SettlementSharer? sharer,
}) async {
  useTallSurface(tester);
  final PartyController controller = await pumpApp(tester, sharer: sharer);
  await tester.tap(find.byKey(const Key('home-party-card-sample-chingdao')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('ledger-settle')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('settlement-share-cta')));
  await tester.pumpAndSettle();
  return controller;
}

Party _party(PartyController controller) =>
    controller.partyById('sample-chingdao')!;

SettlementResult _result(Party party) {
  final Map<String, double> rates = ExchangeRates.forParty(party);
  return SettlementEngine.calculate(
    party: party,
    paymentRates: rates,
    settlementRates: rates,
  );
}

/// 클립보드 요청을 가로채 넣은 글자를 모은다.
List<String> _captureClipboard(WidgetTester tester) {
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
  return copied;
}

void main() {
  group('카톡 카드 글 — SettlementShareContent', () {
    late PartyController controller;
    late Party party;
    late SettlementResult result;

    setUpAll(() async {
      controller = PartyController(PartyRepository.memory(seedSamples: true));
      await controller.load();
      party = _party(controller);
      result = _result(party);
    });

    SettlementShareContent content({Party? from}) {
      return SettlementShareContent.fromSettlement(
        party: from ?? party,
        result: result,
        settledOn: DateTime(2026, 12, 17),
      );
    }

    test('제목·날짜·인원·총액·1인당·계좌가 한 카드에 담긴다', () {
      final SettlementShareContent card = content();

      expect(card.title, '[인당얼마] 칭다오 2박3일 여행 정산');
      expect(card.description.split('\n'), <String>[
        '2026.12.17 정산 · 3명 · 지출 4건',
        '총 453,900원 · 1인당 151,300원',
        '신한은행 110-123-456789 · 민수',
      ]);
      expect(card.sumLabel, '총 지출');
      expect(card.sumValue, '453,900원');
      expect(card.buttonTitle, '정산 결과 보기');
      expect(card.linkUrl.toString(), KakaoAppConfig.webDemoUrl);
    });

    test('송금이 있으면 누가 누구에게 얼마인지 최대 3줄로 요약한다', () {
      final SettlementShareContent card = content();

      expect(card.items, hasLength(2));
      expect(card.items.first.item, '지민 → 민수');
      expect(card.items.first.value, '1,300원');
      expect(card.items.last.item, '지민 → 현우');
      expect(card.items.map((SettlementShareItem i) => i.value), <String>[
        '1,300원',
        '1,300원',
      ]);
    });

    test('계좌가 없으면 설명에서 계좌 줄이 빠진다', () {
      final Party noAccount = party.copyWith(clearLeaderAccount: true);
      final SettlementShareContent card = SettlementShareContent.fromSettlement(
        party: noAccount,
        result: _result(noAccount),
        settledOn: DateTime(2026, 12, 17),
      );

      expect(
        card.description.contains('신한은행'),
        isFalse,
        reason: '계좌를 지웠으면 카드에도 계좌 줄이 없어야 한다',
      );
      expect(card.description.split('\n'), hasLength(2));
    });

    test('주고받을 돈이 없으면 카드를 인원·1인당으로 채운다', () {
      final Party idle = party.copyWith(
        expenses: <Expense>[],
        pooledFundKrw: 0,
      );
      final SettlementShareContent card = SettlementShareContent.fromSettlement(
        party: idle,
        result: _result(idle),
        settledOn: DateTime(2026, 12, 17),
      );

      expect(card.items.map((SettlementShareItem i) => i.item), <String>[
        '함께한 인원',
        '1인당',
      ]);
      expect(card.items.first.value, '3명');
      expect(card.items.last.value, '0원');
    });

    test('피드 템플릿 JSON에 카드 내용과 데모 링크·버튼이 들어간다', () {
      final Map<String, dynamic> json = content().toFeedTemplate().toJson();

      expect(json['object_type'], 'feed');
      final Map<String, dynamic> contentJson =
          json['content'] as Map<String, dynamic>;
      expect(contentJson['title'], '[인당얼마] 칭다오 2박3일 여행 정산');
      expect('${contentJson['description']}', contains('1인당 151,300원'));
      expect(
        (contentJson['link'] as Map<String, dynamic>)['web_url'],
        KakaoAppConfig.webDemoUrl,
      );
      expect('${contentJson['image_url']}', startsWith('https://'));

      final Map<String, dynamic> itemJson =
          json['item_content'] as Map<String, dynamic>;
      expect(itemJson['sum'], '총 지출');
      expect(itemJson['sum_op'], '453,900원');
      expect((itemJson['items'] as List<Object?>), hasLength(2));

      final List<Object?> buttons = json['buttons'] as List<Object?>;
      final Map<String, dynamic> first = buttons.first as Map<String, dynamic>;
      expect(first['title'], '정산 결과 보기');
      expect(
        (first['link'] as Map<String, dynamic>)['mobile_web_url'],
        KakaoAppConfig.webDemoUrl,
      );
    });

    test('앱 키는 공개 클라이언트 키만 들고 있다(REST 키 없음)', () {
      // 네이티브/JS 키는 앱에 박히는 공개 값이지만 REST API 키는 서버 전용이라
      // 앱 코드·레포에 두면 안 된다.
      expect(KakaoAppConfig.nativeAppKey, hasLength(32));
      expect(KakaoAppConfig.javaScriptAppKey, hasLength(32));
      expect(KakaoAppConfig.appId, '1699399');
    });
  });

  group('⑤ 공유 미리보기 — 카카오톡 공유', () {
    testWidgets('카카오톡 버튼이 다른 공유 방법과 함께 뜬다', (WidgetTester tester) async {
      await _openShareCard(tester, sharer: _FakeSharer(ShareOutcome.shared));

      expect(find.byKey(const Key('share-kakao')), findsOneWidget);
      expect(find.text('카카오톡으로 공유'), findsOneWidget);
      expect(find.byKey(const Key('share-save-image')), findsOneWidget);
      expect(find.byKey(const Key('share-copy-text')), findsOneWidget);
      expect(find.text('카톡으로 바로 보내거나, 이미지를 저장해 붙여 넣을 수 있어요'), findsOneWidget);
    });

    testWidgets('버튼을 누르면 지금 화면의 정산 내용이 카드로 넘어가고 안내가 뜬다', (
      WidgetTester tester,
    ) async {
      final _FakeSharer sharer = _FakeSharer(ShareOutcome.shared);
      await _openShareCard(tester, sharer: sharer);

      await tester.tap(find.byKey(const Key('share-kakao')));
      await tester.pumpAndSettle();

      expect(sharer.sent, hasLength(1));
      final SettlementShareContent card = sharer.sent.single;
      expect(card.title, '[인당얼마] 칭다오 2박3일 여행 정산');
      expect(card.description, contains('총 453,900원 · 1인당 151,300원'));
      expect(card.description, contains('신한은행 110-123-456789 · 민수'));
      expect(find.text('카카오톡 공유 창을 열었어요'), findsOneWidget);
      // 성공했으면 fallback 시트는 뜨지 않는다.
      expect(find.byKey(const Key('share-fallback')), findsNothing);
    });

    testWidgets('보내는 동안 버튼이 잠겨 두 번 열리지 않는다', (WidgetTester tester) async {
      final Completer<ShareOutcome> pending = Completer<ShareOutcome>();
      final _FakeSharer sharer = _FakeSharer(
        ShareOutcome.shared,
        pending: pending,
      );
      await _openShareCard(tester, sharer: sharer);

      await tester.tap(find.byKey(const Key('share-kakao')));
      await tester.pump();

      expect(find.text('카카오톡 여는 중'), findsOneWidget);
      final FilledButton button = tester.widget<FilledButton>(
        find.byKey(const Key('share-kakao')),
      );
      expect(button.onPressed, isNull, reason: '준비 중에는 다시 누를 수 없어야 한다');

      pending.complete(ShareOutcome.shared);
      await tester.pumpAndSettle();
      expect(sharer.sent, hasLength(1));
      expect(find.text('카카오톡으로 공유'), findsOneWidget);
    });

    testWidgets('카톡이 없으면 안내 시트를 띄우고 문구 복사로 넘겨 준다', (WidgetTester tester) async {
      final List<String> copied = _captureClipboard(tester);
      await _openShareCard(
        tester,
        sharer: _FakeSharer(ShareOutcome.notInstalled),
      );

      await tester.tap(find.byKey(const Key('share-kakao')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('share-fallback')), findsOneWidget);
      expect(find.text('카카오톡이 설치되어 있지 않아요'), findsOneWidget);

      await tester.tap(find.byKey(const Key('share-fallback-copy')));
      await tester.pumpAndSettle();

      expect(copied, hasLength(1));
      expect(copied.single, contains('[인당얼마] 칭다오 2박3일 여행 정산 영수증'));
      expect(find.text('정산 문구를 복사했어요'), findsOneWidget);
      expect(find.byKey(const Key('share-fallback')), findsNothing);
    });

    testWidgets('브라우저가 못 열면 브라우저 안내를 띄운다', (WidgetTester tester) async {
      await _openShareCard(
        tester,
        sharer: _FakeSharer(ShareOutcome.unsupported),
      );

      await tester.tap(find.byKey(const Key('share-kakao')));
      await tester.pumpAndSettle();

      expect(find.text('이 브라우저에서는 카톡 공유가 안 열려요'), findsOneWidget);
      expect(
        find.text('휴대폰 카카오톡에서 열거나, 문구를 복사해 방에 붙여 넣어 주세요.'),
        findsOneWidget,
      );
    });

    testWidgets('실패 안내에서 닫기를 누르면 아무것도 보내지 않고 돌아온다', (
      WidgetTester tester,
    ) async {
      final List<String> copied = _captureClipboard(tester);
      await _openShareCard(tester, sharer: _FakeSharer(ShareOutcome.failed));

      await tester.tap(find.byKey(const Key('share-kakao')));
      await tester.pumpAndSettle();
      expect(find.text('카카오톡 공유를 열지 못했어요'), findsOneWidget);

      await tester.tap(find.byKey(const Key('share-fallback-close')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('share-fallback')), findsNothing);
      expect(copied, isEmpty);
      expect(find.byKey(const Key('share-kakao')), findsOneWidget);
    });
  });
}
