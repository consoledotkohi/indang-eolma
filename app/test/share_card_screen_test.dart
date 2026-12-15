import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:indang_eolma/core/engine/settlement_engine.dart';
import 'package:indang_eolma/core/models/models.dart';
import 'package:indang_eolma/core/state/party_controller.dart';
import 'package:indang_eolma/core/theme/app_colors.dart';
import 'package:indang_eolma/core/theme/app_theme.dart';
import 'package:indang_eolma/core/utils/exchange_rates.dart';
import 'package:indang_eolma/features/share_card/receipt_png.dart';
import 'package:indang_eolma/features/share_card/share_card_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

const String _minsu = 'sample-minsu';
const String _jimin = 'sample-jimin';
const String _hyunwoo = 'sample-hyunwoo';

/// 홈 → 모임 상세 → 정산 결과 → 공유 미리보기.
Future<PartyController> _openShareCard(WidgetTester tester) async {
  useTallSurface(tester);
  final PartyController controller = await pumpApp(tester);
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
  group('⑤ 공유 미리보기 — 영수증 카드', () {
    testWidgets('안내 문구·영수증 머리·메타가 시안대로 뜬다', (WidgetTester tester) async {
      await _openShareCard(tester);

      expect(find.text('공유 미리보기'), findsOneWidget);
      expect(find.text('카톡 이미지'), findsOneWidget);
      expect(find.text('받는 사람에게 이렇게 보여요'), findsOneWidget);
      expect(find.text('[인당얼마]'), findsOneWidget);
      expect(find.text('정산 영수증'), findsOneWidget);

      expect(textOf(tester, const Key('share-title')), '칭다오 2박3일 여행');
      // 정산한 날(아직 정산 완료 전이면 오늘) · 인원 · 지출 개수
      final String meta = textOf(tester, const Key('share-meta'));
      expect(meta, contains('정산 · 3명 · 지출 4개'));
      expect(meta, matches(RegExp(r'^\d{4}\.\d{2}\.\d{2} ')));
    });

    testWidgets('차수별 금액·총 지출·참여자·송금·계좌가 영수증에 들어간다', (
      WidgetTester tester,
    ) async {
      await _openShareCard(tester);

      // 차수별 dotted 리스트(단위 없이 시안처럼 숫자만)
      expect(
        textOf(tester, const Key('share-round-amount-sample-e1')),
        '19,500',
      );
      expect(
        textOf(tester, const Key('share-round-amount-sample-e4')),
        '235,500',
      );
      expect(textOf(tester, const Key('share-total')), '453,900원');

      expect(textOf(tester, const Key('share-balance-$_minsu')), '1,300원');
      expect(textOf(tester, const Key('share-balance-$_jimin')), '2,600원');
      expect(textOf(tester, const Key('share-balance-$_hyunwoo')), '1,300원');
      expect(find.text('민수 (총무)'), findsOneWidget);

      expect(
        textOf(tester, const Key('share-transfer-$_jimin-$_minsu')),
        '1,300원',
      );
      expect(
        textOf(tester, const Key('share-transfer-$_jimin-$_hyunwoo')),
        '1,300원',
      );

      expect(
        textOf(tester, const Key('share-account')),
        '신한은행 110-123-456789 · 민수',
      );
      final String note = textOf(tester, const Key('share-rate-note'));
      expect(note, contains('※ 환율 추정 — 1 CNY = 195.00원, 청구액 1건'));
      expect(note, contains('정산 후 잔액 합계 0원'));
      expect(find.text('인당얼마로 정산했어요'), findsOneWidget);
    });

    testWidgets('영수증이 RepaintBoundary 안에 있고 PNG 바이트(> 0)로 구워진다', (
      WidgetTester tester,
    ) async {
      await _openShareCard(tester);

      expect(
        find.ancestor(
          of: find.byKey(const Key('share-receipt-card')),
          matching: find.byType(RepaintBoundary),
        ),
        findsWidgets,
      );

      // 화면의 영수증을 그대로 다시 그려 PNG로 굽는다(저장 버튼과 같은 경로).
      final PartyController controller = await pumpApp(tester);
      final Party party = _party(controller);
      final Map<String, double> rates = ExchangeRates.forParty(party);
      final GlobalKey boundaryKey = GlobalKey();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            backgroundColor: AppColors.bg,
            body: Center(
              child: SizedBox(
                width: 322,
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: ReceiptCard(
                    party: party,
                    result: _result(party),
                    rates: rates,
                    settledOn: DateTime(2026, 12, 15),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Uint8List? bytes = await tester.runAsync(
        () => captureBoundaryPng(boundaryKey, pixelRatio: 2),
      );
      expect(bytes, isNotNull);
      expect(bytes!.lengthInBytes, greaterThan(0));
      // PNG 시그니처(\x89PNG)로 시작한다.
      expect(bytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
    });

    testWidgets('정산 문구 복사가 영수증 전문을 클립보드에 넣는다', (WidgetTester tester) async {
      final List<String> copied = _captureClipboard(tester);
      await _openShareCard(tester);

      await tester.tap(find.byKey(const Key('share-copy-text')));
      await tester.pumpAndSettle();

      expect(copied, hasLength(1));
      expect(copied.single, contains('[인당얼마] 칭다오 2박3일 여행 정산 영수증'));
      expect(copied.single, contains('총 지출 453,900원'));
      expect(copied.single, contains('민수 (총무) 받음 1,300원'));
      expect(copied.single, contains('지민 → 민수 1,300원'));
      expect(copied.single, contains('신한은행 110-123-456789 · 민수'));
      expect(find.text('정산 문구를 복사했어요'), findsOneWidget);
    });

    testWidgets('영수증의 계좌 줄을 눌러 총무 계좌를 바꾼다', (WidgetTester tester) async {
      final PartyController controller = await _openShareCard(tester);

      await tester.tap(find.byKey(const Key('share-edit-account')));
      await tester.pumpAndSettle();

      expect(find.text('총무 계좌'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('share-account-bank')),
        '국민은행',
      );
      await tester.enterText(
        find.byKey(const Key('share-account-number')),
        '123456-78-901234',
      );
      await tester.tap(find.byKey(const Key('share-account-save')));
      await tester.pumpAndSettle();

      final Account? account = _party(controller).leaderAccount;
      expect(account?.bankName, '국민은행');
      expect(account?.accountNumber, '123456-78-901234');
      expect(
        textOf(tester, const Key('share-account')),
        '국민은행 123456-78-901234 · 민수',
      );
    });

    testWidgets('계좌를 지우면 영수증에 계좌 추가로 바뀐다', (WidgetTester tester) async {
      final PartyController controller = await _openShareCard(tester);

      await tester.tap(find.byKey(const Key('share-edit-account')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('share-account-clear')));
      await tester.pumpAndSettle();

      expect(_party(controller).leaderAccount, isNull);
      expect(textOf(tester, const Key('share-account')), '총무 계좌 추가');
    });
  });
}
