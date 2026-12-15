import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/pump_app.dart';

void main() {
  testWidgets('앱이 라이트 테마로 뜨고 홈에 캐치프레이즈·모임 카드가 보인다', (
    WidgetTester tester,
  ) async {
    usePhoneSurface(tester);
    await pumpApp(tester);

    // 앱바
    expect(find.text('인당얼마'), findsOneWidget);
    // 캐치프레이즈 배너
    expect(find.text('모임 정산, 한 번에'), findsOneWidget);
    expect(find.text('헷갈리지 않는 정산'), findsOneWidget);
    // 진행 중 모임 카드 — 정산 엔진이 계산한 총 지출과 내 정산
    expect(find.text('칭다오 2박3일 여행'), findsOneWidget);
    expect(find.text('453,900원'), findsOneWidget);
    expect(find.text('내가 받을 돈'), findsOneWidget);
    // 완료 목록
    expect(find.text('판교 팀 회식 1~3차'), findsOneWidget);
    expect(find.text('제주 1박2일'), findsOneWidget);
    expect(find.text('워크숍 · 강릉'), findsOneWidget);
    // 퀵바
    expect(find.text('영수증 스캔'), findsOneWidget);
    expect(find.text('1/N 계산'), findsOneWidget);
  });

  testWidgets('모임이 하나도 없으면 빈 안내가 보인다', (WidgetTester tester) async {
    usePhoneSurface(tester);
    await pumpApp(tester, seedSamples: false);

    expect(find.text('아직 모임이 없어요'), findsOneWidget);
    expect(find.text('진행 중'), findsOneWidget);
  });

  testWidgets('완료된 모임을 누르면 그 모임의 상세 화면으로 간다', (WidgetTester tester) async {
    usePhoneSurface(tester);
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('home-settled-row-sample-jeju')));
    await tester.pumpAndSettle();

    expect(find.text('제주 1박2일'), findsOneWidget);
    expect(find.text('걷은 공금'), findsOneWidget);
    expect(find.text('정산 결과 보기'), findsOneWidget);
  });

  test('Pretendard 다섯 굵기가 에셋 번들에 등록되어 있다', () async {
    const List<String> weights = <String>[
      'Regular',
      'Medium',
      'SemiBold',
      'Bold',
      'ExtraBold',
    ];
    for (final String weight in weights) {
      final ByteData font = await rootBundle.load(
        'assets/fonts/Pretendard-$weight.otf',
      );
      expect(font.lengthInBytes, greaterThan(100000), reason: weight);
    }
  });

  test('캐릭터 SVG가 에셋 번들에 등록되어 있다', () async {
    final int coin = (await rootBundle.load('assets/icons/coin_character.svg'))
        .lengthInBytes;
    final int receipt = (await rootBundle.load(
      'assets/icons/receipt_character.svg',
    )).lengthInBytes;
    final int crown = (await rootBundle.load('assets/icons/crown.svg'))
        .lengthInBytes;

    expect(coin, greaterThan(0));
    expect(receipt, greaterThan(0));
    expect(crown, greaterThan(0));
  });
}
